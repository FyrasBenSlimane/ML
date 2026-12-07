"""PARTIE NAJD — image de cytoponction → 30 mesures WDBC → réseau de Najd (objectifs 3, 4 et 5).

Objectif 3 : image_to_features() avec OpenCV : on trouve les noyaux, on mesure chaque noyau comme dans WDBC
             (rayon, texture, périmètre, aire, lissé, compacité, concavité, points concaves, symétrie, dimension
             fractale), puis moyenne / erreur-type / « pire » (moyenne des 3 plus grandes valeurs) = 30 valeurs.
Objectif 4 : décalage de domaine Zenodo (C2 bénin / C5 malin) : nos mesures ne sont pas à l'échelle de WDBC
             (autre microscope, autre coloration). On recale chaque mesure sur WDBC avec les patchs C2 d'une moitié
             des lames (calibration), et on évalue sur l'autre moitié (test), jamais vue.
Objectif 5 : patchs inexploitables (C1 = matériel insuffisant) : trop peu de noyaux ou image floue → « non
             exploitable » ; seuils choisis sur la calibration.

Le même algorithme est réécrit en Dart dans lib/parts/najd/najd_vision.dart (l'app le fait tourner dans le
navigateur) ; ce script écrit ses constantes de calibration dans lib/parts/najd/najd_vision_calib.dart.

Données : Zenodo 20763900 (CC BY 4.0), « A Multi-Center Breast FNAC Cytology Dataset … C1-C5 » ;
patchs téléchargés dans ml/najd/zenodo/patches/{C1,C2,C5}/ (non versionnés, trop gros).
  pip install opencv-python-headless numpy pandas scikit-learn h5py remotezip
  python -I ml/najd/image_to_features.py --download # ~400 Mo lus dans patches.zip (9,6 Go) sans tout télécharger
  python -I ml/najd/image_to_features.py            # calibre, évalue, écrit najd_vision_calib.dart
"""
import json
import math
import os
import random
import sys

import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
PATCHES = os.path.join(HERE, 'zenodo', 'patches')

MPP = 0.25          # µm par pixel des patchs Zenodo (scanner 40x)
WORK_MPP = 0.25     # résolution native du scanner 40x (les patchs sont petits ; les grands sont réduits)
MAX_SIDE = 1024     # plafond de taille (même règle dans l'app)
AREA_UM2 = (12.0, 450.0)  # aire plausible d'un noyau (µm²)
SOLIDITY = 0.80     # noyau isolé ≈ convexe ; amas de noyaux collés : rejeté
NAMES = ['radius', 'texture', 'perimeter', 'area', 'smoothness', 'compactness', 'concavity', 'concave points',
         'symmetry', 'fractal_dimension']


