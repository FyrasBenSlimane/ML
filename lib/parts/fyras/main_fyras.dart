import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:neuroscan/parts/fyras/equilibre_panel.dart';
import 'package:neuroscan/parts/fyras/equilibre_screen.dart';
import 'package:neuroscan/parts/fyras/fyras_model.dart';
import 'package:neuroscan/screens/home_screen.dart';
import 'package:neuroscan/store.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/flat.dart';

/// PARTIE FYRAS — bac à sable (comme main_ryma.dart) : ouvre Fulla Équilibre sans Mapbox ni connexion.
/// Une patiente de démonstration, sans bilan au départ. Boutons : Recommencer (efface ses bilans), +3 mois (recule les bilans
/// pour saisir le contrôle), toutes les planètes, médecin ↔ patiente.
///   flutter run -d chrome -t lib/parts/fyras/main_fyras.dart
void main() {
  FullaStore.instance.loginPatient('20000000', firstName: 'Amel', village: 'Village du Lac'); // on part de zéro : aucun bilan
  runApp(MaterialApp(
    title: 'Fulla Équilibre',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, colorSchemeSeed: NsColors.pink, fontFamily: GoogleFonts.nunito().fontFamily), // même thème que main.dart
    home: const _Sandbox(),
  ));
}

class _Sandbox extends StatefulWidget {
  const _Sandbox();

  @override
  State<_Sandbox> createState() => _SandboxState();
}

class _SandboxState extends State<_Sandbox> {
  bool _doctor = true;
  int _run = 0; // change → le panneau repart de zéro

  FullaStore get _st => FullaStore.instance;
  List<(String, String)> get _answers => _st.current?.answers ?? const [];

  /// Efface les bilans de la patiente (et seulement eux) : tout le parcours recommence.
  void _restart() {
    _st.saveAnswers(_st.currentUid!, [for (final a in _answers) if (!a.$1.startsWith(Bilan.prefix)) a]);
    setState(() {
      _doctor = true;
      _run++;
    });
  }

  /// Recule les bilans de 3 mois : on peut saisir aujourd'hui le bilan de contrôle et voir le suivi.
  void _plus3Months() {
    String back(String d) => DateTime.parse(d).subtract(const Duration(days: 91)).toIso8601String().substring(0, 10);
    _st.saveAnswers(_st.currentUid!, [
      for (final a in _answers) if (!a.$1.startsWith(Bilan.prefix)) a,
      for (final b in Bilan.listFrom(_answers)) Bilan(date: back(b.date), values: b.values, score: b.score, programme: b.programme).toAnswer(),
    ]);
    setState(() {
      _doctor = true;
      _run++;
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget btn(String label, Color c, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(left: 8),
          child: TextButton(
            style: TextButton.styleFrom(backgroundColor: c, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 14)),
            onPressed: onTap,
            child: Text(label),
          ),
        );
    return Scaffold(
      backgroundColor: kPage,
      body: Column(children: [
        // barre du bac à sable (hors de l'app : ne gêne pas les cartes de la console)
        Container(
          color: kPrune,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(children: [
            const Text('Bac à sable Fyras', style: TextStyle(color: Color(0xFFFFB3D4), fontWeight: FontWeight.w900)),
            const Spacer(),
            btn('Recommencer', NsColors.ink, _restart),
            btn('+3 mois', NsColors.violet, _plus3Months),
            btn('Toutes les planètes', NsColors.pink, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HomeScreen()))),
            btn(_doctor ? 'Voir côté patiente' : 'Voir côté médecin', NsColors.ok, () => setState(() => _doctor = !_doctor)),
          ]),
        ),
        Expanded(
          child: _doctor ? LayoutBuilder(builder: (_, box) => EquilibrePanel(key: ValueKey(_run), wide: box.maxWidth > 1000, live: true)) : const EquilibreScreen(),
        ),
      ]),
    );
  }
}
