import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'ryma_fx.dart';

/// RYMA'S PART — « Richa », the Pinky Promise fairy and the patient's guide everywhere in the garden.
/// Drawn in code so every part can move: iridescent wings that flutter, a wand whose star leaves a glitter
/// trail, swinging legs, falling fairy dust, blinking eyes and a mouth that moves while she [talking].
/// Respects "reduce motion": she then stays still, wings open.
class Richa extends StatefulWidget {
  const Richa({super.key, this.size = 120, this.talking = false});
  final double size;
  final bool talking;

  @override
  State<Richa> createState() => _RichaState();
}

class _RichaState extends State<Richa> with SingleTickerProviderStateMixin {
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
      label: 'Richa',
      image: true,
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(painter: RichaPainter(_clock, talking: widget.talking, frozenAt: still ? 1.0 : null)),
      ),
    );
  }
}

class RichaPainter extends CustomPainter {
  RichaPainter(this.clock, {this.talking = false, this.frozenAt}) : super(repaint: clock);
  final Animation<double> clock;
  final bool talking;
  final double? frozenAt;

  static const _plum = Color(0xFF4A2A55);

  /// Where the tip of the wand is at time [t] (the glitter trail replays the past).
  static Offset _wandTip(Offset c, double r, double t) {
    final bob = math.sin(t * 1.8) * r * 0.15;
    final hand = c + Offset(r * 1.15, -r * 0.05 + bob);
    final a = -1.05 + 0.38 * math.sin(t * 2.4);
    return hand + Offset(math.cos(a), math.sin(a)) * r * 1.55;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = frozenAt ?? clock.value * 600;
    final moving = frozenAt == null;
    final r = size.shortestSide / 6; // head radius = the unit of the whole drawing
    final c0 = size.center(Offset(-r * 0.15, r * 0.15));
    final bob = math.sin(t * 1.8) * r * 0.15;
    final c = c0 + Offset(0, bob);

    // aura
    canvas.drawCircle(c + Offset(0, -r * 0.4), r * 2.6,
        Paint()
          ..color = hexColor(0xFFC4E1).withValues(alpha: 0.35)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.9));

    // fairy dust falling from her skirt
    const dust = [0xFFE3A3, 0xFFFFFF, 0xD9C2FF, 0xBDEFFF, 0xFFB3D6, 0xFFFFFF, 0xC8F5DF, 0xFFD1EC];
    for (var k = 0; k < dust.length; k++) {
      final ph = moving ? (t * 0.45 + k / dust.length) % 1.0 : k / dust.length;
      final p = c0 + Offset(math.sin(k * 2.3 + t * 0.8) * r * 0.9, r * 1.2 + ph * r * 1.5);
      drawStar(canvas, p, r * 0.11 * (1 - ph), Paint()..color = hexColor(dust[k]).withValues(alpha: 1 - ph), angle: t + k);
    }

    // glitter trail behind the wand's star
    if (moving) {
      for (var k = 10; k >= 1; k--) {
        final p = _wandTip(c0, r, t - k * 0.045);
        final f = 1 - k / 11;
        final col = [0xFFE3A3, 0xFFB3D6, 0xD9C2FF, 0xBDEFFF][k % 4];
        drawStar(canvas, p, r * 0.16 * f, Paint()..color = hexColor(col).withValues(alpha: 0.85 * f), angle: t * 3 + k);
      }
    }

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(math.sin(t * 0.9) * 0.06);
    canvas.translate(-c.dx, -c.dy);

    _wings(canvas, c, r, t, moving);
    _legs(canvas, c, r, t);
    _dress(canvas, c, r, t);
    _restingArm(canvas, c, r);
    _head(canvas, c, r, t);
    _wand(canvas, c0, r, t);