def load(path, mpp=MPP):
    """Image RGB réduite à ~WORK_MPP µm/pixel (et au plus MAX_SIDE) ; renvoie (rgb, µm par pixel)."""
    bgr = cv2.imread(path, cv2.IMREAD_COLOR)
    f = max(1, round(WORK_MPP / mpp))
    h, w = bgr.shape[:2]
    f = max(f, math.ceil(max(h, w) / f / MAX_SIDE) * f)
    bgr = bgr[: h // f * f, : w // f * f]  # bords coupés : moyenne exacte de blocs f x f (même règle en Dart)
    bgr = cv2.resize(bgr, (w // f, h // f), interpolation=cv2.INTER_AREA)
    return cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB), mpp * f


def gray_of(rgb):
    r, g, b = [rgb[..., i].astype(np.float32) for i in range(3)]
    return np.clip(0.299 * r + 0.587 * g + 0.114 * b, 0, 255).astype(np.uint8)


def otsu(values):
    hist = np.bincount(values.ravel(), minlength=256).astype(np.float64)
    p = hist / max(hist.sum(), 1)
    omega = np.cumsum(p)
    mu = np.cumsum(p * np.arange(256))
    with np.errstate(divide='ignore', invalid='ignore'):
        s = (mu[-1] * omega - mu) ** 2 / (omega * (1 - omega))
    return int(np.nanargmax(s))


def chamfer(mask):
    """Distance au fond (chanfrein 3x3 : 1 et 1,4142), deux passes ; hors du masque = fond. Même calcul en Dart."""
    m = np.pad(mask, 1)
    h, w = m.shape
    d = np.where(m > 0, 1e9, 0.0)
    r2 = math.sqrt(2)
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if d[y, x]:
                d[y, x] = min(d[y, x], d[y, x - 1] + 1, d[y - 1, x] + 1, d[y - 1, x - 1] + r2, d[y - 1, x + 1] + r2)
    for y in range(h - 2, 0, -1):
        for x in range(w - 2, 0, -1):
            if d[y, x]:
                d[y, x] = min(d[y, x], d[y, x + 1] + 1, d[y + 1, x] + 1, d[y + 1, x + 1] + r2, d[y + 1, x - 1] + r2)
    return d[1:-1, 1:-1]


def split(comp):
    """Sépare des noyaux collés (ligne de partage des eaux sur la distance) : cœurs = distance ≥ moitié du maximum,
    puis chaque cœur regagne ses pixels du plus profond au plus proche du bord. Renvoie la liste des masques."""
    import heapq
    d = chamfer(comp)
    n, cores = cv2.connectedComponents((d >= 0.5 * d.max()).astype(np.uint8), connectivity=8)
    if n - 1 < 2:
        return [comp]
    lab = cores.astype(np.int32)
    h, w = comp.shape
    heap = [(-d[y, x], y, x) for y, x in zip(*np.nonzero(lab))]
    heapq.heapify(heap)
    while heap:
        _, y, x = heapq.heappop(heap)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                yy, xx = y + dy, x + dx
                if 0 <= yy < h and 0 <= xx < w and comp[yy, xx] and lab[yy, xx] == 0:
                    lab[yy, xx] = lab[y, x]
                    heapq.heappush(heap, (-d[yy, xx], yy, xx))
    return [(lab == i).astype(np.uint8) for i in range(1, n)]


def nuclei(rgb, um):
    """Masques des noyaux : gris flouté, double Otsu (fond clair → cellules → noyaux les plus sombres), ouverture,
    composantes connexes ; un amas (pas assez convexe ou trop grand) est séparé en noyaux ; chaque noyau est gardé
    si son aire et sa solidité sont plausibles. Renvoie (gris, [(contour Nx2 (x, y), masque, aire)], netteté)."""
    gray = gray_of(rgb)
    blur = cv2.blur(gray, (5, 5))
    t1 = otsu(blur)                         # sépare le fond clair du matériel cellulaire
    dark = blur[blur < t1]
    t2 = otsu(dark) if dark.size > 50 else t1  # dans le matériel : les noyaux sont la partie la plus sombre
    mask = (blur < t2).astype(np.uint8)
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (3, 3))
    mask = cv2.morphologyEx(mask, cv2.MORPH_OPEN, k, iterations=2)
    n, lab, stats, _ = cv2.connectedComponentsWithStats(mask, connectivity=8)
    lo, hi = AREA_UM2[0] / um ** 2, AREA_UM2[1] / um ** 2
    H, W = mask.shape
    out = []

    def keep(piece, x, y):
        a = int(piece.sum())
        cs, _ = cv2.findContours(piece, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
        c = max(cs, key=len)[:, 0, :] + [x, y]
        hull_area = max(cv2.contourArea(cv2.convexHull(c.astype(np.int32))), 1)
        return c, a, a / hull_area

    for i in range(1, n):
        x, y, w, h, a = stats[i]
        if a < lo or x == 0 or y == 0 or x + w >= W or y + h >= H:
            continue
        comp = (lab[y:y + h, x:x + w] == i).astype(np.uint8)
        c, a, sol = keep(comp, x, y)
        pieces = [comp] if (sol >= SOLIDITY and a <= hi) else split(comp)
        for piece in pieces:
            c, a, sol = keep(piece, x, y)
            if lo <= a <= hi and sol >= SOLIDITY:
                full = np.zeros_like(mask, dtype=bool)
                full[y:y + h, x:x + w] = piece > 0
                out.append((c.astype(np.float64), full, a))
    sharp = float(cv2.Laplacian(gray, cv2.CV_64F).var())
    return gray, out, sharp


def nucleus_features(c, inside, area_px, gray, um):
    """Les 10 mesures d'un noyau (unités : µm, µm², gris 0-255)."""
    m = c.mean(axis=0)
    d = np.hypot(*(c - m).T)
    radius = d.mean()
    texture = float(gray[inside].std())
    seg = np.hypot(*np.diff(np.vstack([c, c[:1]]), axis=0).T)
    perimeter = seg.sum()
    area = float(area_px)
    smooth = np.abs(d - (np.roll(d, 1) + np.roll(d, -1)) / 2).mean() / radius
    compact = perimeter ** 2 / (4 * math.pi * area) - 1.0
    hull = cv2.convexHull(c.astype(np.int32))
    hull_area = max(cv2.contourArea(hull), 1.0)
    concavity = (hull_area - area) / hull_area
    concave_pts = 0
    if len(c) > 8:
        defects = cv2.convexityDefects(c.astype(np.int32), cv2.convexHull(c.astype(np.int32), returnPoints=False))
        if defects is not None:
            concave_pts = int((defects.reshape(-1, 4)[:, 3] / 256.0 > 0.1 * radius).sum())
    half = len(d) // 2
    symmetry = np.abs(d[:half] - d[half:2 * half]).mean() / (2 * radius) if half else 0.0
    # dimension fractale : longueur du contour mesurée avec des « règles » de 1, 2, 4, 8 points
    steps = [s for s in (1, 2, 4, 8) if len(c) // s >= 4]
    lengths = [np.hypot(*np.diff(np.vstack([c[::s], c[:1]]), axis=0).T).sum() for s in steps]
    fractal = -np.polyfit(np.log(steps), np.log(lengths), 1)[0] if len(steps) >= 2 else 0.0
    return [radius * um, texture, perimeter * um, area * um * um, smooth, compact, concavity,
            concave_pts / max(perimeter * um, 1e-9), symmetry, fractal]


def image_to_features(path, mpp=MPP):
    """Objectif 3 : image → (30 valeurs dans l'ordre WDBC brutes (avant recalage), infos qualité)."""
    rgb, um = load(path, mpp)
    gray, nucs, sharp = nuclei(rgb, um)
    info = {'nuclei': len(nucs), 'sharpness': sharp, 'um_per_px': um}
    if len(nucs) < 3:
        return None, info
    f = np.array([nucleus_features(c, ins, a, gray, um) for c, ins, a in nucs])
    mean = f.mean(axis=0)
    se = f.std(axis=0, ddof=1) / math.sqrt(len(f))
    worst = np.sort(f, axis=0)[-3:].mean(axis=0)
    return np.concatenate([mean, se, worst]), info


# ------------------------------------------------------------------ modèle de Najd (mêmes poids que l'app)
def najd_model():
    """Même chargement que gen_najd_dart.py : .keras lu comme zip + h5py, scaler refait sur le même split train
    (le pickle scaler_wdbc.joblib n'est jamais chargé). Renvoie p_malin(x) pour UN vecteur de 30 valeurs."""
    import io, zipfile
    import h5py
    import pandas as pd
    from sklearn.model_selection import train_test_split
    from sklearn.preprocessing import StandardScaler
    pkg = os.path.join(HERE, 'package')
    cols = json.load(open(os.path.join(pkg, 'config_modele.json')))['feature_names_dans_l_ordre']
    with zipfile.ZipFile(os.path.join(pkg, 'ann_wdbc.keras')) as z:
        with h5py.File(io.BytesIO(z.read('model.weights.h5')), 'r') as h:
            w1, b1 = h['layers/dense/vars/0'][()], h['layers/dense/vars/1'][()]
            w2, b2 = h['layers/dense_1/vars/0'][()], h['layers/dense_1/vars/1'][()]
    df = pd.read_csv(os.path.join(pkg, 'data.csv'))
    X = df[cols].to_numpy(dtype=float)
    y = (df['diagnosis'] == 'M').astype(int).to_numpy()
    sc = StandardScaler().fit(train_test_split(X, y, test_size=0.2, stratify=y, random_state=42)[0])

    def p_malin(x):
        h1 = np.maximum(sc.transform(np.asarray(x, dtype=float)[None]) @ w1 + b1, 0)
        z = (h1 @ w2 + b2)[0]
        return float(1 / (1 + math.exp(-(z[1] - z[0]))))
    return p_malin, cols


def wdbc_stats():
    import csv
    cols = json.load(open(os.path.join(HERE, 'package', 'config_modele.json')))['feature_names_dans_l_ordre']
    X = np.array([[float(r[k]) for k in cols] for r in csv.DictReader(open(os.path.join(HERE, 'package', 'data.csv')))])
    return X.mean(axis=0), X.std(axis=0)


def main():
    files = []
    for cls in ('C1', 'C2', 'C5'):
        d = os.path.join(PATCHES, cls)
        files += [(os.path.join(d, f), cls) for f in sorted(os.listdir(d)) if f.endswith('.png')]
    slide = lambda p: os.path.basename(p).split('_')[0]  # noqa: E731
    slides = sorted({slide(p) for p, _ in files})
    random.Random(42).shuffle(slides)
    calib_slides = set(slides[: len(slides) // 2])  # séparation par LAME : aucune lame dans les deux moitiés

    rows = []
    for i, (p, cls) in enumerate(files):
        x, info = image_to_features(p)
        rows.append({'file': os.path.basename(p), 'cls': cls, 'split': 'calib' if slide(p) in calib_slides else 'test',
                     'x': None if x is None else x.tolist(), **info})
        if i % 50 == 0:
            print(f'{i}/{len(files)}', flush=True)

    # objectif 4 : recalage affine par mesure, SANS étiquette : tous les patchs C2 + C5 de la calibration
    # ramenés à la moyenne / l'écart-type de tout WDBC. (Essayé aussi : « C2 → bénins WDBC », AUC calibration
    # 0,60 contre 0,65 : on garde celui-ci, choisi sur la calibration seulement.)
    mu_w, sd_w = wdbc_stats()
    cal = np.array([r['x'] for r in rows if r['split'] == 'calib' and r['cls'] in ('C2', 'C5') and r['x'] is not None])
    a = sd_w / (cal.std(axis=0) + 1e-9)
    b = mu_w - a * cal.mean(axis=0)

    model, _ = najd_model()

    def p_malin(x):
        return model(np.array(x) * a + b)

    # objectif 5 : qualité. Seuils sur la calibration : nombre de noyaux et netteté sous lesquels C1 domine.
    calib = [r for r in rows if r['split'] == 'calib']
    min_nuclei = 8
    sharp_c2 = sorted(r['sharpness'] for r in calib if r['cls'] != 'C1')
    min_sharp = sharp_c2[int(0.02 * len(sharp_c2))] if sharp_c2 else 0.0  # 2 % des bons patchs au plus refusés

    def usable(r):
        return r['x'] is not None and r['nuclei'] >= min_nuclei and r['sharpness'] >= min_sharp

    for r in rows:
        r['p'] = p_malin(r['x']) if usable(r) else None

    # seuils recalibrés pour les photos (le réseau transféré est moins sûr que sur WDBC) :
    # vert = sous le 10e centile des C5 (≤ 10 % des malins en vert), rouge = au-dessus du 90e centile des C2
    c5 = [r['p'] for r in calib if r['cls'] == 'C5' and r['p'] is not None]
    c2 = [r['p'] for r in calib if r['cls'] == 'C2' and r['p'] is not None]
    t_low = float(np.percentile(c5, 10))
    t_high = max(float(np.percentile(c2, 90)), t_low + 0.05)

    def colour(r):
        if r['p'] is None:
            return 'gris'
        return 'vert' if r['p'] < t_low else ('rouge' if r['p'] >= t_high else 'orange')

    report = {}
    for split in ('calib', 'test'):
        s = [r for r in rows if r['split'] == split]
        rep = {}
        for cls in ('C1', 'C2', 'C5'):
            rc = [r for r in s if r['cls'] == cls]
            rep[cls] = {k: sum(colour(r) == k for r in rc) for k in ('vert', 'orange', 'rouge', 'gris')}
            rep[cls]['n'] = len(rc)
        pos = [r['p'] for r in s if r['cls'] == 'C5' and r['p'] is not None]
        neg = [r['p'] for r in s if r['cls'] == 'C2' and r['p'] is not None]
        auc = (sum((p > q) + 0.5 * (p == q) for p in pos for q in neg) / (len(pos) * len(neg))) if pos and neg else None
        rep['auc_C2_C5'] = auc
        report[split] = rep
    report['seuils'] = {'min_nuclei': min_nuclei, 'min_sharpness': min_sharp, 't_low': t_low, 't_high': t_high}
    print(json.dumps(report, indent=1))
    json.dump({'report': report, 'rows': rows}, open(os.path.join(HERE, 'zenodo', 'results.json'), 'w'))

    # constantes pour l'app (Dart)
    fmt = lambda v: '[' + ', '.join(f'{x:.6g}' for x in v) + ']'  # noqa: E731
    dart = f"""// GÉNÉRÉ par ml/najd/image_to_features.py — ne pas modifier à la main.
// Recalage Zenodo → WDBC (objectif 4) et seuils de qualité (objectif 5), calculés sur la moitié « calibration »
// des lames ; résultats sur l'autre moitié dans ml/najd/FICHE_NAJD.md.
part of 'najd_vision.dart';

class _VC {{
  static const a = {fmt(a)};
  static const b = {fmt(b)};
  static const minNuclei = {min_nuclei};
  static const minSharpness = {min_sharp:.6g};
  static const tLow = {t_low:.6g};
  static const tHigh = {t_high};
  static const workMpp = {WORK_MPP};
  static const maxSide = {MAX_SIDE};
  static const areaUm2 = ({AREA_UM2[0]}, {AREA_UM2[1]});
  static const solidity = {SOLIDITY};
}}
"""
    open(os.path.join(ROOT, 'lib', 'parts', 'najd', 'najd_vision_calib.dart'), 'w').write(dart)
    print('écrit lib/parts/najd/najd_vision_calib.dart')


def download():
    """Échantillon reproductible (graine 42) : tous les C1 accessibles, 120 C2, 120 C5, au plus 3 patchs par lame,
    lus directement dans patches.zip de Zenodo (requêtes partielles HTTP), sans télécharger les 9,6 Go."""
    import collections
    from remotezip import RemoteZip
    url = 'https://zenodo.org/records/20763900/files/patches.zip?download=1'
    with RemoteZip(url) as z:
        names = [i.filename for i in z.infolist() if not i.is_dir()]
        by = collections.defaultdict(list)
        for n in names:
            by[n.split('/')[-2]].append(n)
        rng = random.Random(42)
        for cls, k, out in (('I', 33, 'C1'), ('II', 120, 'C2'), ('V', 120, 'C5')):
            per = collections.defaultdict(list)
            for n in by[cls]:
                per[n.split('/')[1]].append(n)
            slides = list(per)
            rng.shuffle(slides)
            chosen = []
            while len(chosen) < k:
                before = len(chosen)
                for s in slides:
                    if per[s] and sum(c.split('/')[1] == s for c in chosen) < 3 and len(chosen) < k:
                        chosen.append(per[s].pop(rng.randrange(len(per[s]))))
                if len(chosen) == before:
                    break
            os.makedirs(os.path.join(PATCHES, out), exist_ok=True)
            for n in chosen:
                dst = os.path.join(PATCHES, out, os.path.basename(n))
                if not os.path.exists(dst):
                    open(dst, 'wb').write(z.read(n))
            print(out, len(chosen))


if __name__ == '__main__':
    download() if '--download' in sys.argv else main()
