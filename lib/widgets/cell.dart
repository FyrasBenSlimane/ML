import 'dart:math';

import 'package:flutter/material.dart';

/// Modèle de démonstration (poids d'exemple) : sortie sigmoïde.
/// s = taille du noyau, x = texture, c = concavité (0 → 1).
double demoModel(double s, double x, double c) {
  final z = 3.2 * s + 2.4 * x + 4.6 * c - 5.0;
  return 1 / (1 + exp(-z));
}

/// Couleur de l'avis : menthe (régulier) → rose vif (à regarder).
Color scoreColor(double p) {
  final k = ((p - 0.35) / 0.3).clamp(0.0, 1.0);
  return Color.lerp(const Color(0xFF50C496), const Color(0xFFE83C64), k)!;
}

/// Une cellule vue au microscope (illustration), qui change avec s, x, c.
class CellPainter extends CustomPainter {
  CellPainter({required this.s, required this.x, required this.c, this.t = 0});
  final double s, x, c, t;

  static const _hf = [0.7, 2.1, 4.0];
  static const _dents = [(0.6, 0.55), (2.4, 0.45), (4.3, 0.6)];

  double _radius(double th) {
    var r = 1.0;
    r += x * 0.10 * (sin(9 * th + _hf[0]) + 0.6 * sin(17 * th + _hf[1]) + 0.4 * sin(29 * th + _hf[2]));
    for (final (a, w) in _dents) {
      final d = atan2(sin(th - a), cos(th - a));
      r -= c * 0.42 * exp(-pow(d / (w * 0.5), 2));
    }
    r += 0.015 * sin(th * 3 + t * 1.5);
    return r;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2, cy = size.height / 2;
    final R = min(size.width, size.height) / 2;
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: R)));

    // fond du champ
    canvas.drawRect(Offset.zero & size, Paint()
      ..shader = RadialGradient(colors: const [Color(0xFFFBE0EC), Color(0xFFF0C2D8)])
          .createShader(Rect.fromCircle(center: Offset(cx, cy), radius: R)));
    final rnd = Random(4);
    for (var i = 0; i < 16; i++) {
      final a = rnd.nextDouble() * 2 * pi, d = (0.55 + rnd.nextDouble() * 0.4) * R;
      final p = Offset(cx + cos(a) * d, cy + sin(a) * d);
      final r = R * (0.06 + rnd.nextDouble() * 0.05);
      canvas.drawOval(Rect.fromCenter(center: p, width: r * 3.2, height: r * 2.6), Paint()..color = const Color(0xFFEDB4CF));
      canvas.drawOval(Rect.fromCenter(center: p, width: r * 1.2, height: r * 1.1), Paint()..color = const Color(0xFFA77BC0));
    }

    // la cellule
    final rn = R * (0.26 + 0.34 * s);
    final nuc = Path(), cyto = Path();
    for (var k = 0; k <= 200; k++) {
      final th = k / 200 * 2 * pi;
      final r = rn * _radius(th);
      final p = Offset(cx + cos(th) * r, cy + sin(th) * r);
      final q = Offset(cx + cos(th) * r * 1.55, cy + sin(th) * r * 1.45);
      if (k == 0) {
        nuc.moveTo(p.dx, p.dy);
        cyto.moveTo(q.dx, q.dy);
      } else {
        nuc.lineTo(p.dx, p.dy);
        cyto.lineTo(q.dx, q.dy);
      }
    }
    canvas.drawPath(cyto, Paint()..color = const Color(0xD2ECAACD));
    canvas.drawPath(nuc, Paint()..color = Color.lerp(const Color(0xFF9664BE), const Color(0xFF602882), 0.3 + 0.6 * x)!);
    final gr = Random(11);
    final n = (30 + 220 * x).round();
    final dot = Paint()..color = Color.fromARGB((70 + 110 * x).round(), 60, 20, 90);
    for (var k = 0; k < n; k++) {
      final a = gr.nextDouble() * 2 * pi, q = sqrt(gr.nextDouble()) * 0.8;
      final r = rn * q * _radius(a);
      canvas.drawCircle(Offset(cx + cos(a) * r, cy + sin(a) * r), R * (0.006 + gr.nextDouble() * (0.008 + 0.012 * x)), dot);
    }
    canvas.drawOval(Rect.fromLTRB(cx - rn * 0.18, cy - rn * 0.2, cx + rn * 0.05, cy - rn * 0.02), Paint()..color = const Color(0xB4461464));
    canvas.drawPath(nuc, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xFF461E64));
    canvas.restore();
  }

  @override
  bool shouldRepaint(CellPainter o) => o.s != s || o.x != x || o.c != c || o.t != t;
}

/// Hublot du microscope : cellule + anneau coloré selon le score.
class Microscope extends StatelessWidget {
  const Microscope({super.key, required this.s, required this.x, required this.c, required this.size, this.t = 0, this.score, this.flat = false});
  /// Version 2D (espace médecin) : simple anneau, sans relief ni ombre.
  final bool flat;
  final double s, x, c, size, t;
  /// Score du vrai modèle (sinon : modèle d'illustration).
  final double? score;

  @override
  Widget build(BuildContext context) {
    final p = score ?? demoModel(s, x, c);
    final ring = scoreColor(p);
    if (flat) {
      return Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: ring, width: 4)),
        child: CustomPaint(painter: CellPainter(s: s, x: x, c: c, t: t)),
      );
    }
    // lentille 3D : anneau brillant + liseré + ombre colorée
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.035),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: SweepGradient(colors: [
          Color.lerp(ring, Colors.white, 0.6)!, ring, Color.lerp(ring, Colors.black, 0.25)!, ring, Color.lerp(ring, Colors.white, 0.6)!,
        ]),
        boxShadow: [
          BoxShadow(color: ring.withOpacity(0.45), blurRadius: 34, offset: const Offset(0, 14)),
          const BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 4)),
        ],
      ),
      child: Container(
      padding: const EdgeInsets.all(5),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color(0xFFF6E3EE)]),
      ),
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(center: const Alignment(-0.4, -0.5), radius: 0.9, colors: [Colors.white.withOpacity(0.35), Colors.white.withOpacity(0)]),
      ),
      child: CustomPaint(painter: CellPainter(s: s, x: x, c: c, t: t)),
      ),
    );
  }
}
