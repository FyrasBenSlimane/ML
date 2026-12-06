"""Saves the 6 CBIS-DDSM TEST mammograms that the reading room offers as examples, as JPEG files the "patient" can
send from the app during a demo (Richa never trained on them). → <RICHA_DATA>/demo_mammograms/*.jpg
Usage (from ml/ryma):  python richa_demo_files.py
"""
import cv2

import richa_finder as rf
from richa_data import ROOT

out = ROOT / 'demo_mammograms'
out.mkdir(exist_ok=True)
for r in rf.images().query("part == 'test'").sample(6, random_state=3).itertuples():
    img = cv2.imread(str(ROOT / 'raw' / r.image_path), cv2.IMREAD_GRAYSCALE)
    img = cv2.resize(img, (round(img.shape[1] * 1800 / img.shape[0]), 1800), interpolation=cv2.INTER_AREA)
    cv2.imwrite(str(out / f'{r.image_id}.jpg'), img, [cv2.IMWRITE_JPEG_QUALITY, 92])
print(sorted(p.name for p in out.iterdir()))
