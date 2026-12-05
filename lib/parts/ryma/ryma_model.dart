// RYMA'S PART — the Pinky Promise model, in pure Dart (no Flutter import, so it also runs with `dart run`).
// The NumPy network trained in ml/ryma/Fulla_ryma_pinky_promise.ipynb, re-implemented case by case
// (mirror of ml/ryma/pinky_infer.py), with its weights in ryma_weights.dart (generated, do not edit).
// + exact SHAP (3 inputs → 8 coalitions, 100 training masses as background), counterfactual and prototypes.
import 'dart:math' as math;

part 'ryma_weights.dart';

/// One Python reference result: answers (-1 = unknown), probability, zone, SHAP, counterfactuals, prototypes.
typedef PinkyCheck = ({
  List<int> answers,
  double p,
  int zone,
  double base,
  List<double> shap,
  List<(int, double, int)> cf,
  List<int> protos,
});

/// The traffic light: green = clearly benign (follow-up) · orange = the doctor decides · red = biopsy recommended.
enum PinkyZone { green, orange, red }

/// The doctor's 3 answers; null = "I don't know".
class PinkyCase {
  const PinkyCase({this.age, this.shape, this.margin});

  final int? age;

  /// 1 round · 2 oval · 3 lobular · 4 irregular
  final int? shape;

  /// 1 circumscribed · 2 microlobulated · 3 obscured · 4 ill-defined · 5 spiculated
  final int? margin;

  PinkyCase copyWith({int? age, int? shape, int? margin}) =>
      PinkyCase(age: age ?? this.age, shape: shape ?? this.shape, margin: margin ?? this.margin);

  /// Builds a case from a stored row where -1 means unknown.
  factory PinkyCase.fromCodes(List<int> c) =>
      PinkyCase(age: c[0] < 0 ? null : c[0], shape: c[1] < 0 ? null : c[1], margin: c[2] < 0 ? null : c[2]);
}

/// "What would change the colour?" — one single change and the colour it would give.
class PinkyChange {
  const PinkyChange(this.feature, this.from, this.to, this.p, this.zone);

  /// 0 age · 1 shape · 2 margin
  final int feature;
  final int? from;
  final int to;
  final double p;
  final PinkyZone zone;
}

/// A similar real mass from the training set, with its true outcome.
class PinkyPrototype {
  const PinkyPrototype(this.index, this.age, this.shape, this.margin, this.malignant, this.distance);
  final int index, age, shape, margin;
  final bool malignant;
  final double distance;
}

class PinkyModel {
  PinkyModel._();

  static const shapes = [1, 2, 3, 4];
  static const margins = [1, 2, 3, 4, 5];
  static const shapeNames = {1: 'round', 2: 'oval', 3: 'lobular', 4: 'irregular'};
  static const marginNames = {1: 'circumscribed', 2: 'microlobulated', 3: 'obscured', 4: 'ill-defined', 5: 'spiculated'};

  static bool get trained => _RW.trained;
  /// green thresholds (under 50, 50 and over) and the red threshold
  static List<double> get tLowAge => _RW.tLowAge;
  static double get tHigh => _RW.tHigh;
  static Map<String, double> get metrics => _RW.metrics;
  /// (accepted share of cancers in green, green threshold under 50, green threshold 50+)
  static List<(double, double, double)> get dial => _RW.dial;
  static List<PinkyCase> get demoCases => [for (final d in _RW.demo) PinkyCase.fromCodes(d)];

  /// Demo case extras: (BI-RADS or null, truly malignant).
  static List<(int?, bool)> get demoTruth => [for (final d in _RW.demo) (d[3] < 0 ? null : d[3], d[4] == 1)];

  static double _sigmoid(double z) => 1 / (1 + math.exp(-z.clamp(-40.0, 40.0)));

  static List<double> _inputs(int? age, int? shape, int? margin) {
    final a = age == null ? _RW.ageMedian : age.toDouble();
    return [
      (a - _RW.ageMean) / _RW.ageStd,
      for (final s in shapes) shape == s ? 1.0 : 0.0,
      for (final m in margins) margin == m ? 1.0 : 0.0,
    ];
  }

  static double _net(List<double> x) {
    var out = _RW.b2;
    for (var j = 0; j < _RW.b1.length; j++) {
      var z = _RW.b1[j];
      for (var i = 0; i < x.length; i++) {
        z += x[i] * _RW.w1[i][j];
      }
      out += _sigmoid(z) * _RW.w2[j];
    }
    return _sigmoid(out);
  }

  /// Probability that the mass is malignant. Unknown shape / margin = average over its categories,
  /// weighted by their frequency in the training set; unknown age = training median.
  static double predict(PinkyCase c) {
    final sh = c.shape != null ? [(c.shape, 1.0)] : [for (var i = 0; i < 4; i++) (shapes[i], _RW.shapeFreq[i])];
    final mg = c.margin != null ? [(c.margin, 1.0)] : [for (var i = 0; i < 5; i++) (margins[i], _RW.marginFreq[i])];
    var p = 0.0;
    for (final (s, ws) in sh) {
      for (final (m, wm) in mg) {
        p += ws * wm * _net(_inputs(c.age, s, m));
      }
    }
    return p;
  }

