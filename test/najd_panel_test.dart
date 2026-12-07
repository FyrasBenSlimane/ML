import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neuroscan/parts/najd/tri_panel.dart';

void main() {
  testWidgets('banc de tri : rendu à 1260x850, auto-tri, sans exception', (tester) async {
    tester.view.physicalSize = const Size(1260, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: TriPanel())));
    // le pouls de la colonne rouge se répète : pas de pumpAndSettle
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(find.text('Urgent spécialiste'), findsOneWidget);
    expect(find.textContaining('pas un dispositif médical certifié'), findsOneWidget);

    // mode auto : quelques lames balayées puis rangées (vol vers les colonnes)
    await tester.ensureVisible(find.text('Lancer le tri'));
    await tester.tap(find.text('Lancer le tri'));
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Non transmis : cliquez pour revoir la lame'), findsWidgets); // lames rangées, non transmises
    await tester.ensureVisible(find.text('Pause'));
    await tester.tap(find.text('Pause'));
    await tester.pump(const Duration(seconds: 2));

    // panneau étroit
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox(width: 420, child: TriPanel(wide: false)))));
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });
}
