// Partie d'Emna — facteur héréditaire / profil de risque.
// Les questions de la patiente correspondent aux variables du jeu de données
// BCSC Risk Factors Dataset (Breast Cancer Surveillance Consortium, 6,8 millions de mammographies).
// Codage identique à la documentation BCSC → les réponses entrent telles quelles dans le modèle.
//
// Le réseau de neurones BCSC (sigmoïde, entropie croisée, rétropropagation) sera entraîné
// dans le notebook Fulla_risque_BCSC.ipynb puis exporté dans risk_weights.dart (FullaRiskModel).

import 'dart:math' as math;

part 'risk_weights.dart';

/// Âge écrit (« 45 ans », « 40 à 49 ans », « Moins de 30 ans ») → âge en années.
double? ageOf(String? s) => _mid(s);

double? _mid(String? s) {
  if (s == null) return null;
  final t = s.toLowerCase();
  final n = [for (final m in RegExp(r'\d+(?:[.,]\d+)?').allMatches(t)) double.parse(m.group(0)!.replaceAll(',', '.'))];
  if (n.isEmpty) return null;
  if (t.contains('moins')) return n.first - 5;
  if (t.contains('plus')) return n.first + 5;
  if (n.length >= 2) return (n[0] + n[1]) / 2;
  return n.first;
}

int? _yn(String? s) {
  if (s == null) return null;
  final t = s.toLowerCase();
  if (t.startsWith('oui')) return 1;
  if (t.startsWith('non')) return 0;
  return null; // je ne sais pas
}

/// Réponses (id → texte) → variables BCSC codées. null = inconnu (« je ne sais pas »).
Map<String, int?> bcscCodes(Map<String, String> a) {
  final age = ageOf(a['age']);
  final int? ageGroup = age == null ? null : (age < 30 ? 1 : (((age - 30) / 5).floor() + 2).clamp(2, 13));

  int? menarche() {
    final s = (a['age_menarche'] ?? '').toLowerCase();
    if (s.startsWith('avant')) return 2;
    if (s.startsWith('12')) return 1;
    if (s.startsWith('14')) return 0;
    return null;
  }

  int? firstBirth() {
    final s = (a['age_first_birth'] ?? '').toLowerCase();
    if (s.startsWith('pas')) return 4;
    if (s.startsWith('avant')) return 0;
    if (s.startsWith('20')) return 1;
    if (s.startsWith('25')) return 2;
    if (s.startsWith('30')) return 3;
    return null;
  }

  int? menopause() {
    final s = (a['menopaus'] ?? '').toLowerCase();
    if (s.startsWith('non')) return 1;
    if (s.contains('operation') || s.contains('opération')) return 3;
    if (s.startsWith('oui')) return 2;
    return null;
  }

  final meno = menopause();
  return {
    'age_group_5_years': ageGroup,
    'first_degree_hx': _yn(a['first_degree_hx']),
    'age_menarche': menarche(),
    'age_first_birth': firstBirth(),
    'current_hrt': meno == 1 ? 0 : _yn(a['current_hrt']),
    'menopaus': meno,
    'bmi_group': bmiGroup(a['poids'], a['taille']),
    'biophx': _yn(a['biophx']), // posée au médecin, mais PAS utilisée par le modèle (fuite de la cible)
  };
}

double? bmi(String? poids, String? taille) {
  final kg = _mid(poids);
  var cm = _mid(taille);
  if (kg == null || cm == null) return null;
  if (cm < 3) cm *= 100;
  return kg / ((cm / 100) * (cm / 100));
}

int? bmiGroup(String? poids, String? taille) {
  final b = bmi(poids, taille);
  if (b == null) return null;
  if (b < 25) return 1;
  if (b < 30) return 2;
  if (b < 35) return 3;
  return 4;
}

/// Score d'Eisinger simplifié (déclaratif) : aide à décider une consultation d'oncogénétique.
/// Barème : mutation BRCA connue 5 ; cancer du sein avant 30 ans 4, 30–39 ans 3, 40–49 ans 2, 50–70 ans 1 ;
/// cancer du sein chez un homme 4 ; cancer de l'ovaire 4.  ≥ 5 : indication forte · 3–4 : à discuter.
(int, String) eisinger(Map<String, String> a) {
  var s = 0;
  if (_yn(a['brca']) == 1) s += 5;
  if (_yn(a['first_degree_hx']) == 1) {
    final t = (a['fdr_age'] ?? '').toLowerCase();
    if (t.startsWith('avant 30')) {
      s += 4;
    } else if (t.startsWith('30')) {
      s += 3;
    } else if (t.startsWith('40')) {
      s += 2;
    } else if (t.startsWith('50') || t.startsWith('je')) {
      s += 1; // âge inconnu : compté au minimum
    }
  }
  if (_yn(a['autre_femme']) == 1) s += 1; // au minimum (âge non demandé)
  if (_yn(a['homme']) == 1) s += 4;
  if (_yn(a['ovaire']) == 1) s += 4;
  final txt = s >= 5 ? 'indication forte d’oncogénétique' : (s >= 3 ? 'oncogénétique à discuter' : 'pas d’indication');
  return (s, txt);
}

