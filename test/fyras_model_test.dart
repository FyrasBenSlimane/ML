import 'package:flutter_test/flutter_test.dart';
import 'package:neuroscan/parts/fyras/fyras_model.dart';

void main() {
  // Références calculées en Python avec les mêmes poids (fyras_model.json).
  test('le réseau Dart donne les mêmes scores que le notebook', () {
    expect(FyrasModel.predict({'BMI': 31.6, 'Glucose': 100, 'Insulin': 9.7, 'Resistin': 29.6}), closeTo(0.817935, 1e-5));
    expect(FyrasModel.predict({'BMI': 24, 'Glucose': 85, 'Insulin': 4, 'Resistin': 8}), closeTo(0.141303, 1e-5));
    expect(FyrasModel.predict({'BMI': 36, 'Glucose': 119, 'Insulin': 11.9, 'Resistin': 5.1}), closeTo(0.583855, 1e-5));
  });

  test('un bilan enregistré se relit à l’identique', () {
    const v = {'BMI': 31.6, 'Glucose': 100.0, 'Insulin': 9.7, 'Resistin': 29.6};
    final b = Bilan(date: '2026-12-06', values: v, score: FyrasModel.predict(v), programme: true);
    final (k, s) = b.toAnswer();
    final back = Bilan.listFrom([('Autre question', 'oui'), (k, s)]).single;
    expect(back.values, v);
    expect(back.programme, isTrue);
  });

  test('objectifs, saisie et évolution', () {
    const v = {'BMI': 31.6, 'Glucose': 100.0, 'Insulin': 9.7, 'Resistin': 29.6};
    for (final e in FyrasModel.objectifs(v).entries) {
      expect(FyrasModel.predict({...v, e.key: e.value}), lessThan(FyrasModel.threshold));
    }
    expect(FyrasModel.invalid({...v, 'Glucose': 1000}), isNotNull);
    expect(FyrasModel.invalid(v), isNull);
    expect(FyrasModel.evolution(0.8, 0.79), Evolution.stable);
    expect(FyrasModel.evolution(0.8, 0.3), Evolution.amelioration);
  });
}
