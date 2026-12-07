import 'dart:math';

import 'package:flutter/material.dart';

import 'bloom_planet.dart';
import 'fx3d.dart';
import 'package:neuroscan/theme.dart';

/// Fond d'espace animé : dégradé violet, étoiles qui scintillent,
/// étoiles filantes, et cœurs qui jaillissent là où on touche l'écran.
class SpaceBackground extends StatefulWidget {
  const SpaceBackground({super.key, required this.child});
  final Widget child;

  @override
  State<SpaceBackground> createState() => _SpaceBackgroundState();
}

class _SpaceBackgroundState extends State<SpaceBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(vsync: this, duration: const Duration(seconds: 30))..repeat();
  final List<_Burst> _bursts = [];

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  void _tap(TapDownDetails d) {
    setState(() => _bursts.add(_Burst(d.localPosition, _t.value)));
    if (_bursts.length > 6) _bursts.removeAt(0);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: _tap,
      child: Stack(children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.2),
                radius: 1.2,
                colors: [Color(0xFF3A1650), Color(0xFF1A0A2C), Color(0xFF0B0516)],
              ),
            ),
            child: CustomPaint(painter: _SkyPainter(_t, _bursts)),
          ),
        ),
        widget.child,
      ]),
    );
  }
}

class _Burst {
  _Burst(this.pos, this.start);
  final Offset pos;
  final double start;
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.t, this.bursts) : super(repaint: t);
  final Animation<double> t;
  final List<_Burst> bursts;
  static final _r = Random(5);
  static final _stars = List.generate(220, (_) => [_r.nextDouble(), _r.nextDouble(), 0.4 + _r.nextDouble() * 1.8, _r.nextDouble() * 6.28]);

  @override
  void paint(Canvas canvas, Size s) {
    final sec = t.value * 30;
    final p = Paint();
    for (final st in _stars) {
      final a = 0.35 + 0.65 * (0.5 + 0.5 * sin(sec * 2.2 + st[3]));
      p.color = (st[3] > 5 ? const Color(0xFFFFC8E6) : Colors.white).withOpacity(a);
      canvas.drawCircle(Offset(st[0] * s.width, st[1] * s.height), st[2], p);
    }
    // étoiles filantes toutes les ~6 s
    for (final off in [0.0, 3.1]) {
      final k = ((sec + off) % 6.2) / 0.9;
      if (k < 1) {
        final start = Offset(s.width * (0.1 + 0.5 * ((sec + off) ~/ 6.2 % 3) / 3), s.height * 0.12);
        final head = start + Offset(s.width * 0.35, s.height * 0.18) * k;
        final tail = head - Offset(s.width * 0.08, s.height * 0.04);
        canvas.drawLine(tail, head, Paint()
          ..shader = LinearGradient(colors: [Colors.white.withOpacity(0), Colors.white.withOpacity(0.9 * (1 - k))]).createShader(Rect.fromPoints(tail, head))
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round);
      }
    }
    // cœurs aux endroits touchés
    for (final b in bursts) {
      var age = (t.value - b.start) * 30;
      if (age < 0) age += 30;
      if (age > 1.4) continue;
      for (var i = 0; i < 9; i++) {
        final a = i / 9 * 2 * pi;
        final pos = b.pos + Offset(cos(a), sin(a) - 0.6 * age) * (24 + 70 * age);
        _heart(canvas, pos, 7 + 4 * sin(i.toDouble()), const Color(0xFFFF6FA8).withOpacity((1 - age / 1.4).clamp(0, 1)));
      }
    }
  }

  static void _heart(Canvas c, Offset o, double r, Color col) {
    final path = Path()
      ..moveTo(o.dx, o.dy + r * 0.9)
      ..cubicTo(o.dx - r * 1.6, o.dy - r * 0.2, o.dx - r * 0.6, o.dy - r * 1.3, o.dx, o.dy - r * 0.4)
      ..cubicTo(o.dx + r * 0.6, o.dy - r * 1.3, o.dx + r * 1.6, o.dy - r * 0.2, o.dx, o.dy + r * 0.9)
      ..close();
    c.drawPath(path, Paint()..color = col);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

/// Une planète qui flotte, tourne et brille ; grossit au survol/appui.
class FloatingPlanet extends StatefulWidget {
  const FloatingPlanet({
    super.key, required this.image, required this.size, required this.glow,
    this.spinSeconds = 20, this.floatPhase = 0, this.onTap, this.label, this.sublabel, this.badge, this.bloom,
  });
  /// Si donné : planète fleurie dessinée en direct (style Pinky Promise) au lieu de l'image.
  final BloomPalette? bloom;
  /// Petite pastille 3D (ex. « 1 » = nouvelle notification).
  final String? badge;
  final String image;
  final double size;
  final Color glow;
  final double spinSeconds;
  final double floatPhase;
  final VoidCallback? onTap;
  final String? label;
  final String? sublabel;

  @override
  State<FloatingPlanet> createState() => _FloatingPlanetState();
}

class _FloatingPlanetState extends State<FloatingPlanet> with TickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(vsync: this, duration: Duration(milliseconds: (widget.spinSeconds * 1000).round()))..repeat();
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  bool _hover = false, _down = false;

  @override
  void dispose() {
    _spin.dispose();
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = _down ? 0.92 : (_hover ? 1.1 : 1.0);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) {
          setState(() => _down = false);
          widget.onTap?.call();
        },
        child: AnimatedBuilder(
          animation: _float,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, sin(_float.value * 2 * pi + widget.floatPhase) * 10),
            child: child,
          ),
          child: AnimatedScale(
            scale: scale,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Stack(clipBehavior: Clip.none, children: [
                // ombre portée sous la planète (relief)
                Positioned(
                  left: widget.size * 0.14,
                  right: widget.size * 0.14,
                  bottom: -widget.size * 0.07,
                  height: widget.size * 0.12,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(widget.size),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.45), blurRadius: 18)],
                    ),
                  ),
                ),
                Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                    BoxShadow(color: widget.glow.withOpacity(_hover ? 0.85 : 0.55), blurRadius: _hover ? 70 : 45, spreadRadius: _hover ? 10 : 4),
                  ]),
                  child: widget.bloom != null
                      // la planète peinte remplit ~60 % de son carré : 1,5 × → même taille de corps que les autres
                      ? OverflowBox(
                          maxWidth: widget.size * 1.5,
                          maxHeight: widget.size * 1.5,
                          child: BloomPlanet(palette: widget.bloom!, size: widget.size * 1.5, turnSeconds: widget.spinSeconds),
                        )
                      : RotationTransition(turns: _spin, child: Image.asset(widget.image, fit: BoxFit.contain)),
                ),
                if (widget.badge != null)
                  Positioned(
                    right: widget.size * 0.04,
                    top: widget.size * 0.04,
                    child: AnimatedBuilder(
                      animation: _float,
                      builder: (_, child) => Transform.scale(scale: 1 + 0.12 * sin(_float.value * 4 * pi), child: child),
                      child: Orb(color: NsColors.pink, size: 40, child: Text(widget.badge!)),
                    ),
                  ),
              ]),
              if (widget.label != null) ...[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color.lerp(Colors.white, widget.glow, 0.22)!]),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: [
                      BoxShadow(color: widget.glow.withOpacity(0.55), blurRadius: 18, offset: const Offset(0, 8)),
                      BoxShadow(color: darken(widget.glow, 0.3), offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Column(children: [
                    Text(widget.label!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: NsColors.ink)),
                    if (widget.sublabel != null)
                      Text(widget.sublabel!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: NsColors.sub)),
                  ]),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
