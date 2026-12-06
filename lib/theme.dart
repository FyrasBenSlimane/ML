import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palette unique de Fulla : toujours passer par ces jetons, jamais de code hex en dur.
class NsColors {
  // marque
  static const pink = Color(0xFFE2457F);
  static const pinkSoft = Color(0xFFFFC4DC);
  static const violet = Color(0xFF8A5BC9);
  // texte
  static const ink = Color(0xFF34203F);
  static const sub = Color(0xFF78648A);
  // états (même sens partout : patiente et médecin)
  static const ok = Color(0xFF2F8F6B);     // bénin, envoyé, validé
  static const doubt = Color(0xFFDE8028);  // doute, à lire, en attente
  static const alert = Color(0xFFD9407A);  // prioritaire, prélèvement
  // fonds clairs
  static const blush = Color(0xFFFFE4EF);
  static const paper = Color(0xFFFFF6FA);
  static const line = Color(0xFFF3D2E3);
  static const space = Color(0xFF0E0618);
}

/// Titres « marque » : même écriture que le logo (Pacifico).
TextStyle brandTitle({double size = 30, Color color = NsColors.pink, List<Shadow>? shadows}) =>
    GoogleFonts.pacifico(fontSize: size, color: color, height: 1.25, shadows: shadows);

/// Position utilisée si le GPS est refusé ou indisponible (ex. émulateur).
const double kFallbackLat = 36.806; // Tunis
const double kFallbackLon = 10.181;

/// Mode clair / sombre : suit le téléphone par défaut ; ThemeToggle (lune / soleil) le force et s'en souvient.
/// Il habille l'écran de connexion et la partie Pinky Promise (FullaDarkScope) ; les autres parties gardent
/// leurs couleurs claires, exactement comme avant.
abstract final class FullaTheme {
  static final mode = ValueNotifier<ThemeMode>(ThemeMode.system);

  static bool get dark => switch (mode.value) {
        ThemeMode.dark => true,
        ThemeMode.light => false,
        ThemeMode.system => ui.PlatformDispatcher.instance.platformBrightness == Brightness.dark,
      };

  static ThemeData material({required bool dark}) => ThemeData(
        useMaterial3: true,
        brightness: dark ? Brightness.dark : Brightness.light,
        colorSchemeSeed: NsColors.pink,
        fontFamily: GoogleFonts.nunito().fontFamily,
      );
}

/// Donne le thème Material sombre (boîtes de dialogue, interrupteurs, champs…) aux écrans prêts pour le mode sombre.
class FullaDarkScope extends StatelessWidget {
  const FullaDarkScope({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => FullaTheme.dark ? Theme(data: FullaTheme.material(dark: true), child: child) : child;
}
