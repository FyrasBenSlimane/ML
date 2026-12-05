import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'ryma_fx.dart';

/// RYMA'S PART — « Quinze », the Pinky Promise mascot: a small round pink neuron with a bow,
/// blushing cheeks and waving dendrites tipped with glowing synapses. Named after the 15 neurons of the
/// paper we put on trial. She bobs, blinks, and opens her mouth while [talking].
class Quinze extends StatefulWidget {
  const Quinze({super.key, this.size = 120, this.talking = false});
  final double size;
  final bool talking;

  @override
  State<Quinze> createState() => _QuinzeState();
}

class _QuinzeState extends State<Quinze> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(minutes: 10));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _clock.stop();
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      label: 'Quinze',
      image: true,
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(painter: _QuinzePainter(_clock, widget.talking, still ? 1.0 : null)),
      ),
    );
  }
}

class _QuinzePainter extends CustomPainter {
  _QuinzePainter(this.clock, this.talking, this.frozenAt) : super(repaint: clock);
  final Animation<double> clock;
  final bool talking;
  final double? frozenAt;

  static const _plum = Color(0xFF4A2A55);

  @override
  void paint(Canvas canvas, Size size) {
    final t = frozenAt ?? clock.value * 600;
    final r = size.shortestSide * 0.3;
    final bob = math.sin(t * 1.6) * r * 0.08;
    final c = size.center(Offset(0, r * 0.1 + bob));
    final squash = 1 + math.sin(t * 3.2) * 0.015;

    // soft shadow + glow
    canvas.drawOval(Rect.fromCenter(center: size.center(Offset(0, r * 1.35)), width: r * 1.3 * (1 - bob / r), height: r * 0.22),
        Paint()
          ..color = hexColor(0x6A3A84).withValues(alpha: 0.18)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.08));
    canvas.drawCircle(c, r * 1.45,
        Paint()
          ..color = hexColor(0xFFB3D6).withValues(alpha: 0.35)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.4));

    // dendrites (behind the body), tipped with glowing synapses
    const arms = [(205.0, 0.0), (160.0, 1.3), (335.0, 2.1), (20.0, 3.4), (250.0, 4.2)];
    for (final (deg, ph) in arms) {
      final a = deg * math.pi / 180;
      final dir = Offset(math.cos(a), math.sin(a));
      final side = Offset(-dir.dy, dir.dx);
      final wave = math.sin(t * 2.2 + ph) * r * 0.16;
      final start = c + dir * r * 0.85;
      final end = c + dir * r * (deg == 250 ? 1.45 : 1.6) + side * wave * 0.6;
      final ctrl = c + dir * r * 1.25 + side * wave;
      canvas.drawPath(
          Path()
            ..moveTo(start.dx, start.dy)
            ..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = r * 0.14
            ..shader = ui.Gradient.linear(start, end, [hexColor(0xF57FB2), hexColor(0xFFB3D6)]));
      final pulse = 0.6 + 0.4 * math.sin(t * 2.6 + ph * 2);
      final tip = [hexColor(0xFFD1EC), hexColor(0xFFE3A3), hexColor(0xD9C2FF), hexColor(0xBDEFFF), hexColor(0xFFC2DE)][(ph * 1.3).floor() % 5];
      canvas.drawCircle(end, r * 0.2 * pulse,
          Paint()
            ..color = tip.withValues(alpha: 0.7)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.12));
      canvas.drawCircle(end, r * 0.11, Paint()..color = Color.lerp(tip, Colors.white, 0.3)!);
    }

    // body
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(1 / squash, squash);
    canvas.drawCircle(
        Offset.zero,
        r,
        Paint()
          ..shader = ui.Gradient.radial(Offset(-r * 0.35, -r * 0.45), r * 1.6,
              [hexColor(0xFFE8F2), hexColor(0xFFA6CC), hexColor(0xF06AA6)], [0, 0.5, 1]));
    canvas.drawCircle(Offset.zero, r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.04
          ..color = Colors.white.withValues(alpha: 0.5));
    canvas.drawOval(Rect.fromCenter(center: Offset(-r * 0.38, -r * 0.5), width: r * 0.45, height: r * 0.26),
        Paint()..color = Colors.white.withValues(alpha: 0.75));

    // blush
    final blush = Paint()
      ..color = hexColor(0xFF6FA0).withValues(alpha: 0.5)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.06);
    for (final s in [-1.0, 1.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(s * r * 0.55, r * 0.2), width: r * 0.32, height: r * 0.18), blush);
    }

    // eyes (blink every ~4 s)
    final cycle = t % 4.1;
    final open = cycle < 0.14 ? (0.1 + (cycle - 0.07).abs() * 12).clamp(0.1, 1.0) : 1.0;
    for (final s in [-1.0, 1.0]) {
      final e = Offset(s * r * 0.32, -r * 0.04);
      canvas.drawOval(Rect.fromCenter(center: e, width: r * 0.22, height: r * 0.3 * open), Paint()..color = _plum);
      if (open > 0.5) {
        canvas.drawCircle(e + Offset(-r * 0.04, -r * 0.07), r * 0.055, Paint()..color = Colors.white);
        canvas.drawCircle(e + Offset(r * 0.045, r * 0.06), r * 0.025, Paint()..color = Colors.white);
      }
    }

    // mouth: a smile, or a little "o" while talking
    if (talking) {
      final m = 0.4 + 0.6 * math.sin(t * 14).abs();
      canvas.drawOval(Rect.fromCenter(center: Offset(0, r * 0.3), width: r * 0.18, height: r * 0.16 * m), Paint()..color = _plum);
      canvas.drawOval(Rect.fromCenter(center: Offset(0, r * 0.33), width: r * 0.1, height: r * 0.06 * m), Paint()..color = hexColor(0xFF7FA8));
    } else {
      canvas.drawArc(Rect.fromCenter(center: Offset(0, r * 0.2), width: r * 0.22, height: r * 0.16), 0.3, math.pi - 0.6, false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = r * 0.05
            ..color = _plum);
    }
    canvas.restore();

    // the bow
    canvas.save();
    canvas.translate(c.dx + r * 0.42, c.dy - r * 0.86);
    canvas.rotate(0.28 + math.sin(t * 1.6) * 0.05);
    final bowPaint = Paint()..shader = ui.Gradient.linear(Offset(-r * 0.5, -r * 0.3), Offset(r * 0.5, r * 0.3), [hexColor(0xFF8FC2), hexColor(0xE2457F)]);
    for (final s in [-1.0, 1.0]) {
      canvas.drawPath(
          Path()
            ..moveTo(0, 0)
            ..cubicTo(s * r * 0.25, -r * 0.42, s * r * 0.62, -r * 0.3, s * r * 0.5, 0)
            ..cubicTo(s * r * 0.6, r * 0.3, s * r * 0.25, r * 0.36, 0, 0),
          bowPaint);
      canvas.drawPath(
          Path()
            ..moveTo(s * r * 0.06, r * 0.05)
            ..lineTo(s * r * 0.24, r * 0.45)
            ..lineTo(s * r * 0.12, r * 0.4)
            ..lineTo(s * r * 0.02, r * 0.5)
            ..close(),
          Paint()..color = hexColor(0xD9407A));
      canvas.drawOval(Rect.fromCenter(center: Offset(s * r * 0.3, -r * 0.12), width: r * 0.16, height: r * 0.08),
          Paint()..color = Colors.white.withValues(alpha: 0.7));
    }
    canvas.drawCircle(Offset.zero, r * 0.11, Paint()..color = hexColor(0xE2457F));
    canvas.drawCircle(Offset(-r * 0.03, -r * 0.03), r * 0.04, Paint()..color = Colors.white.withValues(alpha: 0.8));
    canvas.restore();

    // a sparkle now and then
    final sp = (t * 0.35) % 1.0;
    if (sp < 0.3) {
      final env = math.sin(sp / 0.3 * math.pi);
      drawStar(canvas, c + Offset(-r * 1.1, -r * 0.9), r * 0.18 * env, Paint()..color = Colors.white, angle: t);
    }
  }

  @override
  bool shouldRepaint(covariant _QuinzePainter old) => old.talking != talking || old.frozenAt != frozenAt;
}
