"""Richa's full reading of a mammogram, shared by the reading-room server and the notebook:
finder → place of the mass (or the doctor's tap) → the square around it → Richa's eyes (several networks averaged,
4 views each) → P(shape), P(margin) + where she looked (Grad-CAM). Pinky Promise then decides from the words.
"""
import cv2
import numpy as np
import torch

import richa_finder as rf
from richa_data import CONTEXT, CROP
from richa_eyes import DEV, MEAN, STD, gradcam


def locate(finder, img):
    """Full mammogram (8-bit grey, any size) → (centre x, centre y, square side) in its pixels, the finder's heat map
    (cropped to the image, letterbox scale) and the peak's strength."""
    small, s = rf.letterbox(img)
    x = torch.from_numpy((small.astype(np.float32) / 255 - MEAN) / STD)[None, None].to(DEV)
    p = rf.heat(finder, x)[0, 0].cpu().numpy()[:round(img.shape[0] * s), :round(img.shape[1] * s)]
    py, px = rf.peak(p)
    blob = p > max(0.3, 0.5 * p[py, px])                     # the region around the peak gives the size of the square
    _, lab = cv2.connectedComponents(blob.astype(np.uint8))
    ys, xs = np.nonzero(lab == lab[py, px]) if blob[py, px] else (np.array([py]), np.array([px]))
    side = CONTEXT * max(np.ptp(ys) + 1, np.ptp(xs) + 1) / s
    return px / s, py / s, side, p, s, float(p[py, px])


def square(img, cx, cy, side):
    """The CROP × CROP square around (cx, cy), padded with black at the borders — like the training crops.
    The side never goes below ~6 % of the image height (tiny marks still get some context)."""
    side = int(max(side, 0.06 * img.shape[0]))
    big = cv2.copyMakeBorder(img, side, side, side, side, cv2.BORDER_CONSTANT, value=0)
    y0, x0 = int(cy - side / 2) + side, int(cx - side / 2) + side
    return cv2.resize(big[y0:y0 + side, x0:x0 + side], (CROP, CROP), interpolation=cv2.INTER_AREA), side


FAST = DEV == 'cpu'      # a computer without a graphics card: 1 view per network, Grad-CAM from one network (~4× faster)


def words(eyes, crop, cam=True):
    """Richa's eyes on one square: (P(shape) 4, P(margin) 5, Grad-CAM CROP × CROP or None), averaged over networks."""
    t = torch.from_numpy((crop.astype(np.float32) / 255 - MEAN) / STD)[None, None].to(DEV)
    ps, pm, cams = [], [], []
    for k, m in enumerate(eyes):
        o = (CROP - m.size) // 2
        win = t[..., o:o + m.size, o:o + m.size]
        with torch.no_grad():
            z = [m(v).float() for v in ([win] if FAST else [win, win.flip(3), win.flip(2), win.transpose(2, 3)])]
        ps.append(torch.stack([zz[:, :4].softmax(1) for zz in z]).mean(0)[0].cpu().numpy())
        pm.append(torch.stack([zz[:, 4:9].softmax(1) for zz in z]).mean(0)[0].cpu().numpy())
        if cam and not (FAST and k > 0):
            c = np.zeros((CROP, CROP), np.float32)
            c[o:o + m.size, o:o + m.size] = gradcam(m, crop, 4 + int(pm[-1].argmax()))
            cams.append(c)
    return np.mean(ps, 0), np.mean(pm, 0), (np.mean(cams, 0) if cam else None)
