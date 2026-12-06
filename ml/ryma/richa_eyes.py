"""Richa's eyes — a concept-bottleneck CNN (Koh et al., ICML 2020) that reads a mass crop in the radiologist's own
words (shape, margin) and then lets Pinky Promise's network decide; the black-box CNN it is compared with; Grad-CAM.

    crop ──CNN──▶ P(shape), P(margin) ──Pinky Promise (unchanged, trained on UCI)──▶ P(malignant)
    crop ──CNN──▶ P(malignant)                                         (black box, for comparison)

v1 (EfficientNet-B0, 320 px) is the first run. The v2 configurations try to improve the eyes: bigger backbones,
352 px, a "joint" head that also learns malignancy (the decision still goes through the words), and class weights
for the rare words. All use early stopping on a patient-grouped validation slice of the official CBIS-DDSM train
set; the best v2 is chosen on VALIDATION only. The official test set is only used for the final scores.
Usage (from ml/ryma):  python richa_eyes.py [config …]   → results/richa_*.csv + weights in <RICHA_DATA>/models
(delete a results csv to retrain).
"""
import copy
import json
import sys
import time
from pathlib import Path

import cv2
import numpy as np
import pandas as pd
import torch
import torch.nn as nn
import torch.nn.functional as F
from torch.utils.data import DataLoader, Dataset
from torchvision import models as tvm

from pinky_infer import MARGINS, SHAPES, PinkyModel
from richa_data import CROP, ROOT

DEV = 'cuda' if torch.cuda.is_available() else 'cpu'
SIZE = 320                       # v1 network input: a 320 × 320 window of the 384 × 384 crop
MEAN, STD = 0.449, 0.226         # ImageNet statistics, grey version
KINDS = ['concepts', 'blackbox']
SEEDS = [0, 1, 2]
RESULTS = Path('results')
MODELS = ROOT / 'models'

# name → training recipe. 'kinds' = which networks this configuration trains.
CONFIGS = {
    'v1': dict(arch='b0', size=320, joint=False, weighted=False, lr=3e-4, patience=8, max_epochs=40, kinds=KINDS),
    'v2_b3': dict(arch='b3', size=352, joint=True, weighted=True, lr=2e-4, patience=10, max_epochs=50, kinds=['concepts']),
    'v2_convnext': dict(arch='convnext_t', size=352, joint=True, weighted=True, lr=1e-4, patience=10, max_epochs=50, kinds=['concepts']),
}


def labels(val_frac=0.15, seed=0):
    """labels.csv + a 'part' column: train / val (15 % of the train WOMEN, so no woman is on both sides) / test."""
    d = pd.read_csv(ROOT / 'labels.csv')
    pats = np.sort(d[d.split == 'train'].patient_id.unique())
    np.random.default_rng(seed).shuffle(pats)
    val = set(pats[:int(len(pats) * val_frac)])
    d['part'] = np.where(d.split == 'test', 'test', np.where(d.patient_id.isin(val), 'val', 'train'))
    return d


class Crops(Dataset):
    """Lesion crops held in memory. Train: random size × size window, flips, 90° turns (a mass has no 'up'),
    a little brightness / contrast. Test time: the centre window. Missing concept labels = -1 (ignored by the loss)."""

    def __init__(self, d, train, size=SIZE):
        self.img = np.stack([cv2.imread(str(ROOT / 'crops' / f'{c}.png'), cv2.IMREAD_GRAYSCALE) for c in d.case_id])
        self.shape = d['shape'].fillna(0).astype(int).values - 1
        self.margin = d['margin'].fillna(0).astype(int).values - 1
        self.y = d.malignant.values.astype(np.float32)
        self.train, self.size = train, size

    def __len__(self):
        return len(self.y)

    def __getitem__(self, i):
        x, s = self.img[i], self.size
        if self.train:
            oy, ox = np.random.randint(0, CROP - s + 1, 2)
            x = x[oy:oy + s, ox:ox + s]
            if np.random.rand() < 0.5:
                x = x[:, ::-1]
            if np.random.rand() < 0.5:
                x = x[::-1]
            x = np.rot90(x, np.random.randint(4)).astype(np.float32) / 255
            x = np.clip((x - 0.5) * np.random.uniform(0.85, 1.15) + 0.5 + np.random.uniform(-0.08, 0.08), 0, 1)
        else:
            o = (CROP - s) // 2
            x = x[o:o + s, o:o + s].astype(np.float32) / 255
        x = (np.ascontiguousarray(x) - MEAN) / STD
        return torch.from_numpy(x)[None].float(), self.shape[i], self.margin[i], self.y[i]


