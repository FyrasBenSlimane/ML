"""Richa inside the app: export her finder and her eyes to ONNX, so the app runs them itself (no server, never offline).

  richa_finder.onnx  x [1, 1, 768, 448] (letterboxed, normalised) → heat [768, 448]  (sigmoid, averaged with the mirror)
  richa_eyes.onnx    x [1, 1, 352, 352] (centre window of the crop) → shape [3, 4], margin [3, 5] (softmax per network),
               cams [3, 9, 11, 11]

Grad-CAM needs no gradient here: the head is a plain mean-pool + linear layer, so d logit / d feature is the same
everywhere (W / area) and Grad-CAM = ReLU(Σ_k W[t, k] · f_k), up to a constant that the normalisation removes.
The app picks t = 4 + argmax(margin) per network, as richa_pipeline.words does.
Weights are stored in half precision (Cast to float32 when loaded) — the same 16-bit weights as richa_models/.

Usage (from ml/ryma):  python export_richa_onnx.py      → assets/ryma/richa_{finder,eyes}.onnx + a check on the demo set
(assets/ryma/ also holds onnxruntime-web 1.20.1, MIT licence: ort.wasm.min.mjs + ort-wasm-simd-threaded.{mjs,wasm})
"""
from pathlib import Path

import cv2
import numpy as np
import onnx
import onnxruntime as ort
import torch
from onnx import helper, numpy_helper, TensorProto
from torch import nn

import richa_finder as rf
import richa_pipeline as rp
from richa_eyes import MEAN, SEEDS, STD, load

BEST = 'v2_b3'
OUT = Path(__file__).resolve().parents[2] / 'assets' / 'ryma'      # pubspec lists assets/ryma/ (not its sub-folders)
DEMO = Path(__file__).resolve().parent / 'richa_demo'


class FinderOnnx(nn.Module):
    def __init__(self, finder):
        super().__init__()
        self.f = finder

    def forward(self, x):
        return 0.5 * (torch.sigmoid(self.f(x)) + torch.sigmoid(self.f(x.flip(3))).flip(3))[0, 0]


class EyesOnnx(nn.Module):
    def __init__(self, eyes):
        super().__init__()
        self.eyes = nn.ModuleList(eyes)

    def forward(self, x):
        shapes, margins, cams = [], [], []
        for m in self.eyes:
            f = m.features(x.expand(-1, 3, -1, -1))[0]                            # [C, h, w]
            z = m.head(f.mean((1, 2)))
            shapes.append(z[:4].softmax(0))
            margins.append(z[4:9].softmax(0))
            cams.append(torch.einsum('tc,chw->thw', m.head.weight[:9], f))
        return torch.stack(shapes), torch.stack(margins), torch.stack(cams)


def half_weights(path):
    """Store every large float32 weight as float16 + a Cast back to float32 (onnxruntime folds it at load)."""
    g = onnx.load(path)
    nodes = []
    for init in g.graph.initializer:
        if init.data_type == TensorProto.FLOAT and np.prod(init.dims) >= 1024:
            w = numpy_helper.to_array(init).astype(np.float16)
            name = init.name
            init.CopyFrom(numpy_helper.from_array(w, name + '_h'))
            nodes.append(helper.make_node('Cast', [name + '_h'], [name], to=TensorProto.FLOAT))
    for n in reversed(nodes):
        g.graph.node.insert(0, n)
    onnx.save(g, path)


def export(model, x, path, outputs):
    # a new wrapper starts in training mode, and the exporter restores that mode on every child afterwards
    # (batch-norm would then use batch statistics) → switch it off first
    model.train(False)
    torch.onnx.export(model, x, str(path), input_names=['x'], output_names=outputs, opset_version=17, dynamo=False)
    half_weights(str(path))
    print(f'{path.name}: {path.stat().st_size / 1e6:.1f} MB')


def check(finder, eyes):
    """The exported models against the Python reading (CPU 'fast' mode: one view per network) on the 6 demo mammograms."""
    sf, se = ort.InferenceSession(str(OUT / 'richa_finder.onnx')), ort.InferenceSession(str(OUT / 'richa_eyes.onnx'))
    worst, ok = 0.0, True
    for p in sorted(DEMO.glob('*.jpg')):
        img = cv2.imread(str(p), cv2.IMREAD_GRAYSCALE)
        small, s = rf.letterbox(img)
        x = ((small.astype(np.float32) / 255 - MEAN) / STD)[None, None]
        heat = sf.run(None, {'x': x})[0]
        with torch.no_grad():
            ref = rf.heat(finder, torch.from_numpy(x))[0, 0].numpy()
        cx, cy, side, *_ = rp.locate(finder, img)
        crop, _ = rp.square(img, cx, cy, side)
        o = (rp.CROP - 352) // 2
        w = ((crop[o:o + 352, o:o + 352].astype(np.float32) / 255 - MEAN) / STD)[None, None]
        ps, pm, _ = se.run(None, {'x': w})
        rs, rm, _ = rp.words(eyes, crop, cam=False)
        dh, de = np.abs(heat - ref).max(), max(np.abs(ps.mean(0) - rs).max(), np.abs(pm.mean(0) - rm).max())
        same = ps.mean(0).argmax() == rs.argmax() and pm.mean(0).argmax() == rm.argmax()
        worst, ok = max(worst, de), ok and same
        print(f'  {p.stem}: finder map {dh:.5f} (largest pixel) · words {de:.5f} · same shape + margin: {same}')
    # float rounding in another order: well under 1 percentage point, and never a different word
    print('OK' if ok and worst < 0.01 else 'TOO DIFFERENT', f'(worst word difference {worst:.5f})')


if __name__ == '__main__':
    rp.FAST = True                                         # the app reads one view per network, like a CPU
    OUT.mkdir(parents=True, exist_ok=True)
    finder = rf.load().cpu().float().train(False)
    eyes = [load('concepts', s, BEST).cpu().float().train(False) for s in SEEDS]
    rp.DEV = 'cpu'
    with torch.no_grad():
        export(FinderOnnx(finder), torch.zeros(1, 1, rf.H, rf.W), OUT / 'richa_finder.onnx', ['heat'])
        export(EyesOnnx(eyes), torch.zeros(1, 1, 352, 352), OUT / 'richa_eyes.onnx', ['shape', 'margin', 'cams'])
    check(finder, eyes)
