// PARTIE NAJD — tri des cytoponctions (FNA) du sein en feu tricolore pour le technicien de labo.
// Réseau de neurones 30 → 30 (relu) → 2 (softmax) entraîné par Najd sur WDBC (ml/najd/package/ann_wdbc.keras) ;
// poids, scaler (refait sur le split train) et seuils dans najd_weights.dart. La décision finale reste au médecin.
// Dart pur (aucun import Flutter) : testable avec `dart test`.
import 'dart:math' as math;

part 'najd_weights.dart';

enum Feu { vert, orange, rouge, inexploitable }

/// Un cas du jeu test (pour la démo) : identifiant WDBC, 30 mesures dans l'ordre de [NajdModel.features], vrai diagnostic.
class Echantillon {
  const Echantillon(this.id, this.x, this.malin);
  final String id;
  final List<double> x;
  final bool malin;
}

class NajdModel {
  static const List<String> features = _NW.features;
  static const Map<String, String> labelsFr = {
    'radius_mean': 'Rayon (moy.)', 'texture_mean': 'Texture (moy.)', 'perimeter_mean': 'Périmètre (moy.)', 'area_mean': 'Aire (moy.)',
    'smoothness_mean': 'Régularité (moy.)', 'compactness_mean': 'Compacité (moy.)', 'concavity_mean': 'Concavité (moy.)',
    'concave points_mean': 'Points concaves (moy.)', 'symmetry_mean': 'Symétrie (moy.)', 'fractal_dimension_mean': 'Dim. fractale (moy.)',
    'radius_se': 'Rayon (é.-t.)', 'texture_se': 'Texture (é.-t.)', 'perimeter_se': 'Périmètre (é.-t.)', 'area_se': 'Aire (é.-t.)',
    'smoothness_se': 'Régularité (é.-t.)', 'compactness_se': 'Compacité (é.-t.)', 'concavity_se': 'Concavité (é.-t.)',
    'concave points_se': 'Points concaves (é.-t.)', 'symmetry_se': 'Symétrie (é.-t.)', 'fractal_dimension_se': 'Dim. fractale (é.-t.)',
    'radius_worst': 'Rayon (pire)', 'texture_worst': 'Texture (pire)', 'perimeter_worst': 'Périmètre (pire)', 'area_worst': 'Aire (pire)',
    'smoothness_worst': 'Régularité (pire)', 'compactness_worst': 'Compacité (pire)', 'concavity_worst': 'Concavité (pire)',
    'concave points_worst': 'Points concaves (pire)', 'symmetry_worst': 'Symétrie (pire)', 'fractal_dimension_worst': 'Dim. fractale (pire)',
  };

  static const double tLow = _NW.tLow, tHigh = _NW.tHigh;
  static const Map<String, double> metriques = _NW.metriques;
  static const List<Echantillon> echantillons = _NW.echantillons;

  static const Map<Feu, String> verdict = {Feu.vert: 'Probablement bénin', Feu.orange: 'Cas incertain', Feu.rouge: 'Probablement malin', Feu.inexploitable: 'Mesures non exploitables'};
  static const Map<Feu, String> action = {Feu.vert: 'Dossier traité plus vite', Feu.orange: 'Envoi prioritaire à un spécialiste', Feu.rouge: 'Envoi prioritaire à un spécialiste', Feu.inexploitable: 'Refaire la mesure (aucun verdict)'};

  /// Probabilité de malin : scaler → dense relu → dense softmax, sortie 1.
  static double pMalin(List<double> x) {
    final z = [for (var i = 0; i < features.length; i++) (x[i] - _NW.mean[i]) / _NW.std[i]];
    final o = List<double>.of(_NW.b2);
    for (var j = 0; j < _NW.b1.length; j++) {
      var h = _NW.b1[j];
      for (var i = 0; i < z.length; i++) {
        h += z[i] * _NW.w1[i][j];
      }
      if (h <= 0) continue; // relu
      for (var k = 0; k < o.length; k++) {
        o[k] += h * _NW.w2[j][k];
      }
    }
    // softmax à 2 sorties = sigmoïde de la différence
    return 1 / (1 + math.exp((o[0] - o[1]).clamp(-700.0, 700.0)));
  }

  /// null si les mesures sont utilisables, sinon la raison en français.
  // shortcut: plage = [min×0,5 ; max×1,5] du train, proxy en attendant la détection de patch inutilisable du pipeline image (OpenCV).
  static String? invalid(List<double?> x) {
    if (x.length != features.length) return '${features.length} mesures attendues, ${x.length} reçues';
    for (var i = 0; i < features.length; i++) {
      final v = x[i];
      final lo = _NW.min[i] * 0.5, hi = _NW.max[i] * 1.5;
      if (v == null || v.isNaN || v < 0 || v < lo || v > hi) {
        return '${labelsFr[features[i]]} : ${v == null || v.isNaN ? 'valeur manquante' : 'valeur $v'}, attendu entre ${_fmt(lo)} et ${_fmt(hi)}';
      }
    }
    return null;
  }

  /// Plage vue à l'entraînement (min, max) pour la mesure i : sert de repère à la saisie guidée.
  static (double, double) plage(int i) => (_NW.min[i], _NW.max[i]);

  static String fmt(double v) => _fmt(v);

  static String _fmt(double v) => v >= 100 ? '${v.round()}' : v.toStringAsPrecision(3);

  static Feu feu(List<double?> x) {
    if (invalid(x) != null) return Feu.inexploitable;
    final p = pMalin([for (final v in x) v!]);
    return p >= tHigh ? Feu.rouge : (p >= tLow ? Feu.orange : Feu.vert);
  }
}