def _backbone(arch, pretrained):
    """(feature extractor, final norm, feature width) of an ImageNet-pretrained torchvision network."""
    if arch == 'b0':
        net = tvm.efficientnet_b0(weights=tvm.EfficientNet_B0_Weights.IMAGENET1K_V1 if pretrained else None)
        return net.features, nn.Identity(), 1280
    if arch == 'b3':
        net = tvm.efficientnet_b3(weights=tvm.EfficientNet_B3_Weights.IMAGENET1K_V1 if pretrained else None)
        return net.features, nn.Identity(), 1536
    net = tvm.convnext_tiny(weights=tvm.ConvNeXt_Tiny_Weights.IMAGENET1K_V1 if pretrained else None)
    return net.features, net.classifier[0], 768          # ConvNeXt normalises its features before pooling


class Eyes(nn.Module):
    """A pretrained backbone (the grey image is fed on its 3 colour channels) + one linear head.
    'concepts' → 4 shape logits then 5 margin logits (+ 1 malignancy logit when joint) · 'blackbox' → 1 logit."""

    def __init__(self, kind, pretrained=True, arch='b0', size=SIZE, joint=False):
        super().__init__()
        self.kind, self.arch, self.size, self.joint = kind, arch, size, joint
        self.features, self.norm, width = _backbone(arch, pretrained)
        self.drop = nn.Dropout(0.3)
        self.head = nn.Linear(width, (9 + int(joint)) if kind == 'concepts' else 1)

    def pool(self, f):
        return self.norm(f).mean((2, 3))

    def forward(self, x):
        return self.head(self.drop(self.pool(self.features(x.expand(-1, 3, -1, -1)))))


def _ce(z, t, w=None):
    """Cross-entropy over the labelled rows only (0 when a batch has none)."""
    keep = t >= 0
    total = F.cross_entropy(z[keep], t[keep], weight=w, label_smoothing=0.05, reduction='sum')
    return total / max(int(keep.sum()), 1)


def _loss(model, z, s, m, y, weights=(None, None)):
    z = z.float()
    if model.kind == 'concepts':
        loss = _ce(z[:, :4], s, weights[0]) + _ce(z[:, 4:9], m, weights[1])
        if model.joint:
            loss = loss + 0.5 * F.binary_cross_entropy_with_logits(z[:, 9], y)
        return loss
    return F.binary_cross_entropy_with_logits(z[:, 0], y)


def _class_weights(d):
    """Rare words count more: weight ∝ 1 / √frequency, mean 1 (shape, margin)."""
    out = []
    for col, k in [('shape', 4), ('margin', 5)]:
        n = d[col].value_counts().reindex(range(1, k + 1), fill_value=1).values.astype(float)
        w = 1 / np.sqrt(n)
        out.append(torch.tensor(w / w.mean(), dtype=torch.float32, device=DEV))
    return tuple(out)


