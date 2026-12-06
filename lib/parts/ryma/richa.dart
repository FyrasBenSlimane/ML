import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'ryma_fx.dart';

/// RYMA'S PART — « Richa », the Pinky Promise fairy and the patient's guide everywhere in the garden.
/// Her portrait is an illustration (generated in Ryma's Canva, cut out by ml/ryma/make_richa_art.py →
/// assets/ryma/richa.png); everything that moves is painted around it: iridescent wings that flutter behind her,
/// a soft float and sway, blinking eyes, a mouth that moves while she is [talking], a twinkling wand star with a
/// glitter trail, and fairy dust falling from her skirt. Respects "reduce motion": she then stays still, wings open.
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
    final k = widget.size / _Art.side;
    return Semantics(
      label: 'Richa',
      image: true,
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _clock,
          builder: (context, _) {
            final t = still ? 1.0 : _clock.value * 600;
            // she floats and sways a little around her waist
            final bob = still ? 0.0 : math.sin(t * 1.8) * 12 * k;
            final sway = still ? 0.0 : math.sin(t * 0.9) * 0.045;
            return Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(child: CustomPaint(painter: _BackPainter(t, moving: !still))),
              Positioned.fill(
                child: Transform.translate(
                  offset: Offset(0, bob),
                  child: Transform.rotate(
                    angle: sway,
                    origin: Offset((_Art.pivot.dx - _Art.side / 2) * k, (_Art.pivot.dy - _Art.side / 2) * k),
                    child: Stack(children: [
                      Positioned.fill(child: CustomPaint(painter: _WingsPainter(t, moving: !still))),
                      Positioned.fill(
                        child: Image.asset(_Art.asset, fit: BoxFit.contain, filterQuality: FilterQuality.medium, gaplessPlayback: true),
                      ),
                      Positioned.fill(child: CustomPaint(painter: _FacePainter(t, talking: widget.talking && !still, moving: !still))),
                    ]),
                  ),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

/// Where things are on the portrait (pixels of the 768 × 768 assets/ryma/richa.png).
class _Art {
  static const asset = 'assets/ryma/richa.png';
  static const side = 768.0;
  static const pivot = Offset(380, 400);
  static const eyes = [(Offset(321, 208), Size(58, 58)), (Offset(429, 220), Size(60, 58))];
  static const mouth = Offset(366, 257);
  static const wandTip = Offset(176, 229);
  static const wingRoot = Offset(385, 330);
  static const skirt = Offset(372, 515);
  static const skinTop = Color(0xFFFDEAE1), skinBlush = Color(0xFFFDD2D0), lash = Color(0xFF4F1F2E);
}

/// Behind her (does not float): a pink aura and the fairy dust falling from her skirt.
class _BackPainter extends CustomPainter {
  _BackPainter(this.t, {required this.moving});
  final double t;
  final bool moving;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _Art.side);
    canvas.drawCircle(const Offset(384, 360), 300,
        Paint()
          ..color = hexColor(0xFFC4E1).withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 110));
    const dust = [0xFFE3A3, 0xFFFFFF, 0xD9C2FF, 0xBDEFFF, 0xFFB3D6, 0xFFFFFF, 0xC8F5DF, 0xFFD1EC, 0xFFE3A3, 0xD9C2FF];
    for (var k = 0; k < dust.length; k++) {
      final ph = moving ? (t * 0.4 + k / dust.length) % 1.0 : k / dust.length;
      final p = _Art.skirt + Offset(math.sin(k * 2.3 + t * 0.8) * 120, 20 + ph * 210);
      drawStar(canvas, p, 15 * (1 - ph), Paint()..color = hexColor(dust[k]).withValues(alpha: 1 - ph), angle: t + k);
    }
  }

  @override
  bool shouldRepaint(covariant _BackPainter old) => old.t != t;
}

/// Iridescent wings behind her back, fluttering (each side flips around the root).
class _WingsPainter extends CustomPainter {
  _WingsPainter(this.t, {required this.moving});
  final double t;
  final bool moving;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _Art.side);
    const r = 142.0; // wing unit: wide enough to show beyond her long hair
    final flap = moving ? 0.45 + 0.55 * (0.5 + 0.5 * math.sin(t * 13)) : 1.0;
    final shimmer = 0.5 + 0.5 * math.sin(t * 2);
    final upper = Path()
      ..moveTo(0, 0)
      ..cubicTo(r * 0.3, -r * 1.7, r * 2.4, -r * 2.6, r * 2.75, -r * 1.65)
      ..cubicTo(r * 3.0, -r * 0.8, r * 1.4, -r * 0.1, 0, 0);
    final lower = Path()
      ..moveTo(0, 0)
      ..cubicTo(r * 1.2, r * 0.05, r * 2.3, r * 0.6, r * 1.9, r * 1.25)
      ..cubicTo(r * 1.35, r * 1.7, r * 0.4, r * 0.95, 0, 0);
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(_Art.wingRoot.dx, _Art.wingRoot.dy);
      canvas.scale(side * flap, 1);
      canvas.rotate(-0.12);
      for (final (wing, tip) in [(lower, const Offset(r * 1.9, r * 1.2)), (upper, const Offset(r * 2.7, -r * 1.8))]) {
        canvas.drawPath(
            wing,
            Paint()
              ..shader = ui.Gradient.linear(Offset.zero, tip, [
                Colors.white.withValues(alpha: 0.9),
                hexColor(0xFFA6D2).withValues(alpha: 0.75),
                Color.lerp(hexColor(0xB9A2FF), hexColor(0x9FE4FF), shimmer)!.withValues(alpha: 0.72),
                hexColor(0xA8EFD0).withValues(alpha: 0.7),
              ], const [0, 0.35, 0.7, 1]));
        // a soft lilac rim (visible on the app's light backgrounds) with a white glint inside
        canvas.drawPath(
            wing,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 7
              ..color = hexColor(0xD8B4F0).withValues(alpha: 0.9));
        canvas.drawPath(
            wing,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.5
              ..color = Colors.white);
      }
      final vein = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..color = Colors.white.withValues(alpha: 0.75);
      canvas.drawPath(Path()..moveTo(r * 0.2, -r * 0.2)..quadraticBezierTo(r * 1.4, -r * 1.2, r * 2.4, -r * 1.6), vein);
      canvas.drawPath(Path()..moveTo(r * 0.2, r * 0.1)..quadraticBezierTo(r * 1.1, r * 0.5, r * 1.6, r * 1.05), vein);
      for (final (p, ph) in [(const Offset(r * 1.9, -r * 1.5), 0.0), (const Offset(r * 1.2, -r * 0.9), 2.0), (const Offset(r * 1.3, r * 0.7), 4.0)]) {
        drawStar(canvas, p, 13 * (0.5 + 0.5 * math.sin(t * 2.5 + ph)), Paint()..color = Colors.white);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _WingsPainter old) => old.t != t;
}

