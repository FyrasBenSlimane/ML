import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// RYMA'S PART — small drawing helpers shared by the garden and its creatures
/// (stars, petals, flowers, clouds, butterflies). All sizes are in pixels.

Color hexColor(int v) => Color(0xFF000000 | v);

/// Thin 4-point star with curved edges.
void drawStar(Canvas canvas, Offset p, double s, Paint paint, {double angle = 0}) {
  if (s <= 0.3) return;
  final q = s * 0.16;
  canvas.save();
  canvas.translate(p.dx, p.dy);
  canvas.rotate(angle);
  canvas.drawPath(
      Path()
        ..moveTo(0, -s)
        ..quadraticBezierTo(q, -q, s, 0)
        ..quadraticBezierTo(q, q, 0, s)
        ..quadraticBezierTo(-q, q, -s, 0)
        ..quadraticBezierTo(-q, -q, 0, -s)
        ..close(),
      paint);
  canvas.restore();
}

/// A cherry-blossom petal (rounded drop with a tiny notch), pointing up before rotation.
void drawPetal(Canvas canvas, Offset p, double s, double angle, Color color, {double flip = 1}) {
  canvas.save();
  canvas.translate(p.dx, p.dy);
  canvas.rotate(angle);
  canvas.scale(flip, 1);
  final path = Path()
    ..moveTo(0, s * 0.55)
    ..cubicTo(s * 0.62, s * 0.2, s * 0.5, -s * 0.5, s * 0.1, -s * 0.5)
    ..lineTo(0, -s * 0.32)
    ..lineTo(-s * 0.1, -s * 0.5)
    ..cubicTo(-s * 0.5, -s * 0.5, -s * 0.62, s * 0.2, 0, s * 0.55)
    ..close();
  canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, s * 0.55), Offset(0, -s * 0.5),
            [Color.lerp(color, Colors.white, 0.55)!, color]));
  canvas.restore();
}

/// A simple glowing 5-petal flower; [open] 0–1 lets it breathe (bud → bloom).
void drawFlower(Canvas canvas, Offset p, double r, Color color, {double open = 1, double glow = 0, double spin = 0}) {
  if (glow > 0) {
    canvas.drawCircle(p, r * 1.9,
        Paint()
          ..color = color.withValues(alpha: 0.35 * glow)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.9));
  }
  final len = r * (0.55 + 0.45 * open), wid = len * 0.62;
  // gradient centred on the flower's heart (each petal is drawn around the local origin)
  final petal = Paint()
    ..shader = ui.Gradient.radial(Offset.zero, len,
        [Color.lerp(color, hexColor(0x6A3A84), 0.25)!, color, Color.lerp(color, Colors.white, 0.5)!], [0, 0.55, 1]);
  final shape = Path()
    ..moveTo(0, 0)
    ..cubicTo(wid, -len * 0.25, wid * 0.8, -len, 0, -len)
    ..cubicTo(-wid * 0.8, -len, -wid, -len * 0.25, 0, 0);
  for (var i = 0; i < 5; i++) {
    canvas.save();
    canvas.translate(p.dx, p.dy);
    canvas.rotate(spin + i * 2 * math.pi / 5 + (1 - open) * 0.5);
    canvas.drawPath(shape, petal);
    canvas.restore();
  }
  final h = r * (0.16 + 0.1 * open);
  canvas.drawCircle(p, h, Paint()..shader = ui.Gradient.radial(p - Offset(h * 0.3, h * 0.3), h * 1.3, [hexColor(0xFFF8D6), hexColor(0xFFC857)]));
}

/// A puffy pastel cloud: shadowed underside, sunny top.
void drawCloud(Canvas canvas, Offset c, double w, {double alpha = 1}) {
  const bumps = [(-0.38, 0.06, 0.20), (-0.18, -0.10, 0.27), (0.08, -0.16, 0.30), (0.3, -0.04, 0.24), (0.44, 0.08, 0.16), (0.0, 0.1, 0.3)];
  final shade = Paint()
    ..color = hexColor(0xF2C6DE).withValues(alpha: 0.75 * alpha)
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.02);
  final light = Paint()
    ..shader = ui.Gradient.linear(c - Offset(0, w * 0.3), c + Offset(0, w * 0.15),
        [Colors.white.withValues(alpha: alpha), hexColor(0xFFF0F7).withValues(alpha: 0.95 * alpha)])
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.01);
  for (final (x, y, r) in bumps) {
    canvas.drawCircle(c + Offset(x * w, y * w + w * 0.05), r * w, shade);
  }
  for (final (x, y, r) in bumps) {
    canvas.drawCircle(c + Offset(x * w, y * w), r * w * 0.96, light);
  }
}

/// A pastel butterfly; [flap] 0–1 closes / opens the wings; drawn facing [heading] (radians).
void drawButterfly(Canvas canvas, Offset p, double w, double heading, double flap, Color a, Color b) {
  canvas.save();
  canvas.translate(p.dx, p.dy);
  canvas.rotate(heading + math.pi / 2);
  for (final side in [-1.0, 1.0]) {
    canvas.save();
    canvas.scale(side * (0.45 + 0.55 * flap), 1);
    canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..cubicTo(w * 0.3, -w * 1.05, w * 1.15, -w * 1.0, w * 0.95, -w * 0.25)
          ..cubicTo(w * 0.85, w * 0.05, w * 0.3, w * 0.05, 0, 0),
        Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(w, -w), [a, Color.lerp(a, Colors.white, 0.65)!]));
    canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..cubicTo(w * 0.55, w * 0.1, w * 0.85, w * 0.55, w * 0.45, w * 0.75)
          ..cubicTo(w * 0.2, w * 0.85, w * 0.05, w * 0.4, 0, 0),
        Paint()..color = b);
    canvas.drawCircle(Offset(w * 0.62, -w * 0.5), w * 0.09, Paint()..color = Colors.white);
    canvas.restore();
  }
  canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, w * 0.15), width: w * 0.1, height: w * 0.6), Radius.circular(w)),
      Paint()..color = hexColor(0xA77BB5));
  canvas.restore();
}
