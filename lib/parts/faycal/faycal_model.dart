// PARTIE FAYÇAL — modèle « cancer dans l'année » (BCSC Risk Estimation Dataset).
// Réseau de neurones (sortie sigmoïde, entropie croisée, rétropropagation) entraîné dans
// Fulla_faycal_double_lecture.ipynb ; poids exportés dans faycal_weights.dart.
// + SHAP exact (fond = 100 profils d'entraînement) pour expliquer chaque conseil.
import 'dart:math' as math;

part 'faycal_weights.dart';

class FaycalModel {
  static bool get trained => _FW.trained;
  static const features = _FW.features;
  static const cats = _FW.cats;
  static const prevalence = _FW.prev;
  /// seuil au-dessus duquel la double lecture est conseillée
  static const tDouble = _FW.tDouble;
  static const aucTest = _FW.aucTest;
  static const aucTestLr = _FW.aucTestLr;
  static const capture = _FW.capture; // part des cancers de l'année dans le groupe « double lecture » (test)
  static const share = _FW.share; // part des femmes envoyées en double lecture (test)

  static const labels = {
    'agegrp': 'Âge',
    'menopaus': 'Ménopause',
    'density': 'Densité mammaire',
    'bmi': 'IMC',
    'agefirst': 'Premier enfant',
    'nrelbc': 'Parentes atteintes',
    'brstproc': 'Geste sur le sein avant',
    'lastmamm': 'Dernière mammographie',
    'hrt': 'Traitement hormonal',
  };

  /// libellé de chaque code, par variable
  static const codeLabels = <String, Map<int, String>>{
    'agegrp': {1: '35–39 ans', 2: '40–44 ans', 3: '45–49 ans', 4: '50–54 ans', 5: '55–59 ans', 6: '60–64 ans', 7: '65–69 ans', 8: '70–74 ans', 9: '75–79 ans', 10: '80–84 ans'},
    'menopaus': {0: 'non ménopausée', 1: 'ménopausée'},
    'density': {1: 'graisseuse', 2: 'fibroglandulaire éparse', 3: 'dense hétérogène', 4: 'extrêmement dense'},
    'bmi': {1: '< 25', 2: '25–30', 3: '30–35', 4: '≥ 35'},
    'agefirst': {0: 'avant 30 ans', 1: 'à 30 ans ou plus', 2: 'pas d’enfant'},
    'nrelbc': {0: 'aucune', 1: 'une', 2: 'deux ou plus'},
    'brstproc': {0: 'non', 1: 'oui'},
    'lastmamm': {0: 'normale', 1: 'faux positif'},
    'hrt': {0: 'non', 1: 'oui'},
  };

  static double _sig(double z) => 1 / (1 + math.exp(-z));

  /// Probabilité de cancer dans l'année (toutes les variables connues).
  static double predict(Map<String, int> c) {
    if (!trained) return prevalence;
    // one-hot : seules les cases actives comptent (une par variable)
    var off = 0;
    final idx = <int>[];
    for (final f in features) {
      final k = cats[f]!.indexOf(c[f] ?? -1);
      if (k >= 0) idx.add(off + k);
      off += cats[f]!.length;
    }
    var out = _FW.b2;
    for (var j = 0; j < _FW.b1.length; j++) {
      var z = _FW.b1[j];
      for (final i in idx) {
        z += _FW.W1[i][j];
      }
      out += _FW.W2[j] * _sig(z);
    }
    return _sig(out);
  }

  static bool doubleReading(double p) => p >= tDouble;

  /// SHAP exact : contribution de chaque variable (fond = 100 profils d'entraînement).
  static (double base, Map<String, double> phi) shap(Map<String, int> c) {
    final n = features.length;
    final bg = _FW.background;
    if (!trained || bg.isEmpty) return (prevalence, {for (final f in features) f: 0.0});
    final cache = <int, double>{};
    double v(int mask) => cache.putIfAbsent(mask, () {
          var s = 0.0;
          for (final b in bg) {
            s += predict({for (var j = 0; j < n; j++) features[j]: (mask & (1 << j)) != 0 ? c[features[j]]! : b[j]});
          }
          return s / bg.length;
        });
    int fact(int k) => k <= 1 ? 1 : k * fact(k - 1);
    int bits(int m) {
      var k = 0;
      while (m != 0) {
        k += m & 1;
        m >>= 1;
      }
      return k;
    }

    final phi = <String, double>{};
    for (var i = 0; i < n; i++) {
      var s = 0.0;
      for (var m = 0; m < (1 << n); m++) {
        if ((m & (1 << i)) != 0) continue;
        final k = bits(m);
        s += fact(k) * fact(n - k - 1) / fact(n) * (v(m | (1 << i)) - v(m));
      }
      phi[features[i]] = s;
    }
    return (v(0), phi);
  }

  /// Mammographies « du jour » : vrais profils du jeu de validation (avec le vrai résultat à 1 an).
  static List<(Map<String, int>, bool)> get demoDay => [
        for (final r in _FW.demo) ({for (var j = 0; j < features.length; j++) features[j]: r[j]}, r[features.length] == 1),
      ];
}
