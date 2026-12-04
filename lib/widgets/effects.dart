import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

/// Ondes roses sous l'avatar (« Tu es ici »).
class RipplePainter extends CustomPainter {
  RipplePainter(this.t) : super(repaint: t);
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    for (final shift in [0.0, 0.5]) {
      final q = (t.value + shift) % 1.0;
      final rx = 30 + q * 110;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = NsColors.pink.withOpacity(0.8 * (1 - q));
      canvas.drawOval(Rect.fromCenter(center: c, width: rx * 2, height: rx * 0.9), paint);
    }
    canvas.drawOval(Rect.fromCenter(center: c, width: 120, height: 26), Paint()..color = const Color(0x55782046));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Pétales qui tombent doucement par-dessus la carte.
class PetalsPainter extends CustomPainter {
  PetalsPainter(this.t, {this.opacity = 1}) : super(repaint: t);
  final Animation<double> t;
  final double opacity;
  static final _rnd = Random(7);
  static final _petals = List.generate(32, (_) => [
        _rnd.nextDouble(), _rnd.nextDouble(), 6 + _rnd.nextDouble() * 7,
        _rnd.nextDouble() * 6.28, 0.6 + _rnd.nextDouble() * 0.8, _rnd.nextInt(3).toDouble(),
      ]);
  static const _cols = [Color(0xFFFF96BE), Color(0xFFFFBED7), Color(0xFFF06EA0)];

  @override
  void paint(Canvas canvas, Size size) {
    final time = t.value * 20; // secondes approximatives sur un cycle
    for (final p in _petals) {
      final y = ((p[1] * (size.height + 100) + time * 40 * p[4]) % (size.height + 100)) - 50;
      final x = p[0] * size.width + sin(time * 1.3 + p[3]) * 30;
      final w = p[2] * cos(time * 2 + p[3]).abs() + 2;
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: w * 2, height: p[2] * 1.2),
          Paint()..color = _cols[p[5].toInt()].withOpacity(0.6 * opacity));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Bulle blanche à bord rose.
class PinkBubble extends StatelessWidget {
  const PinkBubble({super.key, required this.title, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: NsColors.pink, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 4))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: NsColors.pink)),
        if (subtitle != null)
          Text(subtitle!, style: const TextStyle(fontSize: 12, color: NsColors.sub, fontFamily: 'monospace')),
      ]),
    );
  }
}