def train(kind, d, seed, max_epochs=40, patience=8, bs=32, lr=3e-4, log=print, arch='b0', size=SIZE, joint=False, weighted=False):
    """Trains on part == 'train', early-stops on the validation loss and returns (best model, history per epoch)."""
    torch.manual_seed(seed)
    np.random.seed(seed)
    tr_d = d[d.part == 'train']
    tr = DataLoader(Crops(tr_d, True, size), bs, shuffle=True)
    va = DataLoader(Crops(d[d.part == 'val'], False, size), 32)
    model = Eyes(kind, arch=arch, size=size, joint=joint).to(DEV)
    weights = _class_weights(tr_d) if weighted else (None, None)
    opt = torch.optim.AdamW(model.parameters(), lr=lr, weight_decay=1e-4)
    sched = torch.optim.lr_scheduler.ReduceLROnPlateau(opt, factor=0.3, patience=3)
    scaler = torch.amp.GradScaler(enabled=DEV == 'cuda')
    best, best_state, wait, hist = np.inf, None, 0, []
    for ep in range(1, max_epochs + 1):
        t0 = time.time()
        model.train()
        tl = []
        for x, s, m, y in tr:
            with torch.autocast(DEV, dtype=torch.float16, enabled=DEV == 'cuda'):
                z = model(x.to(DEV))
            loss = _loss(model, z, s.to(DEV), m.to(DEV), y.to(DEV), weights)
            opt.zero_grad()
            scaler.scale(loss).backward()
            scaler.step(opt)
            scaler.update()
            tl.append(loss.item())
        model.train(False)
        with torch.no_grad(), torch.autocast(DEV, dtype=torch.float16, enabled=DEV == 'cuda'):
            # validation loss without class weights, so every configuration is judged on the same scale
            vl = np.mean([_loss(model, model(x.to(DEV)), s.to(DEV), m.to(DEV), y.to(DEV)).item() for x, s, m, y in va])
        sched.step(vl)
        hist.append(dict(epoch=ep, train_loss=float(np.mean(tl)), val_loss=float(vl), seconds=time.time() - t0))
        log(f'  {arch} {kind} seed {seed} · epoch {ep:2d} · train {np.mean(tl):.3f} · val {vl:.3f} · {time.time() - t0:.1f}s')
        if vl < best - 1e-4:
            best, wait, best_state = vl, 0, copy.deepcopy(model.state_dict())
        else:
            wait += 1
            if wait >= patience:
                break
    model.load_state_dict(best_state)
    return model, pd.DataFrame(hist)


@torch.no_grad()
def predict(model, d, tta=True):
    """Probabilities, averaged over 4 views (as is, two flips, transposed). 'concepts' → (P(shape) n×4,
    P(margin) n×5[, P(malignant) n when joint]) · 'blackbox' → P(malignant) n."""
    model.train(False)
    out = []
    for x, *_ in DataLoader(Crops(d, False, model.size), 32):
        x = x.to(DEV)
        views = [x, x.flip(3), x.flip(2), x.transpose(2, 3)] if tta else [x]
        z = [model(v).float() for v in views]
        if model.kind == 'concepts':
            parts = [torch.stack([zz[:, :4].softmax(1) for zz in z]).mean(0), torch.stack([zz[:, 4:9].softmax(1) for zz in z]).mean(0)]
            if model.joint:
                parts.append(torch.stack([torch.sigmoid(zz[:, 9]) for zz in z]).mean(0)[:, None])
            out.append(torch.cat(parts, 1).cpu())
        else:
            out.append(torch.stack([torch.sigmoid(zz[:, 0]) for zz in z]).mean(0).cpu())
    o = torch.cat(out).numpy()
    if model.kind != 'concepts':
        return o
    return (o[:, :4], o[:, 4:9], o[:, 9]) if model.joint else (o[:, :4], o[:, 4:9])


PACKED = Path(__file__).resolve().parent / 'richa_models'     # the half-precision copies shipped in the repo


def _weights_file(config, kind, seed, write=False):
    """Where a network's weights live: the repo's packed copy if there is one (any computer), else the training folder."""
    name = f'{kind}_{seed}.pt' if config == 'v1' else f'{config}_{kind}_{seed}.pt'
    return MODELS / name if write or not (PACKED / name).exists() else PACKED / name


def load(kind, seed, config='v1'):
    c = CONFIGS[config]
    model = Eyes(kind, pretrained=False, arch=c['arch'], size=c['size'], joint=c['joint'] and kind == 'concepts').to(DEV)
    model.load_state_dict(torch.load(_weights_file(config, kind, seed), map_location=DEV))
    return model.train(False)


