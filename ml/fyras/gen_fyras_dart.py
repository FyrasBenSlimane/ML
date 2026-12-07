"""fyras_model.json (export du notebook) → lib/parts/fyras/fyras_weights.dart.
Usage (depuis ml/fyras) : python gen_fyras_dart.py"""
import json
from pathlib import Path

m = json.loads(Path('fyras_model.json').read_text(encoding='utf-8'))
out = Path(__file__).resolve().parents[2] / 'lib/parts/fyras/fyras_weights.dart'
out.parent.mkdir(parents=True, exist_ok=True)
lst = lambda v: '[' + ', '.join(repr(float(x)) for x in v) + ']'
cols = ', '.join(f"'{c}'" for c in m['colonnes'])
out.write_text(f'''// GÉNÉRÉ par ml/fyras/gen_fyras_dart.py depuis fyras_model.json (Fulla_fyras_equilibre.ipynb) — ne pas modifier à la main.
// Réseau {len(m['colonnes'])} → {len(m['b1'])} (sigmoïde) → 1 (sigmoïde) · réglage Taguchi robuste : {m['reglage']}.
part of 'fyras_model.dart';

class _FW {{
  static const features = <String>[{cols}];
  static const log = <bool>[{', '.join('true' if b else 'false' for b in m['log'])}];
  static const mean = <double>{lst(m['moyenne'])};
  static const std = <double>{lst(m['ecart'])};
  static const w1 = <List<double>>[{', '.join(lst(r) for r in m['W1'])}];
  static const b1 = <double>{lst(m['b1'])};
  static const w2 = <double>{lst(m['W2'])};
  static const double b2 = {m['b2']!r};
  static const double threshold = {m['seuil']!r}, mdc = {m['mdc']!r}, flip = {m['bascule']!r};
  static const double auc = {m['auc_cv']!r}, aucLr = {m['auc_lr']!r};
}}
''', encoding='utf-8')
print('écrit :', out)
