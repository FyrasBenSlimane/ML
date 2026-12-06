"""Richa's finder — where is the mass on the FULL mammogram? A small segmentation network (DeepLabV3 + MobileNetV3,
pretrained) learns the radiologists' lesion outlines of CBIS-DDSM; its heat map gives the place to crop for Richa's
eyes. Honest limit: every training mammogram contains a mass, so the finder always points somewhere — it cannot say
"no mass". The doctor checks, and can tap the right place instead.

Usage (from ml/ryma):  python richa_finder.py prep   → <RICHA_DATA>/full/*.png (letterboxed 768 × 448)
                       python richa_finder.py train  → <RICHA_DATA>/models/finder.pt + results/richa_finder_*.csv
"""
import copy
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
from torchvision.models import segmentation as seg

from richa_data import ROOT
from richa_eyes import DEV, MEAN, MODELS, RESULTS, STD, labels

H, W = 768, 448                  # letterbox size (mammograms are ~1.7 × taller than wide)
FULL = ROOT / 'full'


def letterbox(img, interp=cv2.INTER_AREA):
    """Resize to fit H × W (aspect kept), pad bottom / right with black. Returns (image, scale)."""
    s = min(H / img.shape[0], W / img.shape[1])
    small = cv2.resize(img, (max(1, round(img.shape[1] * s)), max(1, round(img.shape[0] * s))), interpolation=interp)
    out = np.zeros((H, W), img.dtype)
    out[:small.shape[0], :small.shape[1]] = small
    return out, s


def images():
    """One row per mammogram (a woman · side · view), with every mass outline of that image merged."""
    d = labels()
    d['image_id'] = d.case_id.str.rsplit('_', n=1).str[0]
    return d.groupby('image_id').agg(image_path=('image_path', 'first'), masks=('mask_path', list), part=('part', 'first'),
                                     patient_id=('patient_id', 'first')).reset_index()


def prep():
    FULL.mkdir(parents=True, exist_ok=True)
    rows = []
    for r in images().itertuples():
        img = cv2.imread(str(ROOT / 'raw' / r.image_path), cv2.IMREAD_GRAYSCALE)
        msk = np.zeros_like(img)
        for m in r.masks:
            mm = cv2.imread(str(ROOT / 'raw' / m), cv2.IMREAD_GRAYSCALE)
            if mm.shape != img.shape:
                mm = cv2.resize(mm, img.shape[::-1], interpolation=cv2.INTER_NEAREST)
            msk = np.maximum(msk, mm)
        small, s = letterbox(img)
        cv2.imwrite(str(FULL / f'{r.image_id}.png'), small)
        cv2.imwrite(str(FULL / f'{r.image_id}_mask.png'), letterbox(msk, cv2.INTER_NEAREST)[0])
        rows.append(dict(image_id=r.image_id, part=r.part, patient_id=r.patient_id, scale=s, h=img.shape[0], w=img.shape[1]))
    pd.DataFrame(rows).to_csv(ROOT / 'full.csv', index=False)
    print(len(rows), 'mammograms ·', pd.DataFrame(rows).part.value_counts().to_dict())


class Full(Dataset):
    def __init__(self, d, train):
        self.img = np.stack([cv2.imread(str(FULL / f'{i}.png'), cv2.IMREAD_GRAYSCALE) for i in d.image_id])
        self.msk = np.stack([cv2.imread(str(FULL / f'{i}_mask.png'), cv2.IMREAD_GRAYSCALE) > 127 for i in d.image_id])
        self.train = train

    def __len__(self):
        return len(self.img)

    def __getitem__(self, i):
        x, m = self.img[i].astype(np.float32) / 255, self.msk[i].astype(np.float32)
        if self.train:
            if np.random.rand() < 0.5:
                x, m = x[:, ::-1], m[:, ::-1]
            if np.random.rand() < 0.5:
                x, m = x[::-1], m[::-1]
            x = np.clip((x - 0.5) * np.random.uniform(0.85, 1.15) + 0.5 + np.random.uniform(-0.06, 0.06), 0, 1)
        x = (np.ascontiguousarray(x) - MEAN) / STD
        return torch.from_numpy(x)[None].float(), torch.from_numpy(np.ascontiguousarray(m))[None]


class Finder(nn.Module):
    """DeepLabV3 with a MobileNetV3-Large backbone (COCO weights), one output channel: "mass here"."""

    def __init__(self, pretrained=True):
        super().__init__()
        # not pretrained = about to load our own weights: no ImageNet download at all (works offline / in the cloud)
        self.net = seg.deeplabv3_mobilenet_v3_large(weights=seg.DeepLabV3_MobileNet_V3_Large_Weights.DEFAULT if pretrained else None,
                                                    weights_backbone=None, aux_loss=None)
        self.net.aux_classifier = None
        self.net.classifier[4] = nn.Conv2d(256, 1, 1)

    def forward(self, x):
        return self.net(x.expand(-1, 3, -1, -1))['out']


