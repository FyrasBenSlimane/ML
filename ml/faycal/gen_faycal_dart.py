import json, sys
m = json.load(open(sys.argv[1])); F = m['features']
fl = lambda v: '[' + ', '.join(repr(round(x, 6)) for x in v) + ']'
rows = lambda R: '[\n' + ',\n'.join('    [' + ', '.join(str(int(v)) for v in r) + ']' for r in R) + ',\n  ]'
W1 = '[\n' + ',\n'.join('    ' + fl(r) for r in m['W1']) + ',\n  ]'
cats = '{\n' + ''.join(f"    '{c}': {m['cats'][c]},\n" for c in F) + '  }'
open(sys.argv[2], 'w').write(f"""// GÉNÉRÉ par Fulla_faycal_double_lecture.ipynb — ne pas modifier à la main.
// BCSC Risk Estimation Dataset · cible : cancer (invasif ou in situ) dans l'année après la mammographie.
// Réseau one-hot → {m['H']} sigmoïde → 1 sigmoïde · Taguchi L9 : H={m['H']}, α={m['alpha']}, {m['epochs']} époques.
// AUC test : réseau {m['auc_test']:.3f} · régression logistique {m['auc_test_lr']:.3f} · double lecture de {100*m['share']:.0f} % des femmes → {100*m['capture']:.0f} % des cancers de l'année.
part of 'faycal_model.dart';

class _FW {{
  static const trained = true;
  static const features = <String>{json.dumps(F)};
  static const cats = <String, List<int>>{cats};
  static const W1 = <List<double>>{W1};
  static const b1 = <double>{fl(m['b1'])};
  static const W2 = <double>{fl(m['W2'])};
  static const b2 = {m['b2']!r};
  static const prev = {m['prev']!r};
  static const tDouble = {m['tDouble']!r};
  static const aucTest = {m['auc_test']!r};
  static const aucTestLr = {m['auc_test_lr']!r};
  static const capture = {m['capture']!r};
  static const share = {m['share']!r};
  /// 100 profils d'entraînement (fond SHAP)
  static const background = <List<int>>{rows(m['background'])};
  /// 12 mammographies « du jour » : profil + vrai résultat à 1 an (dernière colonne)
  static const demo = <List<int>>{rows(m['demo'])};
}}
""")
print('ok')
