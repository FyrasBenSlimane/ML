import 'package:flutter/material.dart';

import '../theme.dart';
import 'theme_prefs.dart';

/// Change le mode et s'en souvient (« system » = comme le téléphone).
void setThemeMode(ThemeMode m) {
  FullaTheme.mode.value = m;
  saveThemeMode(m.name);
}

/// Relit le choix gardé (au démarrage).
void loadThemeMode() {
  final saved = readThemeMode();
  FullaTheme.mode.value = ThemeMode.values.firstWhere((m) => m.name == saved, orElse: () => ThemeMode.system);
}

/// Bouton lune / soleil : passe du clair au sombre (l'icône tourne en changeant).
class ThemeToggle extends StatelessWidget {
  const ThemeToggle({super.key, this.color});
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final dark = FullaTheme.dark;
    return IconButton(
      tooltip: dark ? 'Mode clair' : 'Mode sombre',
      onPressed: () => setThemeMode(dark ? ThemeMode.light : ThemeMode.dark),
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        transitionBuilder: (child, a) => RotationTransition(turns: Tween(begin: 0.6, end: 1.0).animate(a), child: FadeTransition(opacity: a, child: child)),
        child: Icon(dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, key: ValueKey(dark), color: color),
      ),
    );
  }
}
