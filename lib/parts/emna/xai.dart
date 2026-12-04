// Partie d'Emna — XAI (chapitre 6) : explications des deux modèles, calculées sur le téléphone.
//   M1 (tri de la ponction, WDBC) : SHAP exact, contrefactuel, prototypes.
//   M2 (profil de risque, BCSC)   : SHAP exact sur les réponses connues.
// SHAP « interventionnel » : v(S) = moyenne de f quand les variables de S gardent la valeur de la patiente
// et les autres viennent d'un fond (100 cas du train). Propriété : base + Σφ = prédiction moyenne sur le fond.
import 'dart:math' as math;

import 'package:neuroscan/parts/emna/fulla_model.dart';
import 'package:neuroscan/parts/emna/risk_model.dart';

part 'xai_data.dart';

class ShapResult {
  const ShapResult(this.base, this.phi);
  final double base;
  final List<double> phi;
  double get total => base + phi.fold(0.0, (a, b) => a + b);
}

class Prototype {
  const Prototype(this.index, this.distance, this.malignant, this.values);
  final int index;
  final double distance;
  final bool malignant;
  final List<double> values;
}

class Counterfactual {
  const Counterfactual(this.feature, this.from, this.to);
  final int feature;
  final double from, to;
}

class FullaXai {
  static const agreeLime = _XaiData.agreeLime;
  static const agreeGrad = _XaiData.agreeGrad;

  static int _fact(int n) => n <= 1 ? 1 : n * _fact(n - 1);

  /// Valeurs de Shapley exactes pour n joueurs, à partir d'une fonction de valeur v(masque).
  static List<double> _shapley(int n, double Function(int mask) v) {
    final cache = <int, double>{};
    double val(int m) => cache.putIfAbsent(m, () => v(m));
    final phi = List<double>.filled(n, 0);
    final nf = _fact(n);
    for (var i = 0; i < n; i++) {
      for (var m = 0; m < (1 << n); m++) {
        if ((m & (1 << i)) != 0) continue;
        final s = _bits(m);
        final w = _fact(s) * _fact(n - s - 1) / nf;
        phi[i] += w * (val(m | (1 << i)) - val(m));
      }
    }
    return phi;
  }

  static int _bits(int m) {
    var c = 0;
    while (m != 0) {
      c += m & 1;
      m >>= 1;
    }
    return c;
  }

  // ---------------------------------------------------------------- M1 (WDBC)

  /// SHAP exact des 5 mesures pour une lame.
  static ShapResult shapM1(List<double> x) {
    final bg = _XaiData.m1Background;
    double v(int mask) {
      var s = 0.0;
      for (final b in bg) {
        s += FullaModel.predict([for (var j = 0; j < FullaModel.k; j++) (mask & (1 << j)) != 0 ? x[j] : b[j]]);
      }
      return s / bg.length;
    }

    return ShapResult(v(0), _shapley(FullaModel.k, v));
  }

  /// Plus petit changement d'UNE mesure (en écarts-types) qui fait changer la décision.
  /// toBenign = true : passer sous le seuil bas ; false : passer au-dessus du seuil haut.
  static Counterfactual? counterfactualM1(List<double> x, {bool toBenign = true}) {
    Counterfactual? best;
    var bestD = double.infinity;
    for (var j = 0; j < FullaModel.k; j++) {
      final lo = FullaModel.minV[j], hi = FullaModel.maxV[j];
      for (var s = 0; s <= 300; s++) {
        final g = lo + (hi - lo) * s / 300;
        final xx = [...x]..[j] = g;
        final p = FullaModel.predict(xx);
        final ok = toBenign ? p < FullaModel.tLow : p > FullaModel.tHigh;
        if (!ok) continue;
        final d = (g - x[j]).abs() / FullaModel.std[j];
        if (d < bestD) {
          bestD = d;
          best = Counterfactual(j, x[j], g);
        }
      }
    }
    return best;
  }

  /// Les k lames du train les plus proches (distance standardisée), avec leur vrai diagnostic.
  static List<Prototype> prototypesM1(List<double> x, {int k = 3}) {
    final tr = _XaiData.m1Train;
    final d = <(int, double)>[];
    for (var i = 0; i < tr.length; i++) {
      var s = 0.0;
      for (var j = 0; j < FullaModel.k; j++) {
        final z = (tr[i][j] - x[j]) / FullaModel.std[j];
        s += z * z;
      }
      d.add((i, math.sqrt(s)));
    }
    d.sort((a, b) => a.$2.compareTo(b.$2));
    return [for (final (i, dist) in d.take(k)) Prototype(i, dist, _XaiData.m1TrainY[i] == 1, tr[i])];
  }

  // ---------------------------------------------------------------- M2 (BCSC)

  /// SHAP exact sur les réponses CONNUES (les « je ne sais pas » restent au fond).
  /// Renvoie variable → contribution (positif = augmente le risque).
  static Map<String, double> shapM2(Map<String, int?> codes) {
    final feats = FullaRiskModel.features;
    final known = [for (var j = 0; j < feats.length; j++) if (codes[feats[j]] != null) j];
    final bg = _XaiData.m2Background;
    double v(int mask) {
      var s = 0.0;
      for (final b in bg) {
        final c = <String, int>{};
        for (var j = 0; j < feats.length; j++) {
          c[feats[j]] = b[j];
        }
        for (var q = 0; q < known.length; q++) {
          if ((mask & (1 << q)) != 0) c[feats[known[q]]] = codes[feats[known[q]]]!;
        }
        s += FullaRiskModel.net(c);
      }
      return s / bg.length;
    }

    final phi = _shapley(known.length, v);
    return {for (var q = 0; q < known.length; q++) feats[known[q]]: phi[q]};
  }
}
