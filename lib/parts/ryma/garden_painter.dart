import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'ryma_fx.dart';

/// RYMA'S PART — the fairy oasis garden of Pinky Promise, painted live:
/// dawn sky with light rays and clouds, far floating islands, the main floating island (cherry tree,
/// glowing flowers, the little gazebo of the Garden Court), a waterfall with a faint rainbow, a lotus pond
/// with ripples, breathing flowers on the hills, drifting petals, fireflies and butterflies.

/// Where everything sits, for a given screen size (shared by the painter and the tappable lanterns).
class GardenLayout {
  GardenLayout(this.size) {
    final w = size.width, h = size.height;
    final portrait = h > w;
    islandW = math.min(w * 0.86, h * (portrait ? 0.74 : 0.62));
    islandC = Offset(w * 0.5, h * (portrait ? 0.38 : 0.42));
    pondC = Offset(w * 0.5, h * (portrait ? 0.8 : 0.86));
    pondW = math.min(w * 0.92, islandW * 1.25);
    pondH = math.max(h * 0.09, pondW * 0.16);
    hillY = h * (portrait ? 0.7 : 0.76);
    waterfallX = islandC.dx + islandW * 0.3;
    treePos = islandC + Offset(-islandW * 0.2, -islandW * 0.02);
    gazeboPos = islandC + Offset(islandW * 0.16, -islandW * 0.03);
    farIslands = [Offset(w * 0.12, h * 0.2), Offset(w * 0.88, h * 0.17)];
    farW = islandW * 0.26;
  }

  final Size size;
  late final double islandW, pondW, pondH, hillY, waterfallX, farW;
  late final Offset islandC, pondC, treePos, gazeboPos;
  late final List<Offset> farIslands;

  /// Top of the island's grass, given its current bob.
  double islandTop(double bob) => islandC.dy + bob;
}

class _Rnd {
  _Rnd(this.seed) : _r = math.Random(seed);
  final int seed;
  final math.Random _r;
  double get d => _r.nextDouble();
}

/// Everything random is drawn once (same garden every time).
class GardenScene {
  GardenScene() {
    final r = _Rnd(15);
    petals = List.generate(38, (_) => (r.d, r.d, 0.6 + r.d * 0.8, r.d * math.pi * 2, r.d));
    flies = List.generate(34, (_) => (r.d, 0.25 + r.d * 0.7, r.d * 6.3, 0.5 + r.d));
    hillFlowers = List.generate(26, (_) => (r.d, r.d, 0.7 + r.d * 0.6, r.d * 6.3, r.d));
    islandFlowers = List.generate(16, (_) => (r.d - 0.5, r.d, 0.6 + r.d * 0.5, r.d * 6.3));
    canopy = List.generate(16, (_) => (r.d - 0.5, r.d - 0.5, 0.45 + r.d * 0.55, r.d));
    clouds = List.generate(6, (i) => (r.d, 0.06 + r.d * 0.28, 0.12 + r.d * 0.12, (i.isEven ? 1 : -1) * (0.004 + r.d * 0.006)));
    crystals = List.generate(7, (_) => (r.d - 0.5, 0.15 + r.d * 0.6, 0.5 + r.d * 0.6, r.d));
  }

  late final List<(double, double, double, double, double)> petals, hillFlowers;
  late final List<(double, double, double, double)> flies, islandFlowers, canopy, clouds, crystals;
}

const _flowerColors = [0xFF8FC2, 0xFFB3D6, 0xE7B4FF, 0xFFBE9C, 0xC9B8FF, 0xFFD3E5, 0xA8E6CF];

class GardenPainter extends CustomPainter {
  GardenPainter(this.scene, this.clock, {this.frozenAt}) : super(repaint: clock);
  final GardenScene scene;
  final Animation<double> clock;
  final double? frozenAt;

  late double t;
  late GardenLayout L;

