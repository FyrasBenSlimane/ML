import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

/// Planète de fleurs qui tourne dans l'espace, avec étincelles.
/// [spin] tourne en boucle ; [twinkle] fait scintiller les étoiles.
class FlowerPlanet extends StatelessWidget {
  const FlowerPlanet({super.key, required this.spin, required this.twinkle, this.size = 300});

  final Animation<double> spin;
  final Animation<double> twinkle;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: NsColors.space,
      width: double.infinity,
      height: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(child: CustomPaint(painter: _StarsPainter(twinkle))),
          Container(
            width: size * 1.08,
            height: size * 1.08,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: NsColors.pink.withOpacity(0.55), blurRadius: 60, spreadRadius: 12)],
            ),
          ),
          RotationTransition(
            turns: spin,
            child: Image.asset('assets/images/planet.png', width: size, height: size, fit: BoxFit.contain),
          ),
          SizedBox(
            width: size * 1.7,
            height: size * 1.7,
            child: CustomPaint(painter: _SparklePainter(twinkle)),
          ),
        ],
      ),
    );
  }
}

class _StarsPainter extends CustomPainter {
  _StarsPainter(this.t) : super(repaint: t);
  final Animation<double> t;
  static final _rnd = Random(3);
  static final _stars = List.generate(160, (_) => [_rnd.nextDouble(), _rnd.nextDouble(), _rnd.nextDouble() * 1.6 + 0.4, _rnd.nextDouble() * 6.28]);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    for (final s in _stars) {
      final a = 0.4 + 0.6 * (0.5 + 0.5 * sin(t.value * 2 * pi * 2 + s[3]));
      p.color = Colors.white.withOpacity(a);
      canvas.drawCircle(Offset(s[0] * size.width, s[1] * size.height), s[2], p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SparklePainter extends CustomPainter {
  _SparklePainter(this.t) : super(repaint: t);
  final Animation<double> t;
  static final _rnd = Random(21);
  static final _sp = List.generate(22, (_) => [_rnd.nextDouble() * 6.28, 0.36 + _rnd.nextDouble() * 0.13, _rnd.nextDouble() * 6.28, 4 + _rnd.nextDouble() * 6]);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final p = Paint();
    for (final s in _sp) {
      final ang = s[0] + t.value * 2 * pi * 0.25;
      final tw = 0.5 + 0.5 * sin(t.value * 2 * pi * 3 + s[2]);
      final pos = c + Offset(cos(ang), sin(ang)) * (size.width * s[1]);
      p.color = const Color(0xFFFFC8E6).withOpacity(0.9 * tw);
      final r = s[3] * (0.5 + tw);
      final path = Path()
        ..moveTo(pos.dx, pos.dy - r)
        ..lineTo(pos.dx + r * .25, pos.dy - r * .25)
        ..lineTo(pos.dx + r, pos.dy)
        ..lineTo(pos.dx + r * .25, pos.dy + r * .25)
        ..lineTo(pos.dx, pos.dy + r)
        ..lineTo(pos.dx - r * .25, pos.dy + r * .25)
        ..lineTo(pos.dx - r, pos.dy)
        ..lineTo(pos.dx - r * .25, pos.dy - r * .25)
        ..close();
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
