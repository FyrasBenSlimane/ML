"""Richa's new look: cuts the Canva illustration (AI-generated in Ryma's Canva, white background) out onto a
transparent background for the app (assets/ryma/richa.png).

Only the white that touches the border is removed (flood fill), so the white frills, the boots' fur and the eye
sparkles stay; the outline is softened with "colour to alpha" against white, and the boots cut by the page edge
fade out instead of ending on a straight line.

Usage (from ml/ryma):  python make_richa_art.py <canva_export.png>
"""
import sys
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / 'assets' / 'ryma' / 'richa.png'
NEAR_WHITE = 238          # a pixel this light (all channels) can be background
SIDE = 768                # final square side in pixels (plenty for a 260 px fairy on a 3× phone screen)


def background(rgb):
    """Near-white pixels connected to the border (4-neighbour flood fill)."""
    h, w, _ = rgb.shape
    light = rgb.min(axis=2) >= NEAR_WHITE
    bg = np.zeros((h, w), bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if light[y, x] and not bg[y, x]:
                bg[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if light[y, x] and not bg[y, x]:
                bg[y, x] = True
                q.append((y, x))
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and light[ny, nx] and not bg[ny, nx]:
                bg[ny, nx] = True
                q.append((ny, nx))
    return bg


def dilate(mask, n):
    m = mask.copy()
    for _ in range(n):
        m[1:] |= m[:-1].copy()
        m[:-1] |= m[1:].copy()
        m[:, 1:] |= m[:, :-1].copy()
        m[:, :-1] |= m[:, 1:].copy()
    return m


def main():
    src = Image.open(sys.argv[1]).convert('RGB')
    rgb = np.asarray(src).astype(np.float32)
    bg = background(rgb.astype(np.uint8))
    alpha = np.where(bg, 0.0, 1.0)
    # soft outline: in a thin band next to the background, white is turned into transparency
    band = dilate(bg, 2) & ~bg
    a = (255 - rgb.min(axis=2)) / (255 - 0.0)
    a = np.clip(a / 0.5, 0, 1)                       # mid-grey and darker = fully opaque
    alpha[band] = np.minimum(alpha[band], a[band])
    col = rgb.copy()
    k = np.maximum(alpha, 1e-3)[..., None]
    col[band] = np.clip((rgb[band] - (1 - k[band]) * 255) / k[band], 0, 255)
    # the page edge cut the boots: fade the last rows instead of a straight line
    h = alpha.shape[0]
    fade = 28
    alpha[h - fade:] *= np.linspace(1, 0, fade)[:, None]
    rgba = np.dstack([col, alpha * 255]).astype(np.uint8)
    img = Image.fromarray(rgba, 'RGBA')
    # square with a small margin, then the app size
    box = img.getbbox()
    cut = img.crop(box)
    side = max(cut.size) + 24
    sq = Image.new('RGBA', (side, side), (0, 0, 0, 0))
    sq.paste(cut, ((side - cut.width) // 2, side - cut.height - 4))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    sq.resize((SIDE, SIDE), Image.LANCZOS).save(OUT, optimize=True)
    scale = SIDE / side
    off = ((side - cut.width) // 2 - box[0], side - cut.height - 4 - box[1])
    print(f'saved {OUT} ({OUT.stat().st_size // 1024} KB) - source->app: x*{scale:.4f}+{off[0] * scale:.1f}, y*{scale:.4f}+{off[1] * scale:.1f}')
    print(f'background {bg.mean() * 100:.1f} % of the page')


if __name__ == '__main__':
    main()
