import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// RYMA'S PART — a little drawing of a breast mass as a radiologist describes it:
/// shape (1 round · 2 oval · 3 lobular · 4 irregular) and margin (1 circumscribed · 2 microlobulated ·
/// 3 obscured · 4 ill-defined · 5 spiculated). Null = unknown (a soft dashed circle).
/// Used by the patient cards and by the doctor panel chips, so both speak the same visual language.
class MassGlyph extends StatelessWidget {
  const MassGlyph({super.key, this.shape, this.margin, this.size = 48, this.color = const Color(0xFFE2457F), this.background = true});
  final int? shape, margin;
  final double size;
  final Color color;
  final bool background;

  @override
  Widget build(BuildContext context) =>
      SizedBox.square(dimension: size, child: CustomPaint(painter: _GlyphPainter(shape, margin, color, background)));
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.shape, this.margin, this.color, this.background);
  final int? shape, margin;
  final Color color;
  final bool background;

  /// Radius (in units of R) of the outline at angle th.
  double _r(double th) {
    final base = switch (shape) {
      2 => 1 / math.sqrt(math.pow(math.cos(th) / 1.18, 2) + math.pow(math.sin(th) / 0.78, 2)),
      3 => 0.9 + 0.13 * math.cos(3 * th + 0.5) + 0.05 * math.cos(5 * th),
      4 => 0.88 + 0.16 * math.sin(2 * th + 1) + 0.11 * math.sin(5 * th + 0.3) + 0.07 * math.sin(7 * th + 2),
      _ => 1.0,
    };
    return margin == 2 ? base + 0.06 * math.sin(14 * th).abs() : base;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final R = size.shortestSide * (margin == 5 ? 0.27 : 0.34);
    if (background) {
      canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.shortestSide * 0.28)),
          Paint()..shader = ui.Gradient.radial(c, size.shortestSide * 0.7, [const Color(0xFFFFF4FA), const Color(0xFFF1E4FB)]));
    }
    if (shape == null && margin == null) {
      canvas.drawCircle(c, R,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = size.shortestSide * 0.04
            ..color = color.withValues(alpha: 0.45));
      final tp = TextPainter(
          text: TextSpan(text: '?', style: TextStyle(color: color, fontSize: R, fontWeight: FontWeight.w900)), textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
      return;
    }
    final path = Path();
    for (var i = 0; i <= 120; i++) {
      final th = i / 120 * 2 * math.pi;
      final p = c + Offset(math.cos(th), math.sin(th)) * R * _r(th);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    // spiculated: thin rays reaching out like a little star
    if (margin == 5) {
      final ray = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = size.shortestSide * 0.025
        ..color = color.withValues(alpha: 0.8);
      for (var k = 0; k < 12; k++) {
        final th = k / 12 * 2 * math.pi + 0.2;
        final d = Offset(math.cos(th), math.sin(th));
        canvas.drawLine(c + d * R * _r(th) * 0.9, c + d * R * (1.55 + 0.2 * (k % 2)), ray);
      }
    }
    final fill = Paint()
      ..shader = ui.Gradient.radial(c - Offset(R * 0.3, R * 0.35), R * 1.4, [Colors.white, Color.lerp(color, Colors.white, 0.35)!, color], [0, 0.5, 1]);
    if (margin == 4) fill.maskFilter = MaskFilter.blur(BlurStyle.normal, R * 0.18); // ill-defined: blurry edge
    canvas.drawPath(path, fill);
    if (margin == 1 || margin == null) {
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = size.shortestSide * 0.03
            ..color = Color.lerp(color, Colors.black, 0.15)!);
    }
    // obscured: part of the edge hidden behind a soft veil of tissue
    if (margin == 3) {
      final veil = Paint()
        ..color = const Color(0xFFF1E4FB).withValues(alpha: 0.92)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, R * 0.12);
      for (final (dx, dy, r) in [(0.7, -0.45, 0.55), (0.95, 0.1, 0.5), (0.55, 0.6, 0.45)]) {
        canvas.drawCircle(c + Offset(dx * R, dy * R), r * R, veil);
      }
    }
    canvas.drawOval(Rect.fromCenter(center: c - Offset(R * 0.3, R * 0.38), width: R * 0.5, height: R * 0.28),
        Paint()..color = Colors.white.withValues(alpha: 0.75));
  }

  @override
  bool shouldRepaint(covariant _GlyphPainter old) => old.shape != shape || old.margin != margin || old.color != color;
}
