import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neuroscan/parts/fyras/equilibre_screen.dart';
import 'package:neuroscan/parts/fyras/fyras_model.dart';
import 'package:neuroscan/store.dart';

void main() {
  testWidgets('Planète Menthe : jardin, chemin, feuille touchée, jamais de score', (t) async {
    t.view.physicalSize = const Size(900, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final st = FullaStore.instance;
    final uid = st.loginPatient('28888888').uid;
    var list = const <(String, String)>[];
    for (final (d, g) in [('2026-06-08', 100.0), ('2026-09-07', 96.0), ('2026-12-07', 92.0)]) {
      final v = {'BMI': 31.0, 'Glucose': g, 'Insulin': 9.0, 'Resistin': 28.0};
      list = Bilan(date: d, values: v, score: FyrasModel.predict(v), programme: true).addTo(list);
    }
    st.saveBilans(uid, list);
    await t.pumpWidget(const MaterialApp(home: EquilibreScreen()));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('Mon chemin'), findsOneWidget);
    expect(find.text('Bilan du 7 décembre 2026'), findsOneWidget); // le dernier par défaut
    expect(find.textContaining('score'), findsNothing);
    expect(find.textContaining('risque'), findsNothing);
    // la feuille du bas = le premier bilan
    final garden = find.descendant(of: find.byType(GestureDetector), matching: find.byType(CustomPaint)).first;
    final r = t.getRect(garden);
    await t.tapAt(r.topLeft + Offset(r.width / 2 - 36, 340 - 46 - (100 + 30 * 3) / 4 - 8));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Bilan du 8 juin 2026'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