  @override
  void paint(Canvas canvas, Size size) {
    t = frozenAt ?? clock.value * 600;
    L = GardenLayout(size);
    final bob = math.sin(t * 0.5) * size.height * 0.008;
    _sky(canvas, size);
    _clouds(canvas, size, far: true);
    _farIslands(canvas);
    _clouds(canvas, size, far: false);
    _hills(canvas, size, back: true);
    _pond(canvas, size);
    _island(canvas, bob);
    _waterfall(canvas, size, bob);
    _hills(canvas, size, back: false);
    _butterflies(canvas, size);
    _fireflies(canvas, size);
    _petals(canvas, size, bob);
  }

  // ---------------------------------------------------------------- sky
  void _sky(Canvas canvas, Size s) {
    final rect = Offset.zero & s;
    canvas.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter,
              [hexColor(0xF4C4E4), hexColor(0xE4D2FF), hexColor(0xFFE2EC), hexColor(0xFFEBD9)], [0, 0.38, 0.7, 1]));
    final sun = Offset(s.width * 0.5, s.height * 0.2);
    canvas.drawCircle(
        sun,
        s.longestSide * 0.55,
        Paint()
          ..shader = ui.Gradient.radial(sun, s.longestSide * 0.55,
              [Colors.white.withValues(alpha: 0.85), hexColor(0xFFF1F8).withValues(alpha: 0.45), hexColor(0xFFF1F8).withValues(alpha: 0)],
              [0, 0.25, 1]));
    final ray = Paint()
      ..blendMode = BlendMode.plus
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.shortestSide * 0.03);
    for (var i = 0; i < 9; i++) {
      final a = -math.pi / 2 + (i - 4) * 0.33 + math.sin(t * 0.05 + i) * 0.05;
      final len = s.longestSide * 0.9, half = 0.05 + 0.02 * math.sin(t * 0.3 + i * 2);
      ray.shader = ui.Gradient.radial(sun, len, [Colors.white.withValues(alpha: 0.08), Colors.white.withValues(alpha: 0)]);
      canvas.drawPath(
          Path()
            ..moveTo(sun.dx, sun.dy)
            ..lineTo(sun.dx + len * math.cos(a - half), sun.dy - len * math.sin(a - half).abs())
            ..lineTo(sun.dx + len * math.cos(a + half), sun.dy - len * math.sin(a + half).abs())
            ..close(),
          ray);
    }
  }

  void _clouds(Canvas canvas, Size s, {required bool far}) {
    for (var i = 0; i < scene.clouds.length; i++) {
      if ((i < 3) != far) continue;
      final (x0, y, w, speed) = scene.clouds[i];
      final cw = s.width * w * (far ? 0.8 : 1.25);
      final x = ((x0 + t * speed) % 1.4 + 1.4) % 1.4 - 0.2;
      drawCloud(canvas, Offset(x * s.width, y * s.height + math.sin(t * 0.2 + i) * 4), cw, alpha: far ? 0.7 : 0.95);
    }
  }

  // ---------------------------------------------------------------- islands
  void _islandShape(Canvas canvas, Offset c, double w, {double haze = 0, bool details = true}) {
    final top = Rect.fromCenter(center: c, width: w, height: w * 0.2);
    final under = Path()
      ..moveTo(top.left, c.dy)
      ..cubicTo(top.left + w * 0.05, c.dy + w * 0.28, c.dx - w * 0.18, c.dy + w * 0.36, c.dx - w * 0.04, c.dy + w * 0.48)
      ..quadraticBezierTo(c.dx + w * 0.02, c.dy + w * 0.52, c.dx + w * 0.07, c.dy + w * 0.42)
      ..cubicTo(c.dx + w * 0.22, c.dy + w * 0.32, top.right - w * 0.04, c.dy + w * 0.24, top.right, c.dy)
      ..close();
    Color hz(int v) => Color.lerp(hexColor(v), hexColor(0xF3E3FF), haze)!;
    canvas.drawPath(
        under,
        Paint()
          ..shader = ui.Gradient.linear(Offset(c.dx, c.dy), Offset(c.dx, c.dy + w * 0.5),
              [hz(0xC9A7E8), hz(0xE7A6CC), hz(0xFFC8B4), hz(0xF6D9FF)], [0, 0.35, 0.7, 1]));
    if (details) {
      final band = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.006
        ..color = Colors.white.withValues(alpha: 0.35);
      for (final f in [0.12, 0.22, 0.32]) {
        canvas.drawPath(
            Path()
              ..moveTo(c.dx - w * (0.42 - f * 0.6), c.dy + w * f)
              ..quadraticBezierTo(c.dx, c.dy + w * (f + 0.05), c.dx + w * (0.4 - f * 0.6), c.dy + w * f),
            band);
      }
      // hanging glowing crystals and vines
      for (final (x, y, s, ph) in scene.crystals) {
        final p = Offset(c.dx + x * w * 0.7 * (1 - y * 0.5), c.dy + w * y * 0.42);
        final glow = 0.6 + 0.4 * math.sin(t * 1.3 + ph * 6);
        canvas.drawCircle(p, w * 0.03 * s,
            Paint()
              ..color = hexColor(0xFFE3F1).withValues(alpha: 0.6 * glow)
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.02));
        final d = w * 0.022 * s;
        canvas.drawPath(
            Path()
              ..moveTo(p.dx, p.dy - d)
              ..lineTo(p.dx + d * 0.55, p.dy)
              ..lineTo(p.dx, p.dy + d * 1.4)
              ..lineTo(p.dx - d * 0.55, p.dy)
              ..close(),
            Paint()
              ..shader = ui.Gradient.linear(p - Offset(d, d), p + Offset(d, d),
                  [Colors.white, [hexColor(0xFFB3D6), hexColor(0xBDEFFF), hexColor(0xE0C2FF)][(ph * 3).floor() % 3]]));
      }
      final vine = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = w * 0.006
        ..color = hexColor(0x8FCFB0);
      for (var k = 0; k < 5; k++) {
        final x0 = c.dx - w * 0.38 + k * w * 0.19;
        final len = w * (0.12 + 0.06 * ((k * 7) % 3));
        final sway = math.sin(t * 0.8 + k) * w * 0.012;
        final path = Path()..moveTo(x0, c.dy + w * 0.03);
        path.quadraticBezierTo(x0 + sway, c.dy + len * 0.6, x0 + sway * 1.6, c.dy + len);
        canvas.drawPath(path, vine);
        drawFlower(canvas, Offset(x0 + sway * 1.6, c.dy + len), w * 0.012, hexColor(_flowerColors[k % 7]), glow: 0.5);
      }
    }
    // grass top
    canvas.drawOval(
        top,
        Paint()
          ..shader = ui.Gradient.linear(top.topCenter, top.bottomCenter,
              [hz(0xD7F5E6), hz(0xA8E6CF), hz(0x8FD3B6)], [0, 0.5, 1]));
    canvas.drawOval(top.deflate(w * 0.02).shift(Offset(0, -w * 0.012)),
        Paint()..color = Colors.white.withValues(alpha: 0.22 * (1 - haze)));
  }

  void _farIslands(Canvas canvas) {
    for (var i = 0; i < L.farIslands.length; i++) {
      final c = L.farIslands[i] + Offset(0, math.sin(t * 0.4 + i * 2) * L.farW * 0.05);
      _islandShape(canvas, c, L.farW, haze: 0.55, details: false);
      for (var k = 0; k < 4; k++) {
        drawFlower(canvas, c + Offset((k - 1.5) * L.farW * 0.18, -L.farW * 0.03), L.farW * 0.05,
            hexColor(_flowerColors[(k + i * 2) % 7]).withValues(alpha: 0.8), open: 0.8 + 0.2 * math.sin(t + k));
      }
    }
  }

  void _island(Canvas canvas, double bob) {
    final w = L.islandW;
    final c = L.islandC + Offset(0, bob);
    _islandShape(canvas, c, w);
    _tree(canvas, L.treePos + Offset(0, bob), w);
    _gazebo(canvas, L.gazeboPos + Offset(0, bob), w);
    for (final (x, y, s, ph) in scene.islandFlowers) {
      final p = c + Offset(x * w * 0.82, (y - 0.5) * w * 0.12);
      final open = 0.5 + 0.5 * math.sin(t * 0.9 + ph);
      drawFlower(canvas, p, w * 0.022 * s, hexColor(_flowerColors[(ph * 7).floor() % 7]), open: open, glow: 0.4 + 0.4 * open);
    }
  }

  void _tree(Canvas canvas, Offset base, double w) {
    final trunk = Paint()
      ..shader = ui.Gradient.linear(base, base - Offset(0, w * 0.3), [hexColor(0xA9799B), hexColor(0xD3A6C0)]);
    final tw = w * 0.024;
    canvas.drawPath(
        Path()
          ..moveTo(base.dx - tw, base.dy)
          ..cubicTo(base.dx - tw * 0.6, base.dy - w * 0.1, base.dx - w * 0.05, base.dy - w * 0.16, base.dx - w * 0.03, base.dy - w * 0.27)
          ..lineTo(base.dx + w * 0.0, base.dy - w * 0.27)
          ..cubicTo(base.dx - w * 0.01, base.dy - w * 0.17, base.dx + tw * 0.9, base.dy - w * 0.1, base.dx + tw, base.dy)
          ..close(),
        trunk);
    final branch = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.01
      ..color = hexColor(0xC293B2);
    canvas.drawLine(base - Offset(w * 0.02, w * 0.18), base + Offset(w * 0.08, -w * 0.25), branch);
    canvas.drawLine(base - Offset(w * 0.03, w * 0.2), base - Offset(w * 0.12, w * 0.27), branch);
    final crown = base - Offset(w * 0.015, w * 0.31);
    final sway = math.sin(t * 0.6) * w * 0.004;
    canvas.drawCircle(crown, w * 0.17,
        Paint()
          ..color = hexColor(0xFFC2DE).withValues(alpha: 0.45)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.05));
    for (final (x, y, s, ph) in scene.canopy) {
      final p = crown + Offset(x * w * 0.26 + sway, y * w * 0.15);
      final r = w * 0.052 * s;
      canvas.drawCircle(
          p,
          r,
          Paint()
            ..shader = ui.Gradient.radial(p - Offset(r * 0.3, r * 0.4), r * 1.3,
                [hexColor(0xFFF0F7), [hexColor(0xFFB3D6), hexColor(0xFF9EC8), hexColor(0xF7C6E8)][(ph * 3).floor() % 3]]));
    }
    for (var k = 0; k < 9; k++) {
      final a = k * 0.7 + 0.3;
      final p = crown + Offset(math.cos(a) * w * 0.12, math.sin(a) * w * 0.07);
      drawFlower(canvas, p, w * 0.011, Colors.white, open: 0.7 + 0.3 * math.sin(t * 1.2 + k));
    }
  }

  void _gazebo(Canvas canvas, Offset base, double w) {
    final gw = w * 0.16, gh = w * 0.14;
    final white = Paint()..shader = ui.Gradient.linear(base - Offset(gw / 2, 0), base + Offset(gw / 2, 0), [Colors.white, hexColor(0xEADFF7)]);
    canvas.drawOval(Rect.fromCenter(center: base, width: gw * 1.15, height: gw * 0.22), Paint()..color = hexColor(0xEDE3FA));
    for (var k = 0; k < 4; k++) {
      final x = base.dx - gw * 0.42 + k * gw * 0.28;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - gw * 0.03, base.dy - gh, gw * 0.06, gh), Radius.circular(gw * 0.03)), white);
    }
    final roofBase = base.dy - gh;
    canvas.drawPath(
        Path()
          ..moveTo(base.dx - gw * 0.58, roofBase)
          ..quadraticBezierTo(base.dx - gw * 0.45, roofBase - gh * 0.62, base.dx, roofBase - gh * 0.72)
          ..quadraticBezierTo(base.dx + gw * 0.45, roofBase - gh * 0.62, base.dx + gw * 0.58, roofBase)
          ..close(),
        Paint()
          ..shader = ui.Gradient.linear(Offset(base.dx, roofBase - gh * 0.7), Offset(base.dx, roofBase),
              [hexColor(0xFFC2DE), hexColor(0xF08AB8)]));
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(base.dx, roofBase), width: gw * 1.2, height: gh * 0.1), Radius.circular(gh)),
        Paint()..color = Colors.white);
    // little heart on top + a garland of flowers
    final hp = Offset(base.dx, roofBase - gh * 0.86);
    canvas.drawCircle(hp, gw * 0.06,
        Paint()
          ..color = hexColor(0xFF7FB0).withValues(alpha: 0.5 + 0.3 * math.sin(t * 2))
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, gw * 0.05));
    drawStar(canvas, hp, gw * 0.07, Paint()..color = Colors.white, angle: t * 0.4);
    for (var k = 0; k < 6; k++) {
      final x = base.dx - gw * 0.5 + k * gw * 0.2;
      drawFlower(canvas, Offset(x, roofBase + gh * 0.08 + math.sin(k * 1.4) * gh * 0.03), gw * 0.05, hexColor(_flowerColors[k % 7]),
          open: 0.8 + 0.2 * math.sin(t * 1.5 + k));
    }
  }

  // ---------------------------------------------------------------- water
  void _waterfall(Canvas canvas, Size s, double bob) {
    // front lip of the grass oval at the waterfall's x (ellipse of half-height islandW * 0.1)
    final top = L.islandTop(bob) + L.islandW * 0.1 * math.sqrt(1 - math.pow((L.waterfallX - L.islandC.dx) / (L.islandW / 2), 2));
    final bottom = L.pondC.dy - L.pondH * 0.1;
    final x = L.waterfallX, ww = L.islandW * 0.05;
    final body = Rect.fromLTRB(x - ww / 2, top, x + ww / 2, bottom);
    canvas.drawRRect(
        RRect.fromRectAndRadius(body, Radius.circular(ww / 2)),
        Paint()
          ..shader = ui.Gradient.linear(body.topCenter, body.bottomCenter,
              [Colors.white.withValues(alpha: 0.9), hexColor(0xCDEFFF).withValues(alpha: 0.75), Colors.white.withValues(alpha: 0.85)],
              [0, 0.5, 1]));
    final streak = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = ww * 0.09
      ..color = Colors.white.withValues(alpha: 0.85);
    final span = bottom - top;
    for (var k = 0; k < 7; k++) {
      final lx = body.left + ww * (0.15 + 0.7 * k / 6);
      final seg = span * 0.12;
      for (var j = 0; j < 3; j++) {
        final y0 = top + ((t * (0.35 + 0.05 * k) * span / 2 + j * span / 3 + k * 37) % span);
        canvas.drawLine(Offset(lx, y0), Offset(lx, math.min(y0 + seg, bottom)), streak);
      }
    }
    // mist + faint rainbow
    final mist = Offset(x, bottom);
    for (var k = 0; k < 6; k++) {
      final p = mist + Offset((k - 2.5) * ww * 0.7, -ww * 0.2 * (k % 2));
      canvas.drawCircle(p, ww * (0.9 + 0.3 * math.sin(t * 2 + k)),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.55)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, ww * 0.5));
    }
    const rainbow = [0xFFB3C7, 0xFFD6A8, 0xFFF3B0, 0xC8F2D4, 0xBDE3FF, 0xD9C2FF];
    for (var k = 0; k < rainbow.length; k++) {
      canvas.drawArc(Rect.fromCircle(center: mist + Offset(ww * 1.5, 0), radius: ww * (3.2 - k * 0.22)), math.pi * 1.05, math.pi * 0.6, false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = ww * 0.22
            ..color = hexColor(rainbow[k]).withValues(alpha: 0.35 + 0.1 * math.sin(t * 0.7))
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, ww * 0.08));
    }
  }

  void _pond(Canvas canvas, Size s) {
    final rect = Rect.fromCenter(center: L.pondC, width: L.pondW, height: L.pondH);
    canvas.drawOval(rect.inflate(L.pondH * 0.08), Paint()..color = hexColor(0xFDF0F7));
    canvas.drawOval(
        rect,
        Paint()
          ..shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter,
              [hexColor(0xC9E7FF), hexColor(0xDCCBFF), hexColor(0xF9C9E2)], [0, 0.5, 1]));
    canvas.save();
    canvas.clipPath(Path()..addOval(rect));
    final shimmer = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = L.pondH * 0.03
      ..color = Colors.white.withValues(alpha: 0.6);
    for (var k = 0; k < 9; k++) {
      final y = rect.top + rect.height * (0.15 + 0.08 * k);
      final x = rect.left + ((k * 0.37 + t * 0.02 * (k.isEven ? 1 : -1)) % 1.0) * rect.width;
      canvas.drawLine(Offset(x, y), Offset(x + rect.width * 0.08, y), shimmer);
    }
    // ripples where the waterfall lands, and two lazy ones
    for (final (cx, cy, speed) in [(L.waterfallX, rect.top + rect.height * 0.25, 0.6), (rect.left + rect.width * 0.25, rect.center.dy, 0.3),
      (rect.left + rect.width * 0.62, rect.center.dy + rect.height * 0.15, 0.25)]) {
      for (var k = 0; k < 3; k++) {
        final ph = ((t * speed + k / 3) % 1.0);
        canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: rect.width * 0.25 * ph, height: rect.height * 0.3 * ph),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4
              ..color = Colors.white.withValues(alpha: 0.7 * (1 - ph)));
      }
    }
    canvas.restore();
    // lily pads with glowing lotus
    for (var k = 0; k < 4; k++) {
      final p = Offset(rect.left + rect.width * (0.14 + k * 0.22), rect.center.dy + rect.height * (k.isEven ? 0.12 : -0.08))
          .translate(0, math.sin(t * 0.8 + k) * 2);
      final pr = L.pondH * 0.2;
      canvas.drawArc(Rect.fromCenter(center: p, width: pr * 2.4, height: pr * 1.1), 0.4, 2 * math.pi - 0.8, true,
          Paint()..color = hexColor(0x9ED9BC));
      if (k.isOdd) continue;
      drawFlower(canvas, p - Offset(0, pr * 0.3), pr * 0.75, hexColor(k == 0 ? 0xFF9EC8 : 0xE7B4FF),
          open: 0.75 + 0.25 * math.sin(t * 0.9 + k), glow: 0.8);
    }
  }

  // ---------------------------------------------------------------- foreground
  void _hills(Canvas canvas, Size s, {required bool back}) {
    final y = L.hillY + (back ? -s.height * 0.03 : s.height * 0.04);
    final path = Path()..moveTo(0, s.height);
    path.lineTo(0, y);
    for (var x = 0.0; x <= s.width; x += s.width / 24) {
      path.lineTo(x, y + math.sin(x / s.width * math.pi * (back ? 2.2 : 3.1) + (back ? 1.2 : 0)) * s.height * 0.025);
    }
    path
      ..lineTo(s.width, s.height)
      ..close();
    if (!back) {
      // the pond sits in front of the back hill and behind the front hill: cut a window for it
      path.fillType = PathFillType.evenOdd;
      path.addOval(Rect.fromCenter(center: L.pondC, width: L.pondW * 1.02, height: L.pondH * 1.12));
    }
    canvas.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, y), Offset(0, s.height),
              back ? [hexColor(0xCFEFDD), hexColor(0xF6D6E8)] : [hexColor(0xB7E6CC), hexColor(0xF3C6DE)]));
    if (back) return;
    for (final (x, yy, sz, ph, c) in scene.hillFlowers) {
      final px = x * s.width;
      final baseY = y + math.sin(x * math.pi * 3.1) * s.height * 0.025 + yy * s.height * 0.09 + s.height * 0.01;
      final inPond = ((px - L.pondC.dx) / (L.pondW / 2)) * ((px - L.pondC.dx) / (L.pondW / 2)) +
              ((baseY - L.pondC.dy) / (L.pondH / 2)) * ((baseY - L.pondC.dy) / (L.pondH / 2)) <
          1.3;
      if (inPond || baseY > s.height * 0.99) continue;
      final open = 0.55 + 0.45 * math.sin(t * 0.7 + ph);
      final r = math.min(s.width, s.height) * 0.022 * sz;
      final stem = Paint()
        ..color = hexColor(0x8FCFB0)
        ..strokeWidth = r * 0.18
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(px, baseY), Offset(px, baseY + r * 1.6), stem);
      drawFlower(canvas, Offset(px, baseY), r, hexColor(_flowerColors[(c * 7).floor() % 7]), open: open, glow: 0.6 * open, spin: ph);
    }
  }

  void _butterflies(Canvas canvas, Size s) {
    for (var k = 0; k < 2; k++) {
      Offset pos(double tt) => Offset(s.width * (0.5 + 0.38 * math.sin(tt * (0.18 + k * 0.05) + k * 3)),
          s.height * (0.5 + 0.18 * math.sin(2 * (tt * (0.18 + k * 0.05) + k * 3)) + k * 0.08));
      final p = pos(t), q = pos(t + 0.05);
      drawButterfly(canvas, p, math.min(s.width, s.height) * 0.028, math.atan2(q.dy - p.dy, q.dx - p.dx),
          math.sin(t * 9 + k).abs(), hexColor(k == 0 ? 0xFFB8DE : 0xBDEBFF), hexColor(k == 0 ? 0xC9B8FF : 0xFFC9E6));
    }
  }

  void _fireflies(Canvas canvas, Size s) {
    final paint = Paint()..blendMode = BlendMode.plus;
    for (final (x, y, ph, sp) in scene.flies) {
      final p = Offset((x + math.sin(t * 0.1 * sp + ph) * 0.04) * s.width, (y + math.cos(t * 0.13 * sp + ph) * 0.03) * s.height);
      final tw = math.pow(0.5 + 0.5 * math.sin(t * 1.7 * sp + ph), 3).toDouble();
      paint.color = hexColor(ph > 3 ? 0xFFF4C2 : 0xFFD1EC).withValues(alpha: 0.25 + 0.75 * tw);
      if (sp > 1.3) {
        drawStar(canvas, p, 6 * tw + 2, paint, angle: t * 0.3);
      } else {
        canvas.drawCircle(p, 1.6 + 1.6 * tw, paint);
      }
    }
  }

  void _petals(Canvas canvas, Size s, double bob) {
    final crown = L.treePos + Offset(0, bob - L.islandW * 0.31);
    for (final (x, ph, sp, rot, c) in scene.petals) {
      final life = (t * 0.05 * sp + ph) % 1.0;
      final fromTree = c < 0.4;
      final start = fromTree ? crown + Offset((x - 0.5) * L.islandW * 0.3, 0) : Offset(x * s.width * 1.2 - s.width * 0.1, -20);
      final p = start + Offset(life * s.width * 0.25 + math.sin(life * 9 + rot) * 18, life * s.height * (fromTree ? 0.8 : 1.05));
      if (p.dy > s.height) continue;
      drawPetal(canvas, p, 7 + 4 * sp, rot + t * 0.8 * sp, hexColor(c > 0.7 ? 0xFFB3D6 : 0xFF8FC2),
          flip: math.cos(t * 2 * sp + rot) >= 0 ? 1 : -1);
    }
  }

  @override
  bool shouldRepaint(covariant GardenPainter old) => old.frozenAt != frozenAt;
}