enum RiskTier { habituel, augmente, eleve }

/// Réseau de neurones sur les variables BCSC (entraîné, poids dans risk_weights.dart).
class FullaRiskModel {
  static const bool trained = true;
  static const features = _RiskWeights.features;
  static const prevalence = _RiskWeights.prev;
  static const aucTest = _RiskWeights.aucTest;
  static const aucTestLr = _RiskWeights.aucTestLr;
  static const nTrain = _RiskWeights.nTrain;

  static const labels = {
    'age_group_5_years': 'Âge',
    'first_degree_hx': 'Mère / sœur / fille atteinte',
    'age_menarche': 'Âge des premières règles',
    'age_first_birth': 'Âge au premier enfant',
    'current_hrt': 'Traitement hormonal',
    'menopaus': 'Ménopause',
    'bmi_group': 'IMC',
  };

  static double _sig(double z) => 1 / (1 + math.exp(-z));

  /// Une prédiction avec toutes les variables connues.
  static double net(Map<String, int> c) => _net(c);

  static double _net(Map<String, int> c) {
    final x = <double>[];
    for (final f in features) {
      for (final v in _RiskWeights.cats[f]!) {
        x.add(c[f] == v ? 1 : 0);
      }
    }
    var out = _RiskWeights.b2;
    for (var j = 0; j < _RiskWeights.b1.length; j++) {
      var z = _RiskWeights.b1[j];
      for (var i = 0; i < x.length; i++) {
        if (x[i] != 0) z += _RiskWeights.W1[i][j];
      }
      out += _RiskWeights.W2[j] * _sig(z);
    }
    return _sig(out);
  }

  /// Probabilité (0–1). Une variable inconnue (null ou hors catégories) est remplacée par
  /// la moyenne des prédictions sur ses catégories, pondérée par leur fréquence dans les données.
  static double predict(Map<String, int?> codes) {
    var combos = <(Map<String, int>, double)>[(<String, int>{}, 1.0)];
    for (final f in features) {
      final v = codes[f];
      final cats = _RiskWeights.cats[f]!;
      if (v != null && cats.contains(v)) {
        combos = [for (final (m, w) in combos) ({...m, f: v}, w)];
      } else {
        final fr = _RiskWeights.freq[f]!;
        combos = [
          for (final (m, w) in combos)
            for (var k = 0; k < cats.length; k++) ({...m, f: cats[k]}, w * fr[k]),
        ];
      }
    }
    var p = 0.0, tot = 0.0;
    for (final (m, w) in combos) {
      p += w * _net(m);
      tot += w;
    }
    return p / tot;
  }

  /// Risque relatif par rapport à la moyenne des femmes du jeu de données.
  static double rr(double p) => p / prevalence;

  static RiskTier tier(double p) => p >= _RiskWeights.tHigh ? RiskTier.eleve : (p >= _RiskWeights.tMid ? RiskTier.augmente : RiskTier.habituel);

  static String tierLabel(RiskTier t) => switch (t) {
        RiskTier.habituel => 'risque habituel',
        RiskTier.augmente => 'risque augmenté',
        RiskTier.eleve => 'risque élevé · mammographie prioritaire',
      };

  /// Poids de chaque réponse pour CETTE patiente : p(réponse donnée) − p(si la réponse était inconnue).
  /// Positif = la réponse augmente le risque.
  static Map<String, double> contributions(Map<String, int?> codes) {
    final p = predict(codes);
    return {
      for (final f in features)
        if (codes[f] != null) f: p - predict({...codes, f: null}),
    };
  }

  /// Codes depuis le texte « age_group_5_years=8 first_degree_hx=1 … » enregistré avec le formulaire.
  static Map<String, int?> parse(String s) {
    final out = <String, int?>{};
    for (final part in s.split(' ')) {
      final kv = part.split('=');
      if (kv.length == 2) out[kv[0]] = int.tryParse(kv[1]);
    }
    // anciens formulaires : 9 voulait dire « inconnu » (sauf pour l'âge)
    for (final k in out.keys.toList()) {
      if (k != 'age_group_5_years' && out[k] == 9) out[k] = null;
    }
    return out;
  }
}
