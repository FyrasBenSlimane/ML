"""Richa's eyes — the CBIS-DDSM masses: download, labels mapped to Pinky Promise's vocabulary, and lesion crops.

Source: CBIS-DDSM (Sawyer-Lee et al., TCIA 2016, doi:10.7937/K9/TCIA.2016.7O02S9CY, CC BY 3.0) through two public
Hugging Face copies: FLARE25-Agent-Xray/CBIS-DDSM-SEG (full mammograms + lesion masks, official train/test split)
and ACSG-64/CBIS-DDSM-description-corrected (the radiologists' shape / margin / BI-RADS / pathology table).

The images (~2 GB) live OUTSIDE the repo (RICHA_DATA, default: <project>/richa_data); only code is committed.
Usage (from ml/ryma):  python richa_data.py   → downloads, then writes crops/*.png and labels.csv
"""
import os
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import cv2
import numpy as np
import pandas as pd
import requests

ROOT = Path(os.environ.get('RICHA_DATA', Path(__file__).resolve().parents[3] / 'richa_data'))
SEG = 'https://huggingface.co/datasets/FLARE25-Agent-Xray/CBIS-DDSM-SEG/resolve/main/'
DESC = 'https://huggingface.co/datasets/ACSG-64/CBIS-DDSM-description-corrected/resolve/main/'
CROP = 384          # saved crop size (pixels); training uses random 320 crops of it
CONTEXT = 1.6       # crop side = CONTEXT × the longest side of the mask's box: the margin needs its surroundings
MIN_SIDE = 256      # tiny lesions still get some context (in original pixels)

# CBIS words → the UCI codes Pinky Promise already speaks (pinky_data.NAMES)
SHAPE = {'ROUND': 1, 'OVAL': 2, 'LOBULATED': 3, 'IRREGULAR': 4}
MARGIN = {'CIRCUMSCRIBED': 1, 'MICROLOBULATED': 2, 'OBSCURED': 3, 'ILL_DEFINED': 4, 'SPICULATED': 5}


def _code(text, table):
    """'LOBULATED-IRREGULAR' → the most suspicious known part (here 4). Words outside the UCI vocabulary
    (architectural distortion, lymph node, asymmetries…) → None: no shape label for that mass."""
    codes = [table[w] for w in str(text).split('-') if w in table]
    return max(codes) if codes else None


def _get(url, dest):
    if dest.exists() and dest.stat().st_size > 0:
        return
    dest.parent.mkdir(parents=True, exist_ok=True)
    r = requests.get(url, timeout=120)
    r.raise_for_status()
    tmp = dest.with_suffix(dest.suffix + '.part')
    tmp.write_bytes(r.content)
    tmp.replace(dest)


def table():
    """One row per mass that has a full image + mask, with Pinky Promise labels.
    Columns: case_id, patient_id, split, image_path, mask_path, shape, margin, birads, subtlety, malignant."""
    raw = ROOT / 'raw'
    _get(SEG + 'dataset_info.csv', raw / 'dataset_info.csv')
    for f in ['mass_case_description_train_set.csv', 'mass_case_description_test_set.csv']:
        _get(DESC + f, raw / f)
    seg = pd.read_csv(raw / 'dataset_info.csv')
    seg = seg[seg.abnormality_type == 'mass']
    desc = pd.concat([pd.read_csv(raw / f) for f in ['mass_case_description_train_set.csv',
                                                    'mass_case_description_test_set.csv']])
    desc['case_id'] = (desc.patient_id + '_' + desc['left or right breast'] + '_' + desc['image view'] + '_'
                       + desc['abnormality id'].astype(str))
    desc = desc.drop_duplicates('case_id')
    d = seg[['case_id', 'patient_id', 'split', 'image_path', 'mask_path']].merge(
        desc[['case_id', 'mass shape', 'mass margins', 'assessment', 'subtlety', 'pathology']], on='case_id', how='inner')
    d['shape'] = d['mass shape'].map(lambda t: _code(t, SHAPE))
    d['margin'] = d['mass margins'].map(lambda t: _code(t, MARGIN))
    d['birads'] = d.assessment
    d['malignant'] = (d.pathology == 'MALIGNANT').astype(int)
    return d[['case_id', 'patient_id', 'split', 'image_path', 'mask_path', 'shape', 'margin', 'birads',
              'subtlety', 'malignant']].reset_index(drop=True)


def download(d, workers=8):
    files = [p for p in pd.concat([d.image_path, d.mask_path])]
    with ThreadPoolExecutor(workers) as ex:
        list(ex.map(lambda p: _get(SEG + p, ROOT / 'raw' / p), files))


def crop(image_path, mask_path):
    """A square around the mask's bounding box (CONTEXT × its longest side), padded with black at the borders,
    resized to CROP × CROP, 8-bit grey. Returns (crop, mask crop)."""
    img = cv2.imread(str(image_path), cv2.IMREAD_GRAYSCALE)
    msk = cv2.imread(str(mask_path), cv2.IMREAD_GRAYSCALE)
    if msk.shape != img.shape:
        msk = cv2.resize(msk, img.shape[::-1], interpolation=cv2.INTER_NEAREST)
    ys, xs = np.nonzero(msk > 127)
    cy, cx = (ys.min() + ys.max()) / 2, (xs.min() + xs.max()) / 2
    side = int(max(MIN_SIDE, CONTEXT * max(ys.max() - ys.min(), xs.max() - xs.min())))
    y0, x0 = int(cy - side / 2), int(cx - side / 2)
    pad = side
    img = cv2.copyMakeBorder(img, pad, pad, pad, pad, cv2.BORDER_CONSTANT, value=0)
    msk = cv2.copyMakeBorder(msk, pad, pad, pad, pad, cv2.BORDER_CONSTANT, value=0)
    c = img[y0 + pad:y0 + pad + side, x0 + pad:x0 + pad + side]
    m = msk[y0 + pad:y0 + pad + side, x0 + pad:x0 + pad + side]
    return (cv2.resize(c, (CROP, CROP), interpolation=cv2.INTER_AREA),
            cv2.resize(m, (CROP, CROP), interpolation=cv2.INTER_NEAREST))


def build():
    d = table()
    print(f'{len(d)} masses · {d.patient_id.nunique()} women · download to {ROOT}')
    download(d)
    out = ROOT / 'crops'
    out.mkdir(parents=True, exist_ok=True)
    for r in d.itertuples():
        dest = out / f'{r.case_id}.png'
        if not dest.exists():
            c, m = crop(ROOT / 'raw' / r.image_path, ROOT / 'raw' / r.mask_path)
            cv2.imwrite(str(dest), c)
            cv2.imwrite(str(out / f'{r.case_id}_mask.png'), m)
    d.to_csv(ROOT / 'labels.csv', index=False)
    print(d.split.value_counts().to_dict(), '· malignant share', round(d.malignant.mean(), 3))
    print('shape labels:', d['shape'].value_counts(dropna=False).to_dict())
    print('margin labels:', d['margin'].value_counts(dropna=False).to_dict())
    return d


if __name__ == '__main__':
    build()
