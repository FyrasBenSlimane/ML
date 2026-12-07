// PARTIE FYRAS — « Fulla Équilibre » : bilan sanguin et prévention.
// Réseau de neurones (sigmoïde, entropie croisée, rétropropagation) entraîné dans
// ml/fyras/Fulla_fyras_equilibre.ipynb (Breast Cancer Coimbra, plan robuste de Taguchi) ; poids dans fyras_weights.dart.
// Dart pur (aucun import Flutter) : testable avec `dart test`.
import 'dart:math' as math;

part 'fyras_weights.dart';

/// Un bilan sanguin enregistré (FullaStore : PatientRecord.bilans, à part des réponses du questionnaire).
class Bilan {
  const Bilan({required this.date, required this.values, required this.score, required this.programme});
  final String date; // AAAA-MM-JJ
  final Map<String, double> values;
  final double score;
  final bool programme;

  static const prefix = 'Bilan sanguin · ';

  (String, String) toAnswer() => (
        '$prefix$date',
        [for (final e in values.entries) '${e.key}=${e.value}', 'score=${score.toStringAsFixed(4)}', 'programme=${programme ? 1 : 0}'].join(';'),
      );

  static Bilan? fromAnswer(String key, String value) {
    if (!key.startsWith(prefix)) return null;
    final kv = <String, String>{for (final p in value.split(';')) if (p.contains('=')) p.split('=')[0]: p.split('=')[1]};
    final vals = <String, double>{for (final f in FyrasModel.features) if (double.tryParse(kv[f] ?? '') != null) f: double.parse(kv[f]!)};
    if (vals.length != FyrasModel.features.length) return null;
    return Bilan(date: key.substring(prefix.length), values: vals, score: double.tryParse(kv['score'] ?? '') ?? FyrasModel.predict(vals), programme: kv['programme'] == '1');
  }

  /// La liste après ajout (ou remplacement, même jour) de ce bilan.
  List<(String, String)> addTo(List<(String, String)> old) => [...old.where((a) => a.$1 != toAnswer().$1), toAnswer()];

  /// Tous les bilans d'une patiente, du plus ancien au plus récent.
  static List<Bilan> listFrom(List<(String, String)>? answers) =>
      [for (final (k, v) in answers ?? const <(String, String)>[]) if (Bilan.fromAnswer(k, v) case final b?) b]..sort((a, b) => a.date.compareTo(b.date));
}

enum Evolution { amelioration, stable, degradation }

class FyrasModel {
  static const features = _FW.features;
  static const labels = {'BMI': 'IMC', 'Glucose': 'Glycémie', 'Insulin': 'Insuline', 'Resistin': 'Résistine'};
  static const units = {'BMI': 'kg/m²', 'Glucose': 'mg/dL', 'Insulin': 'µU/mL', 'Resistin': 'ng/mL'};
  /// bornes plausibles de saisie (contrôle à la frontière : une faute de frappe ne doit pas produire un score)
  static const ranges = {'BMI': (12.0, 60.0), 'Glucose': (40.0, 400.0), 'Insulin': (1.0, 80.0), 'Resistin': (1.0, 100.0)};
  /// leviers modifiables proposés comme objectifs (IMC exclu : dans ces données il va dans le mauvais sens)
  static const levers = {'Glucose': 70.0, 'Insulin': 2.0};

  static const threshold = _FW.threshold, mdc = _FW.mdc, flip = _FW.flip, auc = _FW.auc, aucLr = _FW.aucLr;

  static double _sig(double z) => 1 / (1 + math.exp(-z.clamp(-30.0, 30.0)));

  static String? invalid(Map<String, double?> v) {
    for (final f in features) {
      final x = v[f];
      final (lo, hi) = ranges[f]!;
      if (x == null || x < lo || x > hi) return '${labels[f]} : entre ${lo.toStringAsFixed(0)} et ${hi.toStringAsFixed(0)} ${units[f]}';
    }
    return null;
  }

  /// Score 0–1 (ressemblance au profil sanguin des patientes atteintes). Jamais montré à la patiente.
  static double predict(Map<String, double> v) {
    final x = [
      for (var i = 0; i < features.length; i++)
        ((_FW.log[i] ? math.log(v[features[i]]!) : v[features[i]]!) - _FW.mean[i]) / _FW.std[i],
    ];
    var out = _FW.b2;
    for (var j = 0; j < _FW.b1.length; j++) {
      var z = _FW.b1[j];
      for (var i = 0; i < x.length; i++) {
        z += x[i] * _FW.w1[i][j];
      }
      out += _sig(z) * _FW.w2[j];
    }
    return _sig(out);
  }

  static bool aSurveiller(double p) => p >= threshold;

  /// Pour une femme « à surveiller » : la valeur à atteindre pour UN levier (le plus proche), null si aucun ne suffit.
  static Map<String, double> objectifs(Map<String, double> v) {
    final out = <String, double>{};
    for (final MapEntry(key: f, value: floor) in levers.entries) {
      for (var k = 1; k <= 200; k++) {
        final x = v[f]! - (v[f]! - floor) * k / 200;
        if (predict({...v, f: x}) < threshold) {
          out[f] = x;
          break;
        }
      }
    }
    return out;
  }

  /// Contrôle : le changement dépasse-t-il le bruit du labo (plus petit changement détectable) ?
  static Evolution evolution(double avant, double apres) =>
      avant - apres > mdc ? Evolution.amelioration : (apres - avant > mdc ? Evolution.degradation : Evolution.stable);

  /// Poids de chaque marqueur pour CETTE femme : score − score si le marqueur était à la moyenne des données.
  static Map<String, double> poids(Map<String, double> v) {
    final p = predict(v);
    return {
      for (var i = 0; i < features.length; i++)
        features[i]: p - predict({...v, features[i]: _FW.log[i] ? math.exp(_FW.mean[i]) : _FW.mean[i]}),
    };
  }
}
