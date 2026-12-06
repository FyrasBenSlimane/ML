import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// RYMA'S PART — the Pinky Promise planet, drawn live (not an image):
/// a pastel moon with painted clouds, covered in flower meadows that open and close,
/// promise ribbons swirling around it, twinkling glitter and three butterflies.
/// If the device asks for reduced motion, a single still frame is shown.
class PinkyPlanet extends StatefulWidget {
  const PinkyPlanet({super.key, this.size = 320, this.turnSeconds = 48});

  /// Side of the painted square (the planet fills ~60%; the rest = ribbons, butterflies, glitter).
  final double size;

  /// Seconds for one full turn of the planet.
  final double turnSeconds;

  @override
  State<PinkyPlanet> createState() => _PinkyPlanetState();
}

class _PinkyPlanetState extends State<PinkyPlanet> with SingleTickerProviderStateMixin {
  static const _loop = 240.0; // seconds before the clock loops back to zero
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(seconds: 240));
  final _scene = _Scene(15); // 15 = the paper's 15 neurons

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
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(
          painter: _PlanetPainter(_scene, _clock, still ? 4.0 : null, _loop, widget.turnSeconds),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- tiny 3D geometry

class _V {
  const _V(this.x, this.y, this.z);
  final double x, y, z;

  _V operator +(_V o) => _V(x + o.x, y + o.y, z + o.z);
  _V operator *(double k) => _V(x * k, y * k, z * k);
  double dot(_V o) => x * o.x + y * o.y + z * o.z;
  _V norm() {
    final l = math.sqrt(dot(this));
    return _V(x / l, y / l, z / l);
  }

  /// Rotate around the vertical axis (a), then tilt around the horizontal axis (b).
  _V spin(double a, double b) {
    final ca = math.cos(a), sa = math.sin(a);
    final x1 = x * ca + z * sa, z1 = -x * sa + z * ca;
    final cb = math.cos(b), sb = math.sin(b);
    return _V(x1, y * cb - z1 * sb, y * sb + z1 * cb);
  }

  /// Rotate in the screen plane (around the viewing axis).
  _V roll(double c) => _V(x * math.cos(c) - y * math.sin(c), x * math.sin(c) + y * math.cos(c), z);
}

const _light = _V(-0.45, 0.6, 0.66);

Color _hex(int v) => Color(0xFF000000 | v);

/// Plum-tinted shadow (never grey) when k < 1, lightened towards white when k > 1.
Color _shade(Color c, double k) =>
    k < 1 ? Color.lerp(_hex(0x6A3A84), c, k.clamp(0.0, 1.0))! : Color.lerp(c, Colors.white, (k - 1).clamp(0.0, 1.0))!;

double _smooth(double x) => x * x * (3 - 2 * x);

// ---------------------------------------------------------------- the scene (drawn once, deterministic)

class _Flower {
  _Flower(this.p, this.size, this.color, this.period, this.phase, this.twist, {this.star = false});
  final _V p;
  final double size, period, phase, twist;
  final Color color;
  final bool star; // tiny white-and-gold star blossom
}

class _Dot {
  _Dot(this.p, this.size, this.color, this.speed, this.phase);
  final _V p;
  final double size, speed, phase;
  final Color color;
}

class _Ribbon {
  _Ribbon(this.radius, this.incline, this.roll, this.start, this.span, this.speed, this.width);
  final double radius, incline, roll, start, span, speed, width;
}

class _Butterfly {
  _Butterfly(this.radius, this.height, this.incline, this.speed, this.phase, this.a, this.b);
  final double radius, height, incline, speed, phase;
  final Color a, b;
}

class _Scene {
  _Scene(int seed) {
    final r = math.Random(seed);
    _V onSphere() {
      final z = r.nextDouble() * 2 - 1, t = r.nextDouble() * 2 * math.pi, s = math.sqrt(1 - z * z);
      return _V(s * math.cos(t), z, s * math.sin(t));
    }

    double gauss() => (r.nextDouble() + r.nextDouble() + r.nextDouble() - 1.5) * 0.8;

    // the moon's painted clouds ("Rainbow Moon" style)
    const cloud = [0xFFB3D4, 0xFFCFA3, 0xB9A3FF, 0xA9CCFF, 0xFFFFFF, 0xF0B5FF];
    for (var i = 0; i < 60; i++) {
      clouds.add(_Dot(onSphere(), 0.3 + r.nextDouble() * 0.35, _hex(cloud[r.nextInt(cloud.length)]), 0, 0));
    }
    // flower meadows: "continents" where the flowers grow close together
    const pal = [0xFF8FC2, 0xFF6FAE, 0xFFB3D6, 0xE7B4FF, 0xFFC2E0, 0xFFBE9C, 0xA8E6CF, 0xC9B8FF];
    const weight = [3.0, 2.0, 2.2, 2.0, 1.5, 1.0, 0.9, 1.2];
    final total = weight.reduce((a, b) => a + b);
    Color pick() {
      var u = r.nextDouble() * total;
      for (var i = 0; i < pal.length; i++) {
        u -= weight[i];
        if (u <= 0) return _hex(pal[i]);
      }
      return _hex(pal.first);
    }

    final islands = List.generate(14, (i) {
      // evenly spread centres (Fibonacci spiral): flowers on every side
      final y = 1 - 2 * (i + 0.5) / 14, rad = math.sqrt(1 - y * y), th = math.pi * (1 + math.sqrt(5)) * i;
      return _V(rad * math.cos(th), y, rad * math.sin(th));
    });
    for (var i = 0; i < 175; i++) {
      final c = islands[i % islands.length];
      final p = (c + _V(gauss(), gauss(), gauss()) * 0.75).norm();
      flowers.add(_Flower(p, 0.15 + r.nextDouble() * 0.07, pick(), 5 + r.nextDouble() * 6, r.nextDouble() * 2 * math.pi,
          r.nextDouble() * 2 * math.pi));
    }
    for (var i = 0; i < 70; i++) {
      final c = islands[r.nextInt(islands.length)];
      final p = (c + _V(gauss(), gauss(), gauss()) * 0.9).norm();
      flowers.add(_Flower(p, 0.06 + r.nextDouble() * 0.03, _hex(const [0xFFFFFF, 0xFFF3D6, 0xFFE3F1][r.nextInt(3)]),
          4 + r.nextDouble() * 4, r.nextDouble() * 2 * math.pi, r.nextDouble() * 2 * math.pi, star: true));
    }
    // glitter stuck to the surface (it turns with the planet)
    const glint = [0xFFFFFF, 0xFFF4C2, 0xFFD1EC, 0xCFF6FF, 0xE9D6FF];
    for (var i = 0; i < 150; i++) {
      surfaceGlitter.add(_Dot(onSphere() * 1.03, 0.6 + r.nextDouble() * 1.6, _hex(glint[r.nextInt(glint.length)]),
          1.5 + r.nextDouble() * 3, r.nextDouble() * 2 * math.pi));
    }
    // free fairy dust around the planet: (angle, distance, speed) stored in p
    for (var i = 0; i < 90; i++) {
      dust.add(_Dot(_V(r.nextDouble() * 2 * math.pi, 1.12 + r.nextDouble() * 0.62, (r.nextDouble() - 0.5) * 0.25),
          0.6 + r.nextDouble() * 1.8, _hex(glint[r.nextInt(glint.length)]), 1 + r.nextDouble() * 2.5, r.nextDouble() * 2 * math.pi));
    }
    ribbons
      ..add(_Ribbon(1.34, 1.15, -0.35, 0.0, 0.62, 0.11, 0.05))
      ..add(_Ribbon(1.48, 1.3, 0.55, 2.4, 0.48, -0.08, 0.04))
      ..add(_Ribbon(1.22, 0.9, 0.1, 4.1, 0.38, 0.14, 0.032));
    butterflies
      ..add(_Butterfly(1.45, 0.25, 0.45, 0.32, 0.0, _hex(0xFFB8DE), _hex(0xC9B8FF)))
      ..add(_Butterfly(1.6, -0.2, 0.7, -0.26, 2.1, _hex(0xBDEBFF), _hex(0xFFC9E6)))
      ..add(_Butterfly(1.35, 0.05, 0.25, 0.4, 4.2, _hex(0xFFE3A3), _hex(0xFFB0D0)));
  }

  final clouds = <_Dot>[];
  final flowers = <_Flower>[];
  final surfaceGlitter = <_Dot>[];
  final dust = <_Dot>[];
  final ribbons = <_Ribbon>[];
  final butterflies = <_Butterfly>[];
}

// ---------------------------------------------------------------- the painter

class _PlanetPainter extends CustomPainter {
  _PlanetPainter(this.scene, this.clock, this.frozenAt, this.loop, this.turnSeconds) : super(repaint: clock);
  final _Scene scene;
  final Animation<double> clock;
  final double? frozenAt;
  final double loop, turnSeconds;

  static const _tilt = 0.38; // tilt of the rotation axis

  late double t, R, k;
  late Offset c;

  Offset _screen(_V p) => c + Offset(p.x * R, -p.y * R);

  @override
  void paint(Canvas canvas, Size size) {
    t = frozenAt ?? clock.value * loop;
    c = size.center(Offset.zero);
    R = size.shortestSide * 0.30;
    k = size.shortestSide / 320; // scale for thin strokes
    final spin = 2 * math.pi * t / turnSeconds;

    _aura(canvas);
    final ribbonFront = <VoidCallback>[];
    final butterflyFront = <VoidCallback>[];
    for (final rb in scene.ribbons) {
      _ribbon(canvas, rb, back: true);
      ribbonFront.add(() => _ribbon(canvas, rb, back: false));
    }
    _dust(canvas, back: true);
    for (final b in scene.butterflies) {
      if (!_butterfly(canvas, b, back: true)) butterflyFront.add(() => _butterfly(canvas, b, back: false));
    }

    _moon(canvas, spin);
    _flowers(canvas, spin);
    _surfaceGlitter(canvas, spin);
    _rim(canvas);

    for (final f in ribbonFront) {
      f();
    }
    _dust(canvas, back: false);
    for (final f in butterflyFront) {
      f();
    }
    _bigSparkles(canvas);
  }

  // halo + light rays behind the planet
  void _aura(Canvas canvas) {
    canvas.drawCircle(
      c,
      R * 1.75,
      Paint()
        ..shader = ui.Gradient.radial(c, R * 1.75, [
          _hex(0xFFB3DD).withValues(alpha: 0.42),
          _hex(0xC9B8FF).withValues(alpha: 0.22),
          _hex(0xC9B8FF).withValues(alpha: 0),
        ], [0.45, 0.7, 1]),
    );
    final ray = Paint()..blendMode = BlendMode.plus;
    for (var i = 0; i < 14; i++) {
      final a = i * 2 * math.pi / 14 + t * 0.03 + (i.isEven ? 0.1 : 0);
      final len = R * (1.55 + 0.45 * math.sin(i * 1.7 + t * 0.4));
      final dir = Offset(math.cos(a), math.sin(a)), side = Offset(-dir.dy, dir.dx) * R * 0.035;
      ray.shader = ui.Gradient.linear(c + dir * R * 0.9, c + dir * len,
          [Colors.white.withValues(alpha: 0.16), Colors.white.withValues(alpha: 0)]);
      canvas.drawPath(
          Path()
            ..moveTo(c.dx + dir.dx * R * 0.9 + side.dx, c.dy + dir.dy * R * 0.9 + side.dy)
            ..lineTo(c.dx + dir.dx * len, c.dy + dir.dy * len)
            ..lineTo(c.dx + dir.dx * R * 0.9 - side.dx, c.dy + dir.dy * R * 0.9 - side.dy)
            ..close(),
          ray);
    }
  }

  // the pastel moon and its painted clouds
  void _moon(Canvas canvas, double spin) {
    final hi = c + Offset(-R * 0.35, -R * 0.4);
    canvas.drawCircle(
      c,
      R,
      Paint()
        ..shader = ui.Gradient.radial(hi, R * 1.5,
            [_hex(0xFFF6FB), _hex(0xF1DDFF), _hex(0xC7B2F4), _hex(0x9C86E0)], [0, 0.35, 0.75, 1]),
    );
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: R)));
    final blur = Paint()..maskFilter = MaskFilter.blur(BlurStyle.normal, R * 0.045);
    for (final cl in scene.clouds) {
      final p = cl.p.spin(spin, _tilt);
      if (p.z < -0.05) continue;
      final s = _screen(p), rr = cl.size * R * 0.55;
      canvas.save();
      canvas.translate(s.dx, s.dy);
      canvas.rotate(math.atan2(-p.y, p.x));
      canvas.scale(math.max(p.z, 0.15), 1);
      blur.color = cl.color.withValues(alpha: 0.85 * (0.4 + 0.6 * p.z.clamp(0.0, 1.0)));
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: rr * 2, height: rr * 1.4), blur);
      canvas.restore();
    }
    canvas.restore();
  }

  // flowers, back to front; each opens and closes on its own rhythm
  void _flowers(Canvas canvas, double spin) {
    final items = <(_V, _Flower)>[];
    for (final f in scene.flowers) {
      final p = f.p.spin(spin, _tilt);
      if (p.z > -0.18) items.add((p, f));
    }
    items.sort((a, b) => a.$1.z.compareTo(b.$1.z));
    final petal = Paint();
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8 * k;
    for (final (p, f) in items) {
      var o = 0.5 + 0.5 * math.sin(2 * math.pi * t / f.period + f.phase);
      o = 0.18 + 0.82 * _smooth(o); // never fully closed: a bud
      final lit = (0.62 + 0.6 * math.max(0.0, p.dot(_light))) * (0.7 + 0.3 * math.max(p.z, 0)) * (0.85 + 0.15 * o);
      final rf = f.size * R;
      final len = rf * (0.38 + 0.62 * o), wid = len * (0.5 + 0.28 * o);
      final s = _screen(p * (f.star ? 1.05 : 1.0));
      canvas.save();
      canvas.translate(s.dx, s.dy);
      canvas.rotate(math.atan2(-p.y, p.x));
      canvas.scale(0.3 + 0.7 * math.max(p.z, 0), 1);
      const petals = 5;
      petal.shader = ui.Gradient.radial(Offset.zero, len, [
        _shade(f.color, lit * 0.55),
        _shade(f.color, lit),
        _shade(f.color, lit + 0.38),
      ], [0, 0.55, 1]);
      edge.color = _shade(f.color, lit + 0.5).withValues(alpha: 0.7);
      for (var i = 0; i < petals; i++) {
        canvas.save();
        canvas.rotate(f.twist + i * 2 * math.pi / petals + (1 - o) * 0.6);
        final path = Path()
          ..moveTo(0, 0)
          ..cubicTo(wid * 0.95, len * 0.22, wid * 0.75, len * 0.98, 0, len)
          ..cubicTo(-wid * 0.75, len * 0.98, -wid * 0.95, len * 0.22, 0, 0);
        canvas.drawPath(path, petal);
        canvas.drawPath(path, edge);
        canvas.restore();
      }
      // golden heart that shows as the flower opens
      final heart = rf * (0.08 + 0.1 * o);
      canvas.drawCircle(Offset.zero, heart,
          Paint()..shader = ui.Gradient.radial(Offset(-heart * 0.3, -heart * 0.3), heart * 1.3, [_hex(0xFFF8D6), _hex(0xFFC857)]));
      canvas.restore();
    }
  }

  // glitter on the planet: it lights up and fades
  void _surfaceGlitter(Canvas canvas, double spin) {
    final paint = Paint()..blendMode = BlendMode.plus;
    for (final g in scene.surfaceGlitter) {
      final p = g.p.spin(spin, _tilt);
      if (p.z < 0.08) continue;
      final tw = math.pow(math.max(0.0, math.sin(t * g.speed + g.phase)), 6).toDouble();
      if (tw < 0.02) continue;
      final s = _screen(p);
      paint.color = g.color.withValues(alpha: tw);
      if (g.size > 1.7) {
        _star(canvas, s, g.size * 4.2 * k * tw, paint, t * 0.5 + g.phase);
      } else {
        canvas.drawCircle(s, g.size * k * (0.6 + 0.6 * tw), paint);
      }
    }
  }

  // coloured rim of light all around (fairy backlight)
  void _rim(Canvas canvas) {
    final rect = Rect.fromCircle(center: c, radius: R);
    canvas.drawCircle(
      c,
      R * 0.985,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = R * 0.07
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, R * 0.05)
        ..shader = SweepGradient(
          transform: GradientRotation(t * 0.25),
          colors: [_hex(0xFFB3DD), _hex(0xBDEFFF), _hex(0xE0C2FF), _hex(0xFFE3A3), _hex(0xFFB3DD)],
        ).createShader(rect)
        ..color = Colors.white.withValues(alpha: 0.7),
    );
    canvas.drawCircle(
        c,
        R * 1.01,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4 * k
          ..color = Colors.white.withValues(alpha: 0.55));
  }

  // cream promise ribbons swirling in front of / behind the planet, with curled tips
  void _ribbon(Canvas canvas, _Ribbon rb, {required bool back}) {
    const n = 70;
    final pts = <Offset>[], zs = <double>[], twist = <double>[];
    for (var i = 0; i <= n; i++) {
      final s = i / n;
      final a = rb.start + t * rb.speed + s * rb.span * 2 * math.pi;
      final local = _V(rb.radius * math.cos(a), 0.16 * math.sin(2 * a + t * 0.6), rb.radius * math.sin(a));
      final p = local.spin(0, rb.incline - math.pi / 2).roll(rb.roll);
      pts.add(_screen(p));
      zs.add(p.z);
      twist.add(math.cos(3 * a + t * 0.9).abs());
    }
    Offset nrm(int j) {
      final d = pts[math.min(j + 1, n)] - pts[math.max(j - 1, 0)];
      final l = d.distance == 0 ? 1.0 : d.distance;
      return Offset(-d.dy / l, d.dx / l);
    }

    double w(int j) => rb.width * R * math.pow(math.sin(math.pi * j / n), 0.7) * (0.3 + 0.7 * twist[j]);
    // contiguous pieces on the requested side (in front of or behind the planet)
    var j = 0;
    while (j < n) {
      if ((zs[j] > 0) == back) {
        j++;
        continue;
      }
      final from = j;
      while (j < n && (zs[j] > 0) != back) {
        j++;
      }
      final to = math.min(j, n);
      final outline = Path(), spine = Path();
      for (var i = from; i <= to; i++) {
        final q = pts[i] + nrm(i) * w(i);
        i == from ? outline.moveTo(q.dx, q.dy) : outline.lineTo(q.dx, q.dy);
        final m = pts[i] + nrm(i) * w(i) * 0.35;
        i == from ? spine.moveTo(m.dx, m.dy) : spine.lineTo(m.dx, m.dy);
      }
      for (var i = to; i >= from; i--) {
        final q = pts[i] - nrm(i) * w(i);
        outline.lineTo(q.dx, q.dy);
      }
      outline.close();
      final a = back ? 0.7 : 1.0;
      canvas.drawPath(
          outline,
          Paint()
            ..color = _hex(0xFFB3DD).withValues(alpha: 0.5 * a)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * k));
      canvas.drawPath(outline, Paint()..color = _hex(0xFFF4E8).withValues(alpha: 0.92 * a));
      canvas.drawPath(
          spine,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6 * k
            ..color = Colors.white.withValues(alpha: 0.9 * a));
      canvas.drawPath(
          outline,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.9 * k
            ..color = _hex(0xF2B8D4).withValues(alpha: 0.9 * a));
    }
    // little curls at the ribbon tips
    for (final end in [0, n]) {
      final front = zs[end] > 0;
      if (front == back) continue;
      final dir = end == 0 ? pts[0] - pts[3] : pts[n] - pts[n - 3];
      final l = dir.distance == 0 ? 1.0 : dir.distance;
      final u = dir / l, rc = R * 0.11;
      final centre = pts[end] + u * rc;
      final start = math.atan2(-u.dy, -u.dx);
      final path = Path()..moveTo(pts[end].dx, pts[end].dy);
      for (var i = 1; i <= 40; i++) {
        final q = i / 40;
        final rr = rc * (1 - q * 0.8), a = start + (end == 0 ? -1 : 1) * q * 2 * math.pi * 1.3;
        path.lineTo(centre.dx + rr * math.cos(a), centre.dy + rr * math.sin(a));
      }
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 2.2 * k
            ..color = _hex(0xFFF6EA).withValues(alpha: back ? 0.7 : 0.95));
    }
  }

  // fairy dust slowly orbiting and twinkling
  void _dust(Canvas canvas, {required bool back}) {
    final paint = Paint()..blendMode = BlendMode.plus;
    for (final d in scene.dust) {
      final a = d.p.x + t * d.p.z;
      final z = math.sin(a);
      if ((z < 0) != back) continue;
      final pos = c + Offset(math.cos(a) * d.p.y * R, math.sin(a) * d.p.y * R * 0.42 + math.sin(t * 0.7 + d.phase) * R * 0.06);
      if (back && (pos - c).distance < R) continue; // hidden behind the planet
      final tw = 0.25 + 0.75 * math.pow(0.5 + 0.5 * math.sin(t * d.speed + d.phase), 4).toDouble();
      paint.color = d.color.withValues(alpha: tw * (back ? 0.6 : 1));
      if (d.size > 2.1) {
        _star(canvas, pos, d.size * 3.5 * k * tw, paint, d.phase);
      } else {
        canvas.drawCircle(pos, d.size * k, paint);
      }
    }
  }

  _V _butterflyPos(_Butterfly b, double time) {
    final a = b.phase + time * b.speed;
    return _V(b.radius * math.cos(a), b.height + 0.18 * math.sin(2 * a + b.phase), b.radius * math.sin(a))
        .spin(0, b.incline * 0.35)
        .roll(b.incline * 0.3);
  }

  /// Draws the butterfly if it is on the requested side; returns true if drawn.
  bool _butterfly(Canvas canvas, _Butterfly b, {required bool back}) {
    final p = _butterflyPos(b, t);
    if ((p.z < 0) != back) return false;
    final depth = 0.8 + 0.2 * p.z; // a little smaller when it passes behind
    // glitter trail
    final trail = Paint()..blendMode = BlendMode.plus;
    for (var i = 1; i <= 12; i++) {
      final q = _screen(_butterflyPos(b, t - i * 0.07));
      trail.color = _hex(const [0xFFFFFF, 0xFFF4C2, 0xFFD1EC, 0xCFF6FF][i % 4]).withValues(alpha: (1 - i / 13) * 0.9);
      canvas.drawCircle(q + Offset(math.sin(i * 2.3) * 2 * k, math.cos(i * 1.7) * 2 * k), (2.6 - i * 0.17) * k, trail);
    }
    final s = _screen(p), ahead = _screen(_butterflyPos(b, t + 0.05));
    final heading = math.atan2(ahead.dy - s.dy, ahead.dx - s.dx);
    final flap = 0.45 + 0.55 * math.sin(t * 10 + b.phase).abs();
    final w = R * 0.16 * depth;
    canvas.save();
    canvas.translate(s.dx, s.dy);
    canvas.rotate(heading + math.pi / 2);
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.scale(side * flap, 1);
      final up = Path()
        ..moveTo(0, 0)
        ..cubicTo(w * 0.3, -w * 1.05, w * 1.15, -w * 1.0, w * 0.95, -w * 0.25)
        ..cubicTo(w * 0.85, w * 0.05, w * 0.3, w * 0.05, 0, 0);
      final lo = Path()
        ..moveTo(0, 0)
        ..cubicTo(w * 0.55, w * 0.1, w * 0.85, w * 0.55, w * 0.45, w * 0.75)
        ..cubicTo(w * 0.2, w * 0.85, w * 0.05, w * 0.4, 0, 0);
      canvas.drawPath(
          up,
          Paint()
            ..shader = ui.Gradient.linear(Offset.zero, Offset(w, -w), [b.a, Color.lerp(b.a, Colors.white, 0.65)!]));
      canvas.drawPath(lo, Paint()..color = b.b);
      canvas.drawCircle(Offset(w * 0.62, -w * 0.5), w * 0.09, Paint()..color = Colors.white);
      canvas.restore();
    }
    final body = Paint()..color = _hex(0xA77BB5);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, w * 0.15), width: w * 0.1, height: w * 0.6), Radius.circular(w)), body);
    canvas.restore();
    return true;
  }

  // big 4-point stars (as on the "Rainbow Moon") that pop in and fade out
  void _bigSparkles(Canvas canvas) {
    const slots = 3, life = 3.2;
    for (var i = 0; i < slots; i++) {
      final u = (t + i * life / slots) / life;
      final cycle = u.floor(), f = u - cycle;
      final r = math.Random(cycle * 31 + i * 7);
      final a = r.nextDouble() * 2 * math.pi, d = R * (0.55 + r.nextDouble() * 0.75);
      final pos = c + Offset(math.cos(a) * d, math.sin(a) * d);
      final env = math.sin(math.pi * f);
      final sz = R * (0.14 + r.nextDouble() * 0.16) * env;
      if (sz < 1) continue;
      _star(
          canvas,
          pos,
          sz * 1.4,
          Paint()
            ..color = _hex(0xFFD1EC).withValues(alpha: 0.6 * env)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, sz * 0.25),
          f * 0.6);
      _star(canvas, pos, sz, Paint()..color = Colors.white.withValues(alpha: env), f * 0.6);
    }
  }

  /// Thin 4-point star (curved edges).
  void _star(Canvas canvas, Offset p, double s, Paint paint, double angle) {
    if (s <= 0.2) return;
    final q = s * 0.16;
    canvas.save();
    canvas.translate(p.dx, p.dy);
    canvas.rotate(angle * 0.3);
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

  @override
  bool shouldRepaint(covariant _PlanetPainter old) => old.frozenAt != frozenAt || old.turnSeconds != turnSeconds;
}
