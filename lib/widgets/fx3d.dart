import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Effets 3D « argile / brillant » de Fulla (mêmes couleurs, juste du relief).

Color lighten(Color c, double k) => Color.lerp(c, Colors.white, k)!;
Color darken(Color c, double k) => Color.lerp(c, Colors.black, k)!;

/// Carte en relief : dégradé, ombre colorée douce, liseré clair en haut.
/// Au survol, elle se soulève doucement (ombre plus large).
class ClayCard extends StatefulWidget {
  const ClayCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 28,
    this.top = Colors.white,
    this.bottom = const Color(0xFFFBE9F3),
    this.shadow = const Color(0xFF78285F),
    this.borderColor,
    this.width,
    this.lift = true,
  });
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final Color top, bottom, shadow;
  final Color? borderColor;
  final double? width;
  final bool lift;

  @override
  State<ClayCard> createState() => _ClayCardState();
}

class _ClayCardState extends State<ClayCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final r = BorderRadius.circular(w.radius);
    final up = _hover && w.lift;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        width: w.width,
        transform: Matrix4.translationValues(0, up ? -5 : 0, 0),
        decoration: BoxDecoration(
          borderRadius: r,
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [w.top, w.bottom]),
          border: Border.all(color: w.borderColor ?? Colors.white.withOpacity(0.9), width: w.borderColor == null ? 1.5 : 2),
          boxShadow: [
            BoxShadow(color: w.shadow.withOpacity(up ? 0.24 : 0.16), blurRadius: up ? 42 : 30, offset: Offset(0, up ? 26 : 18)),
            BoxShadow(color: w.shadow.withOpacity(0.10), blurRadius: 6, offset: const Offset(0, 4)),
          ],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: r,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, 0.03, 0.94, 1],
            colors: [Colors.white.withOpacity(0.9), Colors.white.withOpacity(0), Colors.transparent, darken(w.bottom, 0.2).withOpacity(0.35)],
          ),
        ),
        child: ClipRRect(
          borderRadius: r,
          child: Stack(children: [
            // reflet doux en haut à gauche
            Positioned(
              left: -40,
              top: -60,
              child: IgnorePointer(
                child: Container(
                  width: 260,
                  height: 140,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [Colors.white.withOpacity(0.35), Colors.white.withOpacity(0)]),
                  ),
                ),
              ),
            ),
            Padding(padding: w.padding, child: w.child),
          ]),
        ),
      ),
    );
  }
}

/// Bouton 3D bombé : tranche foncée, reflet brillant, ombre colorée, s'enfonce au clic.
class Pill3D extends StatefulWidget {
  const Pill3D({
    super.key,
    required this.child,
    required this.onTap,
    this.color = const Color(0xFFE2457F),
    this.height = 56,
    this.width,
    this.radius,
    this.padding = const EdgeInsets.symmetric(horizontal: 26),
  });
  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final double height;
  final double? width;
  final double? radius;
  final EdgeInsets padding;

  @override
  State<Pill3D> createState() => _Pill3DState();
}

class _Pill3DState extends State<Pill3D> with SingleTickerProviderStateMixin {
  bool _down = false;
  late final AnimationController _shine = AnimationController(vsync: this, duration: Duration(milliseconds: 3800 + Random().nextInt(1600)))..repeat();