/// On top of the portrait: eyelids when she blinks, a moving mouth when she talks, the wand's sparkles.
class _FacePainter extends CustomPainter {
  _FacePainter(this.t, {required this.talking, required this.moving});
  final double t;
  final bool talking, moving;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _Art.side);
    if (moving) _blink(canvas);
    if (talking) _mouth(canvas);
    _wand(canvas);
  }

  /// Every ~4.3 s the lids close for 0.16 s: skin slides down over each eye, the lash line rides on its edge.
  void _blink(Canvas canvas) {
    final cycle = t % 4.3;
    if (cycle > 0.16) return;
    final shut = 1 - ((cycle - 0.08).abs() / 0.08); // 0 → 1 → 0
    for (final (c, s) in _Art.eyes) {
      final box = Rect.fromCenter(center: c, width: s.width, height: s.height);
      final edge = box.top + box.height * shut;
      canvas.save();
      canvas.clipPath(Path()..addOval(box.inflate(4)));
      canvas.drawRect(Rect.fromLTRB(box.left - 6, box.top - 6, box.right + 6, edge),
          Paint()..shader = ui.Gradient.linear(box.topCenter, box.bottomCenter, [_Art.skinTop, _Art.skinBlush]));
      canvas.restore();
      // the lash line: arched while closing, a soft smile-shaped curve when shut
      final bend = box.height * (0.25 - 0.4 * shut);
      canvas.drawPath(
          Path()
            ..moveTo(box.left + 2, edge - bend * 0.2)
            ..quadraticBezierTo(c.dx, edge + bend, box.right - 2, edge - bend * 0.2),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6
            ..strokeCap = StrokeCap.round
            ..color = _Art.lash);
    }
  }

  /// A small open mouth over the smile, opening and closing like syllables.
  void _mouth(Canvas canvas) {
    final o = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * 15)).abs() * (0.6 + 0.4 * math.sin(t * 4.1).abs());
    const m = _Art.mouth;
    canvas.drawOval(Rect.fromCenter(center: m, width: 40, height: 14), Paint()..color = _Art.skinTop); // hide the smile
    final mouth = Rect.fromCenter(center: m + const Offset(0, 2), width: 22 + 6 * o, height: 6 + 14 * o);
    canvas.drawOval(mouth, Paint()..color = hexColor(0xA8405A));
    canvas.save();
    canvas.clipPath(Path()..addOval(mouth));
    canvas.drawOval(Rect.fromCenter(center: mouth.bottomCenter - Offset(0, mouth.height * 0.18), width: mouth.width * 0.7, height: mouth.height * 0.55),
        Paint()..color = hexColor(0xF28BA5));
    canvas.restore();
    canvas.drawOval(
        mouth,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = hexColor(0x7A2E43));
  }

  /// The wand's star twinkles and leaves a little trail of glitter.
  void _wand(Canvas canvas) {
    const tip = _Art.wandTip;
    final pulse = moving ? 0.5 + 0.5 * math.sin(t * 3.2) : 1.0;
    canvas.drawCircle(tip, 30 + 12 * pulse,
        Paint()
          ..color = hexColor(0xFFF1A8).withValues(alpha: 0.35 + 0.25 * pulse)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18));
    if (!moving) return;
    for (var k = 0; k < 9; k++) {
      final ph = (t * 0.55 + k / 9) % 1.0;
      final p = tip + Offset(-ph * 70 + math.sin(t * 2 + k) * 14, -ph * 95 + math.cos(t * 1.7 + k * 1.3) * 10);
      final col = [0xFFE3A3, 0xFFB3D6, 0xD9C2FF, 0xBDEFFF][k % 4];
      drawStar(canvas, p, 14 * (1 - ph), Paint()..color = hexColor(col).withValues(alpha: 0.9 * (1 - ph)), angle: t * 3 + k);
    }
    drawStar(canvas, tip + const Offset(18, -20), 9 + 7 * pulse, Paint()..color = Colors.white, angle: t);
  }

  @override
  bool shouldRepaint(covariant _FacePainter old) => old.t != t || old.talking != talking;
}
