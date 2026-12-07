import 'package:flutter_test/flutter_test.dart';
import 'package:neuroscan/parts/najd/najd_model.dart';

void main() {
  // Références calculées en NumPy avec les mêmes poids (python3 -I ml/najd/gen_najd_dart.py).
  final e = NajdModel.echantillons;

  test('le réseau Dart donne les mêmes probabilités que NumPy', () {
    expect(e[0].id, '865137');
    expect(NajdModel.pMalin(e[0].x), closeTo(0.0002836077, 1e-6));
    expect(NajdModel.pMalin(e[1].x), closeTo(0.9999999738, 1e-6));
    expect(NajdModel.pMalin(e[4].x), closeTo(0.1690774980, 1e-6));
  });

  test('feu tricolore', () {
    expect(NajdModel.feu(e[0].x), Feu.vert);
    expect(NajdModel.feu(e[1].x), Feu.rouge);
    expect(NajdModel.feu(e[4].x), Feu.orange);
    expect(NajdModel.tLow, lessThan(NajdModel.tHigh));
  });

  test('mesures inexploitables', () {
    final x = List<double?>.of(e[0].x);
    expect(NajdModel.invalid(x), isNull);
    for (final bad in [null, double.nan, -1.0, 1e6]) {
      final y = List<double?>.of(x)..[3] = bad;
      expect(NajdModel.invalid(y), contains('Aire (moy.)'));
      expect(NajdModel.feu(y), Feu.inexploitable);
    }
    expect(NajdModel.invalid(x.sublist(1)), isNotNull);
  });

  test('précision sur le jeu test = celle calculée en Python', () {
    expect(e.length, 114);
    final ok = e.where((s) => (NajdModel.pMalin(s.x) >= NajdModel.tHigh) == s.malin).length;
    expect(ok / e.length, closeTo(NajdModel.metriques['acc']!, 1e-12));
    expect(ok, 112);
  });
}