  @override
  void dispose() {
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.onTap == null ? Color.lerp(widget.color, const Color(0xFFBBAABB), 0.5)! : widget.color;
    final h = widget.height;
    final r = BorderRadius.circular(widget.radius ?? h / 2);
    final depth = _down ? 2.0 : 6.0;
    return GestureDetector(
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: MouseRegion(
        cursor: widget.onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
        // Container (pas AnimatedContainer) : la marge suit l'appui sans décalage → plus de débordement de 2 px
        child: Container(
          width: widget.width,
          height: h + 6,
          padding: EdgeInsets.only(top: 6 - depth),
          child: Container(
            height: h + depth,
            decoration: BoxDecoration(
              borderRadius: r,
              color: darken(c, 0.28), // tranche
              boxShadow: [BoxShadow(color: c.withOpacity(_down ? 0.25 : 0.45), blurRadius: _down ? 8 : 18, offset: Offset(0, _down ? 4 : 12))],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: widget.width != null ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
              children: [
            Container(
              height: h,
              decoration: BoxDecoration(
                borderRadius: r,
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [lighten(c, 0.28), darken(c, 0.06)]),
              ),
              child: ClipRRect(
                borderRadius: r,
                child: Stack(alignment: Alignment.center, children: [
                // reflet qui balaie le bouton
                if (widget.onTap != null)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _shine,
                        builder: (_, __) {
                          final k = (_shine.value / 0.22).clamp(0.0, 1.0);
                          return FractionalTranslation(
                            translation: Offset(-1.2 + 2.4 * k, 0),
                            child: Transform(
                              transform: Matrix4.skewX(-0.4),
                              child: FractionallySizedBox(
                                widthFactor: 0.35,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(colors: [
                                      Colors.white.withOpacity(0),
                                      Colors.white.withOpacity(k > 0 && k < 1 ? 0.45 : 0),
                                      Colors.white.withOpacity(0),
                                    ]),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                Positioned(
                  top: 3,
                  left: h * 0.3,
                  right: h * 0.3,
                  height: h * 0.36,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(h),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.white.withOpacity(0.5), Colors.white.withOpacity(0)],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: widget.padding,
                  child: DefaultTextStyle.merge(
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, shadows: [Shadow(color: darken(c, 0.4), offset: const Offset(0, 1.5))]),
                    child: IconTheme.merge(data: const IconThemeData(color: Colors.white), child: widget.child),
                  ),
                ),
              ]),
              ),
            ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Sphère brillante (icône 3D). Peut contenir une petite icône ou un texte.
class Orb extends StatelessWidget {
  const Orb({super.key, required this.color, this.size = 28, this.child, this.shadow = true});
  final Color color;
  final double size;
  final Widget? child;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 0.95,
          colors: [lighten(color, 0.6), color, darken(color, 0.38)],
          stops: const [0, 0.45, 1],
        ),
        boxShadow: shadow ? [BoxShadow(color: darken(color, 0.3).withOpacity(0.45), blurRadius: size * 0.35, offset: Offset(0, size * 0.18))] : null,
      ),
      child: Stack(alignment: Alignment.center, children: [
        Positioned(
          left: size * 0.2,
          top: size * 0.12,
          child: Container(
            width: size * 0.36,
            height: size * 0.2,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size),
              gradient: RadialGradient(colors: [Colors.white.withOpacity(0.9), Colors.white.withOpacity(0)]),
            ),
          ),
        ),
        if (child != null)
          DefaultTextStyle.merge(
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: size * 0.45, shadows: [Shadow(color: darken(color, 0.5), offset: const Offset(0, 1))]),
            child: IconTheme.merge(data: IconThemeData(color: Colors.white, size: size * 0.52), child: child!),
          ),
      ]),
    );
  }
}

/// Rainure creusée (piste de curseur, champ, barre de fond).
BoxDecoration insetDecoration({Color color = const Color(0xFFF6DEEC), double radius = 30}) => BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [darken(color, 0.07), lighten(color, 0.35)]),
      border: Border.all(color: Colors.white.withOpacity(0.8), width: 1),
      boxShadow: [BoxShadow(color: darken(color, 0.3).withOpacity(0.25), blurRadius: 2, offset: const Offset(0, -1))],
    );

/// Barre brillante (tube) avec rainure de fond.
class GlossBar extends StatelessWidget {
  const GlossBar({super.key, required this.value, this.color = const Color(0xFFE2457F), this.height = 16});
  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: insetDecoration(radius: height),
      child: LayoutBuilder(builder: (_, box) {
        return Align(
          alignment: Alignment.centerLeft,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
            width: max(height, box.maxWidth * value.clamp(0.0, 1.0)),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [lighten(color, 0.35), color, darken(color, 0.2)]),
              boxShadow: [BoxShadow(color: color.withOpacity(0.35), blurRadius: 6, offset: const Offset(0, 2))],
            ),
          ),
        );
      }),
    );
  }
}

