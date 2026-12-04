import 'package:flutter/material.dart';

import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/fx3d.dart';

/// Planète d'un membre du groupe dont la partie n'est pas encore prête.
class BientotScreen extends StatelessWidget {
  const BientotScreen({super.key, required this.planet, required this.image, required this.member, required this.color});
  final String planet, image, member;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Aurora(
        child: SafeArea(
          child: Stack(children: [
            Positioned(
              left: 8,
              top: 8,
              child: IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded, color: NsColors.ink)),
            ),
            Center(
              child: ClayCard(
                radius: 32,
                padding: const EdgeInsets.all(28),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(seconds: 2),
                    builder: (context, v, child) => Transform.rotate(angle: v * 0.6, child: child),
                    child: Image.asset(image, width: 170),
                  ),
                  const SizedBox(height: 14),
                  Text(planet, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: NsColors.ink)),
                  const SizedBox(height: 4),
                  Text('la planète de $member', style: TextStyle(fontWeight: FontWeight.w700, color: color)),
                  const SizedBox(height: 14),
                  const Text('Cette planète est en construction 🛠️\nElle arrive bientôt dans Fulla.',
                      textAlign: TextAlign.center, style: TextStyle(color: NsColors.sub, height: 1.4)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