  /// Fair traffic light: one green threshold per age group (under 50 / 50 and over).
  /// Unknown age → the strictest of the two (when we know less, we promise more carefully).
  static double greenThreshold(int? age) =>
      age == null ? math.min(_RW.tLowAge[0], _RW.tLowAge[1]) : _RW.tLowAge[age < 50 ? 0 : 1];

  static PinkyZone zone(double p, {int? age, double? greenBelow, double? redAbove}) {
    if (p < (greenBelow ?? greenThreshold(age))) return PinkyZone.green;
    if (p > (redAbove ?? _RW.tHigh)) return PinkyZone.red;
    return PinkyZone.orange;
  }

  /// Exact SHAP: (base value, [age, shape, margin]); base + sum = predict(c).
  static (double, List<double>) shap(PinkyCase c) {
    final x = [c.age, c.shape, c.margin];
    final v = <int, double>{};
    for (var mask = 0; mask < 8; mask++) {
      var sum = 0.0;
      for (final b in _RW.background) {
        int? pick(int i) => (mask >> (2 - i)) & 1 == 1 ? x[i] : b[i];
        sum += predict(PinkyCase(age: pick(0), shape: pick(1), margin: pick(2)));
      }
      v[mask] = sum / _RW.background.length;
    }
    const fact = [1, 1, 2, 6];
    final phi = <double>[];
    for (var i = 0; i < 3; i++) {
      final bit = 1 << (2 - i);
      var total = 0.0;
      for (var mask = 0; mask < 8; mask++) {
        if (mask & bit != 0) continue;
        final k = [for (var j = 0; j < 3; j++) (mask >> (2 - j)) & 1].reduce((a, b) => a + b);
        total += fact[k] * fact[3 - k - 1] / fact[3] * (v[mask | bit]! - v[mask]!);
      }
      phi.add(total);
    }
    return (v[0]!, phi);
  }

  /// For every other colour: the cheapest single change that reaches it (category change = 1, age = years / 10).
  static List<PinkyChange> counterfactuals(PinkyCase c) {
    final z0 = zone(predict(c), age: c.age);
    final cands = <(int, int?, int, double, PinkyCase)>[
      for (final s in shapes)
        if (s != c.shape) (1, c.shape, s, 1.0, PinkyCase(age: c.age, shape: s, margin: c.margin)),
      for (final m in margins)
        if (m != c.margin) (2, c.margin, m, 1.0, PinkyCase(age: c.age, shape: c.shape, margin: m)),
      if (c.age != null)
        for (var d = 1; d <= 40; d++)
          for (final a in [c.age! - d, c.age! + d])
            if (a >= 18 && a <= 96) (0, c.age, a, d / 10, PinkyCase(age: a, shape: c.shape, margin: c.margin)),
    ];
    final best = <PinkyZone, (double, PinkyChange)>{};
    for (final (f, from, to, cost, cc) in cands) {
      final p = predict(cc);
      final z = zone(p, age: cc.age);
      if (z != z0 && (!best.containsKey(z) || cost < best[z]!.$1)) best[z] = (cost, PinkyChange(f, from, to, p, z));
    }
    return [for (final z in PinkyZone.values) if (best.containsKey(z)) best[z]!.$2];
  }

  /// The k most similar complete training masses, with their true outcome.
  static List<PinkyPrototype> prototypes(PinkyCase c, {int k = 3}) {
    final a = c.age?.toDouble() ?? _RW.ageMedian;
    final scored = <(double, int)>[];
    for (var i = 0; i < _RW.train.length; i++) {
      final t = _RW.train[i];
      var d = math.pow((t[0] - a) / _RW.ageStd, 2).toDouble();
      if (c.shape != null && t[1] != c.shape) d += 2.0;
      if (c.margin != null && t[2] != c.margin) d += 2.0;
      scored.add((d, i));
    }
    scored.sort((x, y) => x.$1 != y.$1 ? x.$1.compareTo(y.$1) : x.$2.compareTo(y.$2));
    return [
      for (final (d, i) in scored.take(k))
        PinkyPrototype(i, _RW.train[i][0], _RW.train[i][1], _RW.train[i][2], _RW.train[i][3] == 1, d),
    ];
  }

  /// The doctor's safety dial: green threshold for an accepted share of cancers in green, in this woman's age group.
  static double dialThreshold(double alpha, int? age) {
    final d = _RW.dial.firstWhere((d) => d.$1 >= alpha - 1e-9, orElse: () => _RW.dial.last);
    return age == null ? math.min(d.$2, d.$3) : (age < 50 ? d.$2 : d.$3);
  }

  /// Python reference results (used by ml/ryma/check_ryma_dart.dart).
  static List<PinkyCheck> get checkCases => _RW.check;
}