/// Panneau de verre dépoli (sur fond d'espace).
class GlassPanel extends StatelessWidget {
  const GlassPanel({super.key, required this.child, this.radius = 24, this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 10), this.tint = const Color(0xFFFFC8E6)});
  final Widget child;
  final double radius;
  final EdgeInsets padding;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tint.withOpacity(0.28), tint.withOpacity(0.10)]),
            border: Border.all(color: Colors.white.withOpacity(0.45), width: 1.2),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Curseur de slider en sphère 3D.
class OrbThumbShape extends SliderComponentShape {
  const OrbThumbShape({this.radius = 14, this.color = const Color(0xFFFF78AA)});
  final double radius;
  final Color color;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => Size.fromRadius(radius);

  @override
  void paint(PaintingContext context, Offset center,
      {required Animation<double> activationAnimation,
      required Animation<double> enableAnimation,
      required bool isDiscrete,
      required TextPainter labelPainter,
      required RenderBox parentBox,
      required SliderThemeData sliderTheme,
      required TextDirection textDirection,
      required double value,
      required double textScaleFactor,
      required Size sizeWithOverflow}) {
    paintOrb(context.canvas, center, radius, color);
  }
}

void paintOrb(Canvas canvas, Offset c, double r, Color color) {
  canvas.drawCircle(c + Offset(0, r * 0.35), r * 0.95, Paint()
    ..color = darken(color, 0.4).withOpacity(0.35)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
  final rect = Rect.fromCircle(center: c, radius: r);
  canvas.drawCircle(c, r, Paint()
    ..shader = RadialGradient(
      center: const Alignment(-0.35, -0.45),
      radius: 0.95,
      colors: [lighten(color, 0.6), color, darken(color, 0.38)],
      stops: const [0, 0.45, 1],
    ).createShader(rect));
  canvas.drawOval(Rect.fromCenter(center: c + Offset(-r * 0.25, -r * 0.42), width: r * 0.8, height: r * 0.45),
      Paint()..color = Colors.white.withOpacity(0.75)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5));
}

/// Thème de slider 3D (rainure + sphère).
SliderThemeData slider3D(BuildContext context, Color color) => SliderTheme.of(context).copyWith(
      trackHeight: 14,
      activeTrackColor: color,
      inactiveTrackColor: const Color(0xFFF1D6E5),
      thumbShape: OrbThumbShape(radius: 15, color: lighten(color, 0.15)),
      overlayColor: color.withOpacity(0.12),
      trackShape: const RoundedRectSliderTrackShape(),
    );

Path heartPath(Size s) {
  final w = s.width, h = s.height;
  return Path()
    ..moveTo(w * 0.5, h * 0.95)
    ..cubicTo(w * 0.1, h * 0.68, -w * 0.02, h * 0.42, w * 0.06, h * 0.24)
    ..cubicTo(w * 0.15, h * 0.03, w * 0.42, h * 0.0, w * 0.5, h * 0.2)
    ..cubicTo(w * 0.58, h * 0.0, w * 0.85, h * 0.03, w * 0.94, h * 0.24)
    ..cubicTo(w * 1.02, h * 0.42, w * 0.9, h * 0.68, w * 0.5, h * 0.95)
    ..close();
}

/// Cœur 3D brillant ; [fill] < 1 = jauge qui se remplit depuis le bas.
class Heart3D extends StatelessWidget {
  const Heart3D({super.key, this.size = 60, this.color = const Color(0xFFE2457F), this.fill = 1, this.empty = const Color(0xFFF4D4E4), this.child});
  final double size, fill;
  final Color color, empty;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        CustomPaint(size: Size.square(size), painter: _HeartPainter(color, empty, fill)),
        if (child != null) Padding(padding: EdgeInsets.only(bottom: size * 0.1), child: child),
      ]),
    );
  }
}

class _HeartPainter extends CustomPainter {
  _HeartPainter(this.color, this.empty, this.fill);
  final Color color, empty;
  final double fill;

  void _body(Canvas canvas, Path p, Rect r, Color c) {
    canvas.drawPath(p, Paint()
      ..shader = RadialGradient(center: const Alignment(-0.35, -0.5), radius: 1.0, colors: [lighten(c, 0.35), c, darken(c, 0.3)], stops: const [0, 0.5, 1]).createShader(r));
  }