# ---------------------------------------------------------------- the bottleneck: Pinky Promise decides
def pinky():
    return PinkyModel(json.loads(Path('ryma_model.json').read_text()))


def pinky_grid(pm, age=None):
    """Pinky Promise's probability for every (shape, margin) pair at this age (None = unknown → train median)."""
    return np.array([[pm.net(pm.inputs(age, s, m)) for m in MARGINS] for s in SHAPES])


def pinky_from_concepts(p_shape, p_margin, grid):
    """Soft bottleneck: P(malignant) = Σ_s Σ_m P(shape = s) · P(margin = m) · Pinky(s, m) — the same averaging
    Pinky Promise already does when the doctor answers "I don't know"."""
    return np.einsum('is,im,sm->i', p_shape, p_margin, grid)


# ---------------------------------------------------------------- where did she look?
def gradcam(model, crop, target):
    """Grad-CAM (Selvaraju et al., 2017) on the last feature map, for logit `target`, on the centre window of a
    384 crop. Returns a model.size × model.size map in [0, 1]."""
    model.train(False)
    s = model.size
    o = (CROP - s) // 2
    x = (crop[o:o + s, o:o + s].astype(np.float32) / 255 - MEAN) / STD
    x = torch.from_numpy(x)[None, None].to(DEV)
    with torch.enable_grad():
        f = model.features(x.expand(-1, 3, -1, -1))
        f.retain_grad()
        z = model.head(model.pool(f))
        model.zero_grad()
        z[0, target].backward()
    cam = F.relu((f.grad.mean((2, 3), keepdim=True) * f).sum(1))[0].detach().cpu().numpy()
    return cv2.resize(cam / (cam.max() + 1e-8), (s, s), interpolation=cv2.INTER_CUBIC).clip(0, 1)


# ---------------------------------------------------------------- everything, cached
def run(config='v1'):
    """Trains every kind of this configuration × 3 seeds; saves weights, the per-epoch history and the val / test
    predictions (v1 → results/richa_history.csv + richa_preds.csv, others → results/richa_<config>_*.csv)."""
    c = CONFIGS[config]
    RESULTS.mkdir(exist_ok=True)
    MODELS.mkdir(parents=True, exist_ok=True)
    tag = 'richa' if config == 'v1' else f'richa_{config}'
    d = labels()
    ev = d[d.part != 'train'].reset_index(drop=True)
    hists, preds = [], []
    for kind in c['kinds']:
        for seed in SEEDS:
            joint = c['joint'] and kind == 'concepts'
            model, h = train(kind, d, seed, max_epochs=c['max_epochs'], patience=c['patience'], lr=c['lr'], arch=c['arch'],
                             size=c['size'], joint=joint, weighted=c['weighted'])
            torch.save(model.state_dict(), _weights_file(config, kind, seed, write=True))
            hists.append(h.assign(kind=kind, seed=seed, config=config))
            p = ev[['case_id', 'part']].assign(kind=kind, seed=seed, config=config)
            if kind == 'concepts':
                ps, pm, *direct = predict(model, ev)
                p = p.assign(**{f'p_shape{s}': ps[:, i] for i, s in enumerate(SHAPES)},
                             **{f'p_margin{m}': pm[:, i] for i, m in enumerate(MARGINS)})
                if direct:
                    p = p.assign(p_direct=direct[0])
            else:
                p = p.assign(p_malignant=predict(model, ev))
            preds.append(p)
            pd.concat(hists).to_csv(RESULTS / f'{tag}_history.csv', index=False)
            pd.concat(preds).to_csv(RESULTS / f'{tag}_preds.csv', index=False)
            del model
            torch.cuda.empty_cache()


if __name__ == '__main__':
    print('device:', DEV, torch.cuda.get_device_name(0) if DEV == 'cuda' else '')
    for name in sys.argv[1:] or ['v1']:
        run(name)
