"""package/ann_wdbc.keras + package/data.csv → lib/parts/najd/najd_weights.dart.
Usage (depuis ml/najd) : python3 -I gen_najd_dart.py
Sécurité : scaler_wdbc.joblib n'est PAS chargé (pickle = exécution de code). On refait le StandardScaler
sur le même split train (test_size=0.2, stratify, random_state=42) ; le .keras est lu comme zip + h5py (sans TensorFlow)."""
import io, json, zipfile
from pathlib import Path

import h5py
import numpy as np
import pandas as pd
from sklearn.metrics import accuracy_score, precision_score, recall_score, roc_auc_score
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import StandardScaler

PKG = Path('package')
cfg = json.loads((PKG / 'config_modele.json').read_text(encoding='utf-8'))
cols = cfg['feature_names_dans_l_ordre']

# Architecture vérifiée dans config.json : Dense 30 relu → Dropout 0.1 (ignoré en inférence) → Dense 2 softmax.
with zipfile.ZipFile(PKG / 'ann_wdbc.keras') as z:
    kinds = [(l['class_name'], l['config'].get('units'), l['config'].get('activation')) for l in json.loads(z.read('config.json'))['config']['layers']]
    assert kinds == [('InputLayer', None, None), ('Dense', 30, 'relu'), ('Dropout', None, None), ('Dense', 2, 'softmax')], kinds
    with h5py.File(io.BytesIO(z.read('model.weights.h5')), 'r') as h:
        w1, b1 = h['layers/dense/vars/0'][()], h['layers/dense/vars/1'][()]  # Keras : noyau (entrées, sorties)
        w2, b2 = h['layers/dense_1/vars/0'][()], h['layers/dense_1/vars/1'][()]

df = pd.read_csv(PKG / 'data.csv')
ids = df['id'].astype(str).to_numpy()
X = df[cols].to_numpy(dtype=float)
y = (df['diagnosis'] == 'M').astype(int).to_numpy()
Xtr, Xte, ytr, yte, idtr, idte = train_test_split(X, y, ids, test_size=0.2, stratify=y, random_state=42)
sc = StandardScaler().fit(Xtr)


def p_malin(x):
    h1 = np.maximum(sc.transform(x) @ w1 + b1, 0)
    z = h1 @ w2 + b2
    e = np.exp(z - z.max(axis=1, keepdims=True))
    return (e / e.sum(axis=1, keepdims=True))[:, 1]


T_HIGH = cfg['seuil_decision']
pte, ptr = p_malin(Xte), p_malin(Xtr)
pred = (pte >= T_HIGH).astype(int)
met = {'acc': accuracy_score(yte, pred), 'recall': recall_score(yte, pred), 'precision': precision_score(yte, pred), 'auc': roc_auc_score(yte, pte)}
print('test :', {k: round(v, 4) for k, v in met.items()}, '| notebook (moyenne 10 graines) :', cfg['test_final_10_graines']['moyenne'])
assert met['acc'] >= 0.95, 'précision trop basse : ordre des couches ou transposition faux'

# Seuils choisis sur TRAIN uniquement. Marge de sécurité : t_low = (plus petite p des malins train) / 2,
# pour qu'un malin un peu moins typique que ceux du train ne tombe pas dans « vert ».
min_m = float(ptr[ytr == 1].min())
T_LOW = min_m / 2
assert T_LOW < T_HIGH
print(f'train : min p(malin) des malins = {min_m:.6f} → tLow = {T_LOW:.6f}, tHigh = {T_HIGH}')

feu = np.where(pte >= T_HIGH, 'rouge', np.where(pte >= T_LOW, 'orange', 'vert'))
for c in ('vert', 'orange', 'rouge'):
    print(f'test {c:6s}: {int((feu == c).sum()):3d} cas dont {int(((feu == c) & (yte == 1)).sum())} malins')

# shortcut: plage plausible = [min*0.5, max*1.5] du train, proxy en attendant la détection de patch inutilisable (pipeline image OpenCV).
lo, hi = Xtr.min(axis=0), Xtr.max(axis=0)
out_te = ((Xte < lo * 0.5) | (Xte > hi * 1.5)).any(axis=1).sum()
print('test inexploitables (hors plage) :', int(out_te))

for i in [0, 1, int(np.argmax(feu == 'orange'))]:  # 2 premiers cas test + le premier orange
    print(f'réf index {i} id {idte[i]} label={yte[i]} p={pte[i]:.10f} feu={feu[i]}')

out = Path(__file__).resolve().parents[2] / 'lib/parts/najd/najd_weights.dart'
out.parent.mkdir(parents=True, exist_ok=True)
lst = lambda v: '[' + ', '.join(repr(float(x)) for x in v) + ']'
mat = lambda m: '[' + ', '.join(lst(r) for r in m) + ']'
ech = ',\n    '.join(f"Echantillon('{i}', {lst(x)}, {'true' if l else 'false'})" for i, x, l in zip(idte, Xte, yte))
out.write_text(f'''// GÉNÉRÉ par ml/najd/gen_najd_dart.py depuis package/ann_wdbc.keras + data.csv (scaler refait sur le split train) — ne pas modifier à la main.
// Réseau 30 → 30 (relu) → 2 (softmax), p(malin) = sortie 1 · tLow = min p des malins train / 2 · tHigh = seuil de décision.
part of 'najd_model.dart';

class _NW {{
  static const features = <String>[{', '.join(f"'{c}'" for c in cols)}];
  static const mean = <double>{lst(sc.mean_)};
  static const std = <double>{lst(sc.scale_)};
  static const w1 = <List<double>>{mat(w1)};
  static const b1 = <double>{lst(b1)};
  static const w2 = <List<double>>{mat(w2)};
  static const b2 = <double>{lst(b2)};
  static const double tLow = {T_LOW!r}, tHigh = {float(T_HIGH)!r};
  static const min = <double>{lst(lo)};
  static const max = <double>{lst(hi)};
  static const metriques = <String, double>{{{', '.join(f"'{k}': {float(v)!r}" for k, v in met.items())}}};
  static const echantillons = <Echantillon>[
    {ech},
  ];
}}
''', encoding='utf-8')
print('écrit :', out)