  @override
  void paint(Canvas canvas, Size s) {
    final p = heartPath(s);
    final r = Offset.zero & s;
    canvas.drawPath(p.shift(Offset(0, s.height * 0.07)), Paint()
      ..color = (fill > 0.5 ? color : empty).withOpacity(0.45)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.width * 0.06));
    if (fill < 1) _body(canvas, p, r, empty);
    if (fill > 0) {
      canvas.save();
      final top = s.height * (0.95 - 0.95 * fill.clamp(0.0, 1.0));
      canvas.clipRect(Rect.fromLTRB(0, top, s.width, s.height));
      _body(canvas, p, r, color);
      canvas.restore();
    }
    canvas.drawOval(Rect.fromLTWH(s.width * 0.16, s.height * 0.12, s.width * 0.24, s.height * 0.13),
        Paint()..color = Colors.white.withOpacity(0.7)..maskFilter = MaskFilter.blur(BlurStyle.normal, s.width * 0.025));
  }

  @override
  bool shouldRepaint(_HeartPainter o) => o.color != color || o.fill != fill || o.empty != empty;
}

/// Fleur 3D (5 pétales-sphères + cœur doré).
class Flower3D extends StatelessWidget {
  const Flower3D({super.key, this.size = 60, this.color = const Color(0xFFEC508C)});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _FlowerPainter(color));
}

class _FlowerPainter extends CustomPainter {
  _FlowerPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width / 2;
    for (var k = 0; k < 5; k++) {
      final a = k * 2 * pi / 5 - pi / 2;
      paintOrb(canvas, c + Offset(cos(a), sin(a)) * r * 0.55, r * 0.36, color);
    }
    paintOrb(canvas, c, r * 0.24, const Color(0xFFFFCE5A));
  }

  @override
  bool shouldRepaint(_FlowerPainter o) => o.color != color;
}

/// Puce de choix 3D (sélectionnée = bouton bombé, sinon argile blanche).
class Chip3D extends StatelessWidget {
  const Chip3D({super.key, required this.label, required this.selected, required this.onTap, this.color = const Color(0xFFE2457F), this.height = 44});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (selected) {
      return Pill3D(onTap: onTap, color: color, height: height, padding: const EdgeInsets.symmetric(horizontal: 18), child: Text(label));
    }
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          height: height,
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(height / 2),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color(0xFFFBEAF3)]),
            border: Border.all(color: Colors.white, width: 1.5),
            boxShadow: [BoxShadow(color: const Color(0xFF78285F).withOpacity(0.14), blurRadius: 10, offset: const Offset(0, 5))],
          ),
          child: Center(widthFactor: 1, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF34203F)))),
        ),
      ),
    );
  }
}


// =====================================================================
// Ambiance : fond « aurore », apparition en cascade, pluie de cœurs.
// =====================================================================

/// Fond clair vivant : taches de couleur floues qui dérivent lentement
/// et petits cœurs qui montent doucement.
class Aurora extends StatefulWidget {
  const Aurora({
    super.key,
    required this.child,
    this.base = const [Color(0xFFFDF4F9), Color(0xFFF3E8FB)],
    this.blobs = const [Color(0xFFFFC2DC), Color(0xFFD9C4FF), Color(0xFFFFD9C2), Color(0xFFC8ECFF)],
  });
  final Widget child;
  final List<Color> base, blobs;

  @override
  State<Aurora> createState() => _AuroraState();
}