def _loss(z, m):
    z = z.float()
    p = torch.sigmoid(z)
    dice = 1 - (2 * (p * m).sum((1, 2, 3)) + 1) / (p.sum((1, 2, 3)) + m.sum((1, 2, 3)) + 1)
    return F.binary_cross_entropy_with_logits(z, m, pos_weight=torch.tensor(10.0, device=z.device)) + dice.mean()


@torch.no_grad()
def heat(model, x):
    """Probability map for a batch, averaged with its left-right mirror."""
    model.train(False)
    return 0.5 * (torch.sigmoid(model(x).float()) + torch.sigmoid(model(x.flip(3)).float()).flip(3))


def peak(p):
    """(y, x) of the strongest blob: the maximum of the lightly blurred map."""
    b = cv2.GaussianBlur(p, (0, 0), 6)
    return np.unravel_index(b.argmax(), b.shape)


def score(model, d):
    """Per mammogram: does the finder's peak fall inside a radiologist outline (a 'hit')? + Dice of the mask at 0.5."""
    ds = Full(d, False)
    out = []
    for i in range(len(ds)):
        x, m = ds[i]
        p = heat(model, x[None].to(DEV))[0, 0].cpu().numpy()
        y0, x0 = peak(p)
        mk = m[0].numpy() > 0.5
        pr = p > 0.5
        out.append(dict(image_id=d.image_id.iloc[i], hit=bool(mk[y0, x0]),
                        dice=2 * (pr & mk).sum() / max(pr.sum() + mk.sum(), 1), mask_share=mk.mean()))
    return pd.DataFrame(out)


def train(max_epochs=40, patience=8, bs=8, lr=3e-4, seed=0):
    torch.manual_seed(seed)
    np.random.seed(seed)
    d = pd.read_csv(ROOT / 'full.csv')
    # drop_last: 521 % 8 = 1, and batch-norm cannot learn from a batch of one image
    tr = DataLoader(Full(d[d.part == 'train'], True), bs, shuffle=True, drop_last=True)
    va = DataLoader(Full(d[d.part == 'val'], False), bs)
    model = Finder().to(DEV)
    opt = torch.optim.AdamW(model.parameters(), lr=lr, weight_decay=1e-4)
    sched = torch.optim.lr_scheduler.ReduceLROnPlateau(opt, factor=0.3, patience=3)
    scaler = torch.amp.GradScaler(enabled=DEV == 'cuda')
    best, best_state, wait, hist = np.inf, None, 0, []
    for ep in range(1, max_epochs + 1):
        t0 = time.time()
        model.train()
        tl = []
        for x, m in tr:
            with torch.autocast(DEV, dtype=torch.float16, enabled=DEV == 'cuda'):
                z = model(x.to(DEV))
            loss = _loss(z, m.to(DEV))
            opt.zero_grad()
            scaler.scale(loss).backward()
            scaler.step(opt)
            scaler.update()
            tl.append(loss.item())
        model.train(False)
        with torch.no_grad(), torch.autocast(DEV, dtype=torch.float16, enabled=DEV == 'cuda'):
            vl = np.mean([_loss(model(x.to(DEV)), m.to(DEV)).item() for x, m in va])
        sched.step(vl)
        hist.append(dict(epoch=ep, train_loss=float(np.mean(tl)), val_loss=float(vl), seconds=time.time() - t0))
        print(f'  finder · epoch {ep:2d} · train {np.mean(tl):.3f} · val {vl:.3f} · {time.time() - t0:.1f}s', flush=True)
        if vl < best - 1e-4:
            best, wait, best_state = vl, 0, copy.deepcopy(model.state_dict())
        else:
            wait += 1
            if wait >= patience:
                break
    model.load_state_dict(best_state)
    MODELS.mkdir(parents=True, exist_ok=True)
    torch.save(model.state_dict(), MODELS / 'finder.pt')
    RESULTS.mkdir(exist_ok=True)
    pd.DataFrame(hist).to_csv(RESULTS / 'richa_finder_history.csv', index=False)
    t = score(model, d[d.part == 'test'])
    t.to_csv(RESULTS / 'richa_finder_test.csv', index=False)
    print(f'test: peak inside an outline for {100 * t.hit.mean():.1f} % of {len(t)} mammograms '
          f'(a random point: {100 * t.mask_share.mean():.1f} %) · Dice {t.dice.mean():.3f}')


def load():
    """The finder's weights: the repo's packed half-precision copy if present (any computer), else the training folder."""
    packed = Path(__file__).resolve().parent / 'richa_models' / 'finder.pt'
    model = Finder(pretrained=False).to(DEV)
    model.load_state_dict(torch.load(packed if packed.exists() else MODELS / 'finder.pt', map_location=DEV))
    return model.train(False)


if __name__ == '__main__':
    {'prep': prep, 'train': train}[sys.argv[1]]()
