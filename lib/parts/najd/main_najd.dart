import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:neuroscan/parts/najd/tri_panel.dart';
import 'package:neuroscan/screens/home_screen.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/flat.dart';

/// PARTIE NAJD — bac à sable : ouvre « Tri cytologie » sans Mapbox ni connexion.
/// Bouton « Toutes les planètes » : l'espace patiente (comme main_fyras.dart).
///   flutter run -d chrome -t lib/parts/najd/main_najd.dart
void main() => runApp(MaterialApp(
      title: 'Fulla · Tri cytologie',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: NsColors.pink, fontFamily: GoogleFonts.nunito().fontFamily), // même thème que main.dart
      home: Builder(
        builder: (context) => Scaffold(
          backgroundColor: kPage,
          body: SafeArea(
            child: Column(children: [
              Container(
                color: kPrune,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(children: [
                  const Text('Bac à sable Najd', style: TextStyle(color: Color(0xFFB3C8FF), fontWeight: FontWeight.w900)),
                  const Spacer(),
                  TextButton(
                    style: TextButton.styleFrom(backgroundColor: NsColors.pink, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 14)),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HomeScreen())),
                    child: const Text('Toutes les planètes'),
                  ),
                ]),
              ),
              Expanded(child: LayoutBuilder(builder: (_, box) => TriPanel(wide: box.maxWidth > 1000))),
            ]),
          ),
        ),
      ),
    ));