class _AuroraState extends State<Aurora> with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(vsync: this, duration: const Duration(seconds: 40))..repeat();

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: widget.base)),
          child: RepaintBoundary(child: CustomPaint(painter: _AuroraPainter(_t, widget.blobs))),
        ),
      ),
      widget.child,
    ]);
  }
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter(this.t, this.colors) : super(repaint: t);
  final Animation<double> t;
  final List<Color> colors;
  static final _r = Random(7);
  static final _hearts = List.generate(14, (_) => [_r.nextDouble(), _r.nextDouble(), 5 + _r.nextDouble() * 7, _r.nextDouble()]);

  @override
  void paint(Canvas canvas, Size s) {
    final a = t.value * 2 * pi;
    for (var i = 0; i < colors.length; i++) {
      final cx = s.width * (0.5 + 0.38 * sin(a * (1 + i * 0.3) + i * 1.7));
      final cy = s.height * (0.5 + 0.36 * cos(a * (0.8 + i * 0.25) + i * 2.3));
      final rad = min(s.width, s.height) * (0.32 + 0.06 * i);
      canvas.drawCircle(Offset(cx, cy), rad, Paint()
        ..color = colors[i].withOpacity(0.45)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, rad * 0.55));
    }
    // petits cœurs qui montent
    for (final h in _hearts) {
      final k = (h[1] + t.value * 3 * (0.5 + h[3])) % 1.0;
      final x = s.width * h[0] + 14 * sin(k * 6 + h[3] * 6);
      final y = s.height * (1.05 - k * 1.1);
      final sz = h[2];
      final op = (k < 0.1 ? k / 0.1 : (k > 0.85 ? (1 - k) / 0.15 : 1.0)) * 0.35;
      canvas.save();
      canvas.translate(x - sz, y - sz);
      canvas.drawPath(heartPath(Size(sz * 2, sz * 2)), Paint()..color = const Color(0xFFE2457F).withOpacity(op));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_AuroraPainter o) => false;
}

/// Apparition en cascade : fondu + petite montée (délai en ms).
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.delay = 0});
  final Widget child;
  final int delay;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    return AnimatedBuilder(
      animation: a,
      child: widget.child,
      builder: (_, child) => Opacity(
        opacity: a.value,
        child: Transform.translate(offset: Offset(0, 26 * (1 - a.value)), child: Transform.scale(scale: 0.97 + 0.03 * a.value, child: child)),
      ),
    );
  }
}

/// Petite fête : des cœurs 3D jaillissent puis retombent (succès d'une action).
void celebrate(BuildContext context) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => _HeartBurst(onDone: () => entry.remove()));
  overlay.insert(entry);
}

class _HeartBurst extends StatefulWidget {
  const _HeartBurst({required this.onDone});
  final VoidCallback onDone;

  @override
  State<_HeartBurst> createState() => _HeartBurstState();
}

class _HeartBurstState extends State<_HeartBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  final _r = Random();
  late final List<List<double>> _p = List.generate(26, (_) => [
        -pi / 2 + (_r.nextDouble() - 0.5) * 2.2, // angle
        420 + _r.nextDouble() * 520, // vitesse
        14 + _r.nextDouble() * 18, // taille
        _r.nextDouble(), // couleur
        (_r.nextDouble() - 0.5) * 6, // rotation
      ]);

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(size: MediaQuery.of(context).size, painter: _BurstPainter(_c.value, _p)),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t, this.p);
  final double t;
  final List<List<double>> p;
  static const _cols = [Color(0xFFE2457F), Color(0xFFFF8CC0), Color(0xFFB07CFF), Color(0xFFFFB46E)];

  @override
  void paint(Canvas canvas, Size s) {
    final o = Offset(s.width / 2, s.height * 0.62);
    final secs = t * 1.6;
    for (final q in p) {
      final v = q[1];
      final pos = o + Offset(cos(q[0]) * v * secs, sin(q[0]) * v * secs + 700 * secs * secs);
      final sz = q[2] * (t < 0.15 ? t / 0.15 : 1.0);
      final op = t > 0.7 ? (1 - t) / 0.3 : 1.0;
      final c = _cols[(q[3] * _cols.length).floor() % _cols.length];
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(q[4] * secs);
      canvas.translate(-sz, -sz);
      final rect = Rect.fromLTWH(0, 0, sz * 2, sz * 2);
      canvas.drawPath(heartPath(rect.size), Paint()
        ..shader = RadialGradient(center: const Alignment(-0.35, -0.5), colors: [lighten(c, 0.5), c, darken(c, 0.3)]).createShader(rect)
        ..color = Colors.white.withOpacity(op.clamp(0.0, 1.0)));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BurstPainter o) => true;
}
