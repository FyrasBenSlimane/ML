import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:neuroscan/theme.dart';

/// En-tête paysage animé, synchronisé avec l'heure réelle du téléphone (style 2D).
/// Ciel qui change, soleil qui se lève et se couche, lune et étoiles la nuit,
/// collines vertes, maisons aux fenêtres allumées, caravane rose qui roule le jour.
/// Utilisé en haut de l'espace médecin, du formulaire (Emna) et de la Planète Soin (Fatma).
/// Décor du bas : caravane (Mission, Emna), jardin de fleurs (Planète Soin, Fatma), hôpital + médecin (espace médecin).
enum DayScene { caravane, soin, hopital }

class DayHeader extends StatefulWidget {
  const DayHeader({super.key, this.who = '', this.height = 150, this.leading, this.radius = 0, this.scene = DayScene.caravane});
  final DayScene scene;
  /// « Docteur », le prénom de la patiente, ou vide.
  final String who;
  final double height;
  /// Bouton à gauche du texte (ex. flèche retour).
  final Widget? leading;
  final double radius;

  @override
  State<DayHeader> createState() => _DayHeaderState();
}

class _DayHeaderState extends State<DayHeader> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 60))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static const _days = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
  static const _months = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.radius),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final now = DateTime.now();
            final t = now.hour + now.minute / 60 + now.second / 3600;
            final dl = _daylight(t);
            final dark = dl > 0.45; // texte foncé sur ciel clair
            final ink = dark ? const Color(0xFF2B1E3A) : Colors.white;
            final sub = dark ? const Color(0xFF4E3D60) : const Color(0xFFE7DDF5);
            final h = now.hour;
            final hello = h < 5 ? 'Bonne nuit' : (h < 12 ? 'Bonjour' : (h < 18 ? 'Bon après-midi' : 'Bonsoir'));
            final hhmm = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
            final date = '${_days[now.weekday - 1]} ${now.day} ${_months[now.month - 1]}';
            final day = t >= 7 && t <= 18;
            final chip = switch (widget.scene) {
              DayScene.caravane => day ? 'Caravane rose · en route' : 'Caravane rose · garée pour la nuit',
              DayScene.soin => day ? 'Planète Soin · on prend soin de toi' : 'Planète Soin · repose-toi bien',
              DayScene.hopital => day ? 'Hôpital régional · consultations' : 'Hôpital régional · garde de nuit',
            };
            final narrow = MediaQuery.sizeOf(context).width < 600;
            return Stack(children: [
              Positioned.fill(child: CustomPaint(painter: _LandscapePainter(t, _c.value * 60, widget.scene))),
              // texte à gauche
              Positioned(
                left: 16,
                top: 14,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 8, 18, 10),
                  decoration: BoxDecoration(
                    color: dark ? Colors.white.withOpacity(0.47) : const Color(0x5A141432),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (widget.leading != null) ...[IconTheme(data: IconThemeData(color: ink), child: widget.leading!), const SizedBox(width: 4)],
                    Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(widget.who.isEmpty ? hello : '$hello ${widget.who}',
                          style: TextStyle(fontSize: widget.height < 130 ? 20 : 24, fontWeight: FontWeight.w800, color: ink)),
                      Text('$hhmm  ·  $date', style: TextStyle(fontSize: 14, color: sub, fontWeight: FontWeight.w500)),
                    ]),
                  ]),
                ),
              ),
              // étiquette à droite (en bas sur téléphone : en haut, elle cacherait le bonjour)
              Positioned(
                right: 16,
                top: narrow ? null : 16,
                bottom: narrow ? 12 : null,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.8), borderRadius: BorderRadius.circular(18)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 10, height: 10, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFF8FBE))),
                    const SizedBox(width: 6),
                    Text(chip,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF3A2A48))),
                  ]),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

double _daylight(double t) {
  if (t >= 6 && t <= 19) return math.min(1.0, math.min((t - 5.6) / 1.6, (19.4 - t) / 1.6));
  return 0.0;
}

const _sky = <(double, Color, Color)>[
  (0, Color(0xFF141838), Color(0xFF2B2C63)),
  (4.5, Color(0xFF1B1E47), Color(0xFF3A3470)),
  (6.0, Color(0xFF6E5A9E), Color(0xFFFF9E8A)),
  (7.2, Color(0xFF8CCBF2), Color(0xFFFFE0C4)),
  (9, Color(0xFF62BAF2), Color(0xFFD2EEFF)),
  (15, Color(0xFF5DB6F0), Color(0xFFCDEBFF)),
  (17.6, Color(0xFF7FB8E8), Color(0xFFFFE2B8)),
  (18.8, Color(0xFF7A5FA8), Color(0xFFFF8F7A)),
  (20, Color(0xFF2F2C66), Color(0xFF6A4F92)),
  (21.5, Color(0xFF141838), Color(0xFF2B2C63)),
  (24, Color(0xFF141838), Color(0xFF2B2C63)),
];