    canvas.restore();
  }

  // ---------------------------------------------------------------- wings
  void _wings(Canvas canvas, Offset c, double r, double t, bool moving) {
    final root = c + Offset(0, -r * 0.25);
    final flap = moving ? 0.4 + 0.6 * (0.5 + 0.5 * math.sin(t * 13)) : 1.0;
    final shimmer = 0.5 + 0.5 * math.sin(t * 2);
    final upper = Path()
      ..moveTo(0, 0)
      ..cubicTo(r * 0.3, -r * 1.7, r * 2.4, -r * 2.7, r * 2.75, -r * 1.7)
      ..cubicTo(r * 3.0, -r * 0.8, r * 1.4, -r * 0.1, 0, 0);
    final lower = Path()
      ..moveTo(0, 0)
      ..cubicTo(r * 1.2, r * 0.05, r * 2.3, r * 0.6, r * 1.9, r * 1.25)
      ..cubicTo(r * 1.35, r * 1.7, r * 0.4, r * 0.95, 0, 0);
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(root.dx, root.dy);
      canvas.scale(side * flap, 1);
      for (final (wing, tip) in [(lower, Offset(r * 1.9, r * 1.2)), (upper, Offset(r * 2.7, -r * 1.8))]) {
        canvas.drawPath(
            wing,
            Paint()
              ..shader = ui.Gradient.linear(Offset.zero, tip, [
                Colors.white.withValues(alpha: 0.9),
                hexColor(0xFFB3D6).withValues(alpha: 0.65),
                Color.lerp(hexColor(0xC9B8FF), hexColor(0xBDEFFF), shimmer)!.withValues(alpha: 0.6),
                hexColor(0xC8F5DF).withValues(alpha: 0.55),
              ], const [0, 0.35, 0.7, 1]));
        canvas.drawPath(
            wing,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = r * 0.05
              ..color = Colors.white.withValues(alpha: 0.95));
      }
      // veins + little glints
      final vein = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.025
        ..color = Colors.white.withValues(alpha: 0.7);
      canvas.drawPath(Path()..moveTo(r * 0.2, -r * 0.2)..quadraticBezierTo(r * 1.4, -r * 1.2, r * 2.4, -r * 1.65), vein);
      canvas.drawPath(Path()..moveTo(r * 0.2, r * 0.1)..quadraticBezierTo(r * 1.1, r * 0.5, r * 1.6, r * 1.05), vein);
      drawStar(canvas, Offset(r * 1.9, -r * 1.55), r * 0.13 * (0.5 + shimmer), Paint()..color = Colors.white);
      canvas.restore();
    }
  }

  // ---------------------------------------------------------------- legs, dress, arms
  void _legs(Canvas canvas, Offset c, double r, double t) {
    for (final side in [-1.0, 1.0]) {
      final swing = math.sin(t * 2.2 + (side > 0 ? 0 : 1.6)) * r * 0.18;
      final hip = c + Offset(side * r * 0.28, r * 1.2);
      final foot = c + Offset(side * r * 0.36 + swing, r * 2.15);
      canvas.drawLine(hip, foot,
          Paint()
            ..strokeWidth = r * 0.17
            ..strokeCap = StrokeCap.round
            ..color = hexColor(0xF7D3BF));
      canvas.drawOval(Rect.fromCenter(center: foot + Offset(side * r * 0.05, r * 0.05), width: r * 0.36, height: r * 0.22),
          Paint()..color = hexColor(0xE2457F));
      canvas.drawCircle(foot + Offset(side * r * 0.12, -r * 0.02), r * 0.05, Paint()..color = Colors.white.withValues(alpha: 0.8));
    }
  }

  void _dress(Canvas canvas, Offset c, double r, double t) {
    // bodice
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: c + Offset(0, -r * 0.05), width: r * 0.8, height: r * 0.85), Radius.circular(r * 0.3)),
        Paint()..shader = ui.Gradient.linear(c - Offset(0, r * 0.5), c + Offset(0, r * 0.4), [hexColor(0xFFC4DC), hexColor(0xFF8FC2)]));
    // petal skirt: three tulip petals that sway a little
    final sway = math.sin(t * 2.2) * r * 0.06;
    final waist = c + Offset(0, r * 0.3);
    for (final (dx, col) in [(-0.62, 0xD9C2FF), (0.62, 0xC9B8FF), (0.0, 0xFFA6CC)]) {
      final tip = waist + Offset(dx * r * 1.05 + sway, r * 1.2);
      canvas.drawPath(
          Path()
            ..moveTo(waist.dx - r * 0.35, waist.dy)
            ..quadraticBezierTo(tip.dx - r * 0.75, tip.dy - r * 0.35, tip.dx, tip.dy)
            ..quadraticBezierTo(tip.dx + r * 0.75, tip.dy - r * 0.35, waist.dx + r * 0.35, waist.dy)
            ..close(),
          Paint()..shader = ui.Gradient.linear(waist, tip, [Color.lerp(hexColor(col), Colors.white, 0.35)!, hexColor(col)]));
    }
    // sparkles on the skirt + a belt flower
    for (var k = 0; k < 4; k++) {
      final tw = 0.5 + 0.5 * math.sin(t * 3 + k * 1.7);
      drawStar(canvas, waist + Offset((k - 1.5) * r * 0.42, r * (0.55 + 0.25 * (k % 2))), r * 0.07 * tw, Paint()..color = Colors.white);
    }
    drawFlower(canvas, waist + Offset(r * 0.18, -r * 0.04), r * 0.17, hexColor(0xFFE3EF), spin: t * 0.3);
  }

  void _restingArm(Canvas canvas, Offset c, double r) {
    final shoulder = c + Offset(-r * 0.36, -r * 0.3);
    final hand = c + Offset(-r * 0.75, r * 0.45);
    canvas.drawPath(
        Path()
          ..moveTo(shoulder.dx, shoulder.dy)
          ..quadraticBezierTo(shoulder.dx - r * 0.45, shoulder.dy + r * 0.3, hand.dx, hand.dy),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = r * 0.16
          ..color = hexColor(0xF7D3BF));
  }

  void _wand(Canvas canvas, Offset c0, double r, double t) {
    final bob = math.sin(t * 1.8) * r * 0.15;
    final c = c0 + Offset(0, bob);
    final shoulder = c + Offset(r * 0.36, -r * 0.3);
    final hand = c + Offset(r * 1.15, -r * 0.05);
    final tip = _wandTip(c0, r, t);
    canvas.drawPath(
        Path()
          ..moveTo(shoulder.dx, shoulder.dy)
          ..quadraticBezierTo(shoulder.dx + r * 0.4, shoulder.dy + r * 0.35, hand.dx, hand.dy),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = r * 0.16
          ..color = hexColor(0xF7D3BF));
    canvas.drawLine(hand, tip,
        Paint()
          ..strokeWidth = r * 0.09
          ..strokeCap = StrokeCap.round
          ..shader = ui.Gradient.linear(hand, tip, [hexColor(0xE8B04A), hexColor(0xFFF0B8)]));
    canvas.drawCircle(hand, r * 0.11, Paint()..color = hexColor(0xF7D3BF));
    // the star: glowing, turning, with tiny twinkles around it
    final pulse = 0.85 + 0.15 * math.sin(t * 5);
    canvas.drawCircle(tip, r * 0.55 * pulse,
        Paint()
          ..color = hexColor(0xFFE3A3).withValues(alpha: 0.55)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.3));
    _star5(canvas, tip, r * 0.36 * pulse, t * 0.8);
    for (var k = 0; k < 4; k++) {
      final a = t * 2.2 + k * math.pi / 2;
      drawStar(canvas, tip + Offset(math.cos(a), math.sin(a)) * r * 0.55, r * 0.09 * (0.6 + 0.4 * math.sin(t * 7 + k)),
          Paint()..color = Colors.white);
    }
  }

  void _star5(Canvas canvas, Offset p, double s, double angle) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final a = angle - math.pi / 2 + i * math.pi / 5;
      final rr = i.isEven ? s : s * 0.45;
      final q = p + Offset(math.cos(a), math.sin(a)) * rr;
      i == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..shader = ui.Gradient.radial(p, s, [Colors.white, hexColor(0xFFD45C)]));
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.08
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.white);
  }

  // ---------------------------------------------------------------- head
  void _head(Canvas canvas, Offset c, double r, double t) {
    final h = c + Offset(0, -r * 1.3);
    final hair = Paint()
      ..shader = ui.Gradient.radial(h - Offset(r * 0.3, r * 0.6), r * 1.9, [hexColor(0xE7C6FF), hexColor(0xC99BF0), hexColor(0xF08CC0)], const [0, 0.55, 1]);
    // hair behind (bun + long locks that sway)
    final sway = math.sin(t * 1.9) * r * 0.08;
    canvas.drawCircle(h + Offset(0, -r * 1.0), r * 0.45, hair);
    for (final side in [-1.0, 1.0]) {
      canvas.drawPath(
          Path()
            ..moveTo(h.dx + side * r * 0.7, h.dy - r * 0.4)
            ..quadraticBezierTo(h.dx + side * r * 1.25 + sway, h.dy + r * 0.6, h.dx + side * r * 0.85 + sway, h.dy + r * 1.25)
            ..quadraticBezierTo(h.dx + side * r * 0.6, h.dy + r * 0.7, h.dx + side * r * 0.55, h.dy)
            ..close(),
          hair);
    }
    canvas.drawCircle(h, r * 1.08, hair);
    // face
    canvas.drawCircle(h + Offset(0, r * 0.08), r * 0.9,
        Paint()..shader = ui.Gradient.radial(h - Offset(r * 0.25, r * 0.2), r * 1.2, [hexColor(0xFFF3EA), hexColor(0xF7D3BF)]));
    // fringe
    canvas.drawPath(
        Path()
          ..moveTo(h.dx - r * 0.95, h.dy - r * 0.05)
          ..quadraticBezierTo(h.dx - r * 0.85, h.dy - r * 1.05, h.dx, h.dy - r * 1.02)
          ..quadraticBezierTo(h.dx + r * 0.85, h.dy - r * 1.05, h.dx + r * 0.95, h.dy - r * 0.05)
          ..quadraticBezierTo(h.dx + r * 0.6, h.dy - r * 0.55, h.dx + r * 0.2, h.dy - r * 0.42)
          ..quadraticBezierTo(h.dx, h.dy - r * 0.7, h.dx - r * 0.25, h.dy - r * 0.4)
          ..quadraticBezierTo(h.dx - r * 0.6, h.dy - r * 0.55, h.dx - r * 0.95, h.dy - r * 0.05)
          ..close(),
        hair);
    canvas.drawOval(Rect.fromCenter(center: h + Offset(-r * 0.45, -r * 0.78), width: r * 0.4, height: r * 0.16),
        Paint()..color = Colors.white.withValues(alpha: 0.55));
    // flower crown
    for (final (dx, dy, col, s) in [(-0.62, -0.8, 0xFFB3D6, 0.2), (-0.2, -1.05, 0xFFE3A3, 0.17), (0.25, -1.04, 0xBDEFFF, 0.17), (0.65, -0.78, 0xFF8FC2, 0.2)]) {
      drawFlower(canvas, h + Offset(dx * r, dy * r), r * s, hexColor(col), spin: t * 0.2 + dx);
    }
    // cheeks
    final blush = Paint()
      ..color = hexColor(0xFF7FA8).withValues(alpha: 0.45)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.06);
    for (final s in [-1.0, 1.0]) {
      canvas.drawOval(Rect.fromCenter(center: h + Offset(s * r * 0.52, r * 0.35), width: r * 0.3, height: r * 0.16), blush);
    }
    // eyes (blink every ~4 s)
    final cycle = t % 4.3;
    final open = cycle < 0.14 ? (0.1 + (cycle - 0.07).abs() * 12).clamp(0.1, 1.0) : 1.0;
    for (final s in [-1.0, 1.0]) {
      final e = h + Offset(s * r * 0.33, r * 0.1);
      canvas.drawOval(Rect.fromCenter(center: e, width: r * 0.2, height: r * 0.28 * open), Paint()..color = _plum);
      if (open > 0.5) {
        canvas.drawCircle(e + Offset(-r * 0.035, -r * 0.065), r * 0.05, Paint()..color = Colors.white);
        canvas.drawCircle(e + Offset(r * 0.04, r * 0.06), r * 0.022, Paint()..color = Colors.white);
        // two little lashes flicking outwards from the outer corner
        for (final k in [0.0, 1.0]) {
          canvas.drawLine(e + Offset(s * r * 0.09, -r * (0.07 - 0.06 * k)), e + Offset(s * r * 0.17, -r * (0.12 - 0.07 * k)),
              Paint()
                ..strokeWidth = r * 0.03
                ..strokeCap = StrokeCap.round
                ..color = _plum);
        }
      }
    }
    // mouth
    final m = h + Offset(0, r * 0.45);
    if (talking) {
      final o = 0.4 + 0.6 * math.sin(t * 14).abs();
      canvas.drawOval(Rect.fromCenter(center: m, width: r * 0.17, height: r * 0.15 * o), Paint()..color = _plum);
      canvas.drawOval(Rect.fromCenter(center: m + Offset(0, r * 0.03), width: r * 0.09, height: r * 0.05 * o), Paint()..color = hexColor(0xFF7FA8));
    } else {
      canvas.drawArc(Rect.fromCenter(center: m - Offset(0, r * 0.06), width: r * 0.22, height: r * 0.15), 0.3, math.pi - 0.6, false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = r * 0.045
            ..color = _plum);
    }
  }

  @override
  bool shouldRepaint(covariant RichaPainter old) => old.talking != talking || old.frozenAt != frozenAt;
}
