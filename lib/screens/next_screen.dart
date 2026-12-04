import 'package:flutter/material.dart';

import '../widgets/space.dart';

/// Emplacement d'une planète pas encore codée.
class NextScreen extends StatelessWidget {
  const NextScreen({super.key, this.title = 'Bientôt'});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SpaceBackground(
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(title, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Color(0xFFFFB3D4))),
            const SizedBox(height: 10),
            const Text('Cette planète arrive bientôt…', style: TextStyle(fontSize: 16, color: Color(0xFFF3DCEB))),
            const SizedBox(height: 30),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE2457F)),
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Retour aux planètes'),
            ),
          ]),
        ),
      ),
    );
  }
}