(Color, Color) _skyAt(double t) {
  for (var i = 0; i < _sky.length - 1; i++) {
    final a = _sky[i], b = _sky[i + 1];
    if (t >= a.$1 && t <= b.$1) {
      var k = (t - a.$1) / (b.$1 - a.$1);
      k = k * k * (3 - 2 * k);
      return (Color.lerp(a.$2, b.$2, k)!, Color.lerp(a.$3, b.$3, k)!);
    }
  }
  return (_sky.first.$2, _sky.first.$3);
}

final _rnd = math.Random(4);
final _stars = List.generate(70, (_) => [_rnd.nextDouble(), _rnd.nextDouble() * 0.62, _rnd.nextDouble() * 1.6 + 0.6, _rnd.nextDouble() * 6]);
final _clouds = List.generate(5, (_) => [_rnd.nextDouble(), 0.12 + _rnd.nextDouble() * 0.25, 0.7 + _rnd.nextDouble() * 0.6, 0.012 + _rnd.nextDouble() * 0.01]);
const _houses = [(0.18, 0.0), (0.24, 0.6), (0.31, 0.3), (0.66, 0.4), (0.72, 0.0), (0.79, 0.8)];

class _LandscapePainter extends CustomPainter {
  _LandscapePainter(this.t, this.sec, this.scene);
  final DayScene scene;
  final double t; // heure (0–24)
  final double sec; // temps d'animation (s)

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final dl = _daylight(t);
    final (top, bot) = _skyAt(t);
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, bot]).createShader(rect));

    // étoiles qui scintillent
    if (dl < 0.9) {
      for (final s in _stars) {
        final tw = 0.55 + 0.45 * math.sin(sec * 3 + s[3]);
        canvas.drawCircle(Offset(s[0] * w, s[1] * h), s[2], Paint()..color = const Color(0xFFFFFAE6).withOpacity(((1 - dl) * tw).clamp(0.0, 1.0)));
      }
    }

    Offset arc(double p) => Offset(w * (0.40 + 0.56 * p), h * (0.78 - 0.62 * math.sin(math.pi * p)));
    final r = h / 230; // échelle

    if (t >= 5.6 && t <= 19.4) {
      // soleil
      final p = (t - 5.6) / 13.8;
      final o = arc(p);
      final warm = Color.lerp(const Color(0xFFFF9A5A), const Color(0xFFFFD54A), math.min(1.0, math.sin(math.pi * p) * 1.6))!;
      canvas.drawCircle(o, 70 * r, Paint()
        ..color = warm.withOpacity(0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18));
      canvas.drawCircle(o, 30 * r, Paint()..color = warm);
    } else {
      // lune en croissant
      final tt = t >= 19 ? t : t + 24;
      final p = (tt - 19.2) / 10.6;
      if (p >= 0 && p <= 1) {
        final o = arc(p);
        canvas.drawCircle(o, 46 * r, Paint()
          ..color = const Color(0x40E6E6FF)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
        canvas.drawCircle(o, 24 * r, Paint()..color = const Color(0xFFFAF6E1));
        final skyHere = Color.lerp(top, bot, (o.dy / h).clamp(0.0, 1.0))!;
        canvas.drawOval(Rect.fromLTRB(o.dx - 11 * r, o.dy - 26 * r, o.dx + 33 * r, o.dy + 18 * r), Paint()..color = skyHere);
      }
    }

    // nuages
    final cloud = Paint()..color = Color.lerp(const Color(0xFF7878AA), Colors.white, dl)!;
    for (final c in _clouds) {
      final x = ((c[0] + sec * c[3]) % 1.3 - 0.15) * w;
      final y = c[1] * h;
      final sc = c[2] * r;
      for (final (dx, dy, rr) in const [(0.0, 0.0, 26.0), (26.0, -10.0, 30.0), (54.0, 0.0, 24.0), (24.0, 8.0, 26.0)]) {
        canvas.drawCircle(Offset(x + dx * sc, y + dy * sc), rr * sc, cloud);
      }
    }

    // collines (3 plans)
    const night = Color(0xFF1E2A4A);
    final layers = [
      (Color.lerp(night, const Color(0xFFBFE6B5), dl)!, 0.60, 0.07, 1.3, 0.4),
      (Color.lerp(night, const Color(0xFF8FD18A), 0.85 * dl + 0.05)!, 0.70, 0.06, 2.1, 1.7),
      (Color.lerp(night, const Color(0xFF5DB56A), 0.85 * dl + 0.08)!, 0.80, 0.05, 3.0, 0.9),
    ];
    for (final (col, base, amp, freq, ph) in layers) {
      final path = Path()..moveTo(0, h);
      for (var i = 0; i <= 100; i++) {
        final x = w * i / 100;
        final y = h * (base - amp * math.sin(freq * math.pi * i / 100 + ph) - amp * 0.4 * math.sin(7 * math.pi * i / 100 + ph * 2));
        path.lineTo(x, y);
      }
      path
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(path, Paint()..color = col);
    }

    // maisons : fenêtres allumées la nuit
    for (final (hx, off) in _houses) {
      if (scene == DayScene.hopital && hx > 0.5) continue; // l'hôpital prend la droite
      final x = hx * w;
      final y = h * (0.80 - 0.05 * math.sin(3.0 * math.pi * hx + 0.9)) - 4 * r;
      canvas.drawRect(Rect.fromLTRB(x, y - 22 * r, x + 30 * r, y), Paint()..color = Color.lerp(const Color(0xFF3A3F66), const Color(0xFFFFF3EA), dl)!);
      canvas.drawPath(
          Path()
            ..moveTo(x - 4 * r, y - 22 * r)
            ..lineTo(x + 15 * r, y - 38 * r)
            ..lineTo(x + 34 * r, y - 22 * r)
            ..close(),
          Paint()..color = Color.lerp(const Color(0xFF4A2F58), const Color(0xFFE86A8E), dl)!);
      final lamp = (1 - dl) > 0.3 && math.sin(sec * 0.7 + off * 5) > -0.6;
      canvas.drawRect(Rect.fromLTRB(x + 10 * r, y - 15 * r, x + 20 * r, y - 7 * r),
          Paint()..color = lamp ? const Color(0xFFFFD66B) : Color.lerp(const Color(0xFF2A2F52), const Color(0xFFBFE3FF), dl)!);
    }

    switch (scene) {
      case DayScene.caravane:
        _caravane(canvas, w, h, r, dl);
      case DayScene.soin:
        _jardin(canvas, w, h, r, dl);
      case DayScene.hopital:
        _hopital(canvas, w, h, r, dl);
    }
  }

  void _caravane(Canvas canvas, double w, double h, double r, double dl) {
    // route
    final ry = h * 0.92;
    canvas.drawRect(Rect.fromLTRB(0, ry - 6 * r, w, ry + 6 * r), Paint()..color = Color.lerp(const Color(0xFF2C2C44), const Color(0xFFE9D9C9), dl)!);
    final dash = Paint()..color = Color.lerp(const Color(0xFF4A4A66), Colors.white, dl)!;
    for (var x = 0.0; x < w; x += 40 * r) {
      canvas.drawRect(Rect.fromLTRB(x, ry - 1 * r, x + 18 * r, ry + 1 * r), dash);
    }

    // caravane rose : traverse l'écran toutes les 30 s le jour, garée la nuit
    final day = t >= 7 && t <= 18;
    final bx = day ? w * (-0.1 + 1.2 * ((sec / 30) % 1)) : w * 0.46;
    final by = ry - 4 * r;
    final bob = day ? math.sin(sec * 14).abs() * 1.2 * r : 0.0;
    canvas.drawRRect(RRect.fromLTRBR(bx, by - 30 * r - bob, bx + 78 * r, by - bob, Radius.circular(9 * r)),
        Paint()..color = dl > 0.3 ? const Color(0xFFFF8FBE) : const Color(0xFFB8668E));
    for (var k = 0; k < 3; k++) {
      canvas.drawRRect(RRect.fromLTRBR(bx + (8 + 20 * k) * r, by - 24 * r - bob, bx + (22 + 20 * k) * r, by - 14 * r - bob, Radius.circular(2 * r)),
          Paint()..color = dl < 0.3 ? const Color(0xFFFFE27A) : const Color(0xFFCFEBFF));
    }
    final wheel = Paint()..color = const Color(0xFF2A2233);
    canvas.drawCircle(Offset(bx + 19 * r, by - 1 * r), 7 * r, wheel);
    canvas.drawCircle(Offset(bx + 61 * r, by - 1 * r), 7 * r, wheel);
    }

  /// Planète Soin : prairie de fleurs qui se balancent, papillons le jour, lucioles la nuit.
  void _jardin(Canvas canvas, double w, double h, double r, double dl) {
    final rnd = math.Random(11);
    const petals = [Color(0xFFFF8FBE), Color(0xFFC9A2FF), Color(0xFFFFC94D), Color(0xFFFF6F9F), Color(0xFF9FD0FF)];
    for (var i = 0; i < 34; i++) {
      final x = (i + rnd.nextDouble() * 0.6) / 34 * w;
      final base = h * (0.97 - rnd.nextDouble() * 0.06);
      final hh = (18 + rnd.nextDouble() * 22) * r;
      final sway = math.sin(sec * 1.6 + i * 0.7) * 3 * r;
      final top = Offset(x + sway, base - hh);
      canvas.drawLine(Offset(x, base), top, Paint()
        ..color = Color.lerp(const Color(0xFF26402F), const Color(0xFF4FA060), dl)!
        ..strokeWidth = 2 * r);
      final col = Color.lerp(const Color(0xFF3B3560), petals[i % petals.length], 0.35 + 0.65 * dl)!;
      final pr = (4 + rnd.nextDouble() * 2.5) * r;
      for (var k = 0; k < 5; k++) {
        final a = k * 2 * math.pi / 5 + sec * 0.2;
        canvas.drawCircle(top + Offset(math.cos(a), math.sin(a)) * pr, pr * 0.8, Paint()..color = col);
      }
      canvas.drawCircle(top, pr * 0.6, Paint()..color = Color.lerp(const Color(0xFF6B6040), const Color(0xFFFFE27A), dl)!);
    }
    if (dl > 0.3) {
      // papillons
      for (var k = 0; k < 3; k++) {
        final p = (sec / (14 + 4 * k) + k * 0.33) % 1;
        final c = Offset(w * (-0.05 + 1.1 * p), h * (0.45 + 0.12 * math.sin(p * 12 + k)));
        final flap = 0.4 + 0.6 * math.sin(sec * 18 + k).abs();
        final col = [const Color(0xFFFF8FBE), const Color(0xFFB98CFF), const Color(0xFFFFB84D)][k].withOpacity(dl);
        for (final sgn in const [-1.0, 1.0]) {
          canvas.drawOval(Rect.fromCenter(center: c + Offset(sgn * 5 * r * flap, -3 * r), width: 10 * r * flap, height: 9 * r), Paint()..color = col);
          canvas.drawOval(Rect.fromCenter(center: c + Offset(sgn * 4 * r * flap, 4 * r), width: 7 * r * flap, height: 6 * r), Paint()..color = col);
        }
        canvas.drawLine(c + Offset(0, -5 * r), c + Offset(0, 6 * r), Paint()
          ..color = const Color(0xFF3A2A48)
          ..strokeWidth = 1.6 * r);
      }
    } else {
      // lucioles
      for (var k = 0; k < 14; k++) {
        final x = w * ((k * 0.137 + sec * 0.004 * (1 + k % 3)) % 1);
        final y = h * (0.62 + 0.25 * math.sin(sec * 0.5 + k * 1.9).abs());
        final glow = 0.4 + 0.6 * math.sin(sec * 2.5 + k).abs();
        canvas.drawCircle(Offset(x, y), 5 * r, Paint()
          ..color = const Color(0xFFFFF0A0).withOpacity(0.35 * glow)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
        canvas.drawCircle(Offset(x, y), 1.8 * r, Paint()..color = const Color(0xFFFFF5B0).withOpacity(glow));
      }
    }
  }

  /// Espace médecin : hôpital (fenêtres allumées la nuit) et une médecin qui marche vers l'entrée le jour.
  void _hopital(Canvas canvas, double w, double h, double r, double dl) {
    // chemin
    final py = h * 0.93;
    canvas.drawRect(Rect.fromLTRB(0, py - 5 * r, w, py + 5 * r), Paint()..color = Color.lerp(const Color(0xFF2C2C44), const Color(0xFFEFE2D6), dl)!);
    // bâtiment
    final bw = 150 * r, bh = 92 * r;
    final bx = w * 0.70, by = py - 5 * r;
    final wall = Color.lerp(const Color(0xFF3C4270), const Color(0xFFFFFBFD), dl)!;
    canvas.drawRRect(RRect.fromLTRBR(bx, by - bh, bx + bw, by, Radius.circular(6 * r)), Paint()..color = wall);
    canvas.drawRRect(RRect.fromLTRBR(bx + bw * 0.32, by - bh - 22 * r, bx + bw * 0.68, by - bh + 4 * r, Radius.circular(5 * r)), Paint()..color = wall);
    // enseigne « H »
    final sx = bx + bw * 0.5, sy = by - bh - 9 * r;
    canvas.drawCircle(Offset(sx, sy), 9 * r, Paint()..color = NsColors.pink);
    final hp = Paint()..color = Colors.white;
    canvas.drawRect(Rect.fromLTRB(sx - 4.5 * r, sy - 5 * r, sx - 2.5 * r, sy + 5 * r), hp);
    canvas.drawRect(Rect.fromLTRB(sx + 2.5 * r, sy - 5 * r, sx + 4.5 * r, sy + 5 * r), hp);
    canvas.drawRect(Rect.fromLTRB(sx - 2.5 * r, sy - 1 * r, sx + 2.5 * r, sy + 1 * r), hp);
    // bande rose + fenêtres
    canvas.drawRect(Rect.fromLTRB(bx, by - bh + 30 * r, bx + bw, by - bh + 34 * r), Paint()..color = const Color(0xFFFF8FBE).withOpacity(0.6 + 0.4 * dl));
    for (var row = 0; row < 2; row++) {
      for (var col = 0; col < 5; col++) {
        if (row == 1 && col == 2) continue; // porte
        final wx = bx + 12 * r + col * 27 * r, wy = by - bh + 10 * r + row * 38 * r;
        final lit = dl < 0.3 && math.sin(sec * 0.4 + row * 3 + col * 1.7) > -0.3;
        canvas.drawRRect(RRect.fromLTRBR(wx, wy, wx + 16 * r, wy + 14 * r, Radius.circular(2 * r)),
            Paint()..color = lit ? const Color(0xFFFFD66B) : Color.lerp(const Color(0xFF262B4D), const Color(0xFFBFE3FF), dl)!);
      }
    }
    // porte
    canvas.drawRRect(RRect.fromLTRBR(bx + bw * 0.5 - 11 * r, by - 30 * r, bx + bw * 0.5 + 11 * r, by, Radius.circular(3 * r)),
        Paint()..color = dl < 0.3 ? const Color(0xFFFFD66B) : const Color(0xFF9FD0FF));

    // médecin : marche vers l'hôpital le jour ; la nuit, elle est à l'intérieur (garde)
    if (dl > 0.25) {
      final p = (sec / 24) % 1;
      final x = w * (0.08 + 0.58 * p);
      final y = by;
      final step = math.sin(sec * 7);
      final leg = Paint()
        ..color = const Color(0xFF4A5A8A)
        ..strokeWidth = 3 * r
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(x, y - 16 * r), Offset(x - 4 * r * step, y), leg);
      canvas.drawLine(Offset(x, y - 16 * r), Offset(x + 4 * r * step, y), leg);
      // blouse blanche
      canvas.drawPath(
          Path()
            ..moveTo(x - 7 * r, y - 14 * r)
            ..lineTo(x - 5 * r, y - 36 * r)
            ..quadraticBezierTo(x, y - 39 * r, x + 5 * r, y - 36 * r)
            ..lineTo(x + 7 * r, y - 14 * r)
            ..close(),
          Paint()..color = Colors.white);
      canvas.drawLine(Offset(x, y - 36 * r), Offset(x, y - 15 * r), Paint()
        ..color = const Color(0xFFD8D2E6)
        ..strokeWidth = 1 * r);
      // stéthoscope
      canvas.drawArc(Rect.fromCenter(center: Offset(x, y - 31 * r), width: 8 * r, height: 9 * r), 0.2, 2.7, false, Paint()
        ..color = const Color(0xFF3A3A55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * r);
      // tête + foulard
      canvas.drawCircle(Offset(x, y - 44 * r), 7.5 * r, Paint()..color = const Color(0xFF9FB6E8));
      canvas.drawCircle(Offset(x + 0.8 * r, y - 43.5 * r), 5 * r, Paint()..color = const Color(0xFFF3C9A8));
      // bras qui salue
      final wave = math.sin(sec * 5) * 0.5;
      canvas.drawLine(Offset(x + 5 * r, y - 33 * r), Offset(x + 5 * r + math.cos(-1.1 + wave) * 10 * r, y - 33 * r + math.sin(-1.1 + wave) * 10 * r), Paint()
        ..color = Colors.white
        ..strokeWidth = 3 * r
        ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(covariant _LandscapePainter old) => old.t != t || old.sec != sec;
}
