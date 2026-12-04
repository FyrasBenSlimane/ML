import 'package:flutter/material.dart';

import 'screens/doctor_screen.dart';
import 'screens/home_screen.dart';
import 'package:neuroscan/parts/emna/lab_screen.dart';
import 'screens/login_screen.dart';
import 'store.dart';

/// Les 3 rôles de Fulla.
enum Role { patiente, agente, medecin }

/// Ouvre l'espace du rôle choisi (remplace tout l'historique).
void openSession(BuildContext context, Role role) {
  final Widget page = switch (role) {
    Role.patiente => const HomeScreen(),
    Role.agente => const LabScreen(agentSession: true),
    Role.medecin => const DoctorScreen(),
  };
  Navigator.of(context).pushAndRemoveUntil(_fade(page), (_) => false);
}

/// Revient à l'écran de connexion (changer de session).
void switchSession(BuildContext context) {
  FullaStore.instance.logout();
  Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(_fade(const LoginScreen()), (_) => false);
}

PageRouteBuilder<void> _fade(Widget page) => PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 600),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    );
