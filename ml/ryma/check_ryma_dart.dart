// Recomputes the Python check cases with the Dart model and reports the largest differences.
// Run from ml/ryma:  dart run check_ryma_dart.dart
import '../../lib/parts/ryma/ryma_model.dart';

void main() {
  var dp = 0.0, ds = 0.0, zones = 0, cfs = 0, protos = 0, n = 0;
  for (final c in PinkyModel.checkCases) {
    n++;
    final pc = PinkyCase.fromCodes(c.answers);
    final p = PinkyModel.predict(pc);
    final (base, phi) = PinkyModel.shap(pc);
    dp = [dp, (p - c.p).abs()].reduce((a, b) => a > b ? a : b);
    ds = [ds, (base - c.base).abs(), for (var i = 0; i < 3; i++) (phi[i] - c.shap[i]).abs()].reduce((a, b) => a > b ? a : b);
    if (PinkyModel.zone(p, age: pc.age).index == c.zone) zones++;
    final cf = PinkyModel.counterfactuals(pc);
    if (cf.length == c.cf.length &&
        [for (var i = 0; i < cf.length; i++) cf[i].feature == c.cf[i].$1 && cf[i].to == c.cf[i].$2 && cf[i].zone.index == c.cf[i].$3]
            .every((ok) => ok)) cfs++;
    if (PinkyModel.prototypes(pc).map((q) => q.index).join(',') == c.protos.join(',')) protos++;
  }
  print('Dart vs Python on $n cases · max |Δp| = ${dp.toStringAsExponential(1)} · max |ΔSHAP| = ${ds.toStringAsExponential(1)}'
      ' · same zone $zones/$n · same counterfactuals $cfs/$n · same prototypes $protos/$n');
}
