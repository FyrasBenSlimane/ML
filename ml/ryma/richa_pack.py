"""Packs what Richa's reading room needs on ANY computer into the repo (no 2 GB dataset, no GPU needed):
  richa_models/  the chosen eyes (v2_b3, 3 networks) + the finder, in half precision (~83 MB)
  richa_demo/    the 6 CBIS-DDSM TEST mammograms offered as examples (never trained on)
Usage (from ml/ryma, on the training computer):  python richa_pack.py
"""
import shutil
from pathlib import Path

import torch

from richa_data import ROOT
from richa_eyes import MODELS, SEEDS

HERE = Path(__file__).resolve().parent
PACKED, DEMO = HERE / 'richa_models', HERE / 'richa_demo'
CHOSEN = 'v2_b3'                                      # chosen on validation (notebook, section 10)


def half(src, dst):
    """Float tensors → float16 (half the size; they are cast back to float32 when loaded). Counters stay as they are."""
    sd = torch.load(src, map_location='cpu')
    torch.save({k: v.half() if v.is_floating_point() else v for k, v in sd.items()}, dst)
    print(f'{dst.name}: {src.stat().st_size / 2**20:.1f} MB → {dst.stat().st_size / 2**20:.1f} MB')


if __name__ == '__main__':
    PACKED.mkdir(exist_ok=True)
    DEMO.mkdir(exist_ok=True)
    for s in SEEDS:
        half(MODELS / f'{CHOSEN}_concepts_{s}.pt', PACKED / f'{CHOSEN}_concepts_{s}.pt')
    half(MODELS / 'finder.pt', PACKED / 'finder.pt')
    for f in sorted((ROOT / 'demo_mammograms').glob('*.jpg')):
        shutil.copy(f, DEMO / f.name)
    print('demo mammograms:', sorted(p.name for p in DEMO.glob('*.jpg')))
