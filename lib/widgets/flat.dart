import 'dart:math';

import 'package:flutter/material.dart';
import 'package:neuroscan/theme.dart';

/// Kit 2D de l'espace médecin : plat, net, sans relief ni ombre.
/// Mêmes couleurs que la charte Fulla (prune + rose), mais style « outil pro ».

const kLine = Color(0xFFEADCE5);   // bordure fine
const kPaper = Colors.white;
const kPage = Color(0xFFF7F3F6);   // fond des pages médecin
const kPrune = Color(0xFF3B1E4A);

/// Carte plate : fond blanc, bordure fine, coins arrondis.
class Card2D extends StatelessWidget {
  const Card2D({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.radius = 14, this.color = kPaper, this.border = kLine, this.width});
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final Color color, border;
  final double? width;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        padding: padding,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius), border: Border.all(color: border)),
        child: child,
      );
}

/// Bouton plat (couleur pleine, aucune ombre).
class Button2D extends StatelessWidget {
  const Button2D({super.key, required this.child, required this.onTap, this.color = NsColors.pink, this.height = 48, this.width, this.outlined = false});
  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final double height;
  final double? width;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final c = onTap == null ? Color.lerp(color, Colors.grey, 0.55)! : color;
    return SizedBox(
      width: width,
      height: height,
      child: Material(
        color: outlined ? Colors.white : c,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: outlined ? BorderSide(color: c, width: 1.5) : BorderSide.none),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Center(
              widthFactor: 1,
              child: DefaultTextStyle.merge(
                style: TextStyle(color: outlined ? c : Colors.white, fontWeight: FontWeight.w700),
                child: IconTheme.merge(data: IconThemeData(color: outlined ? c : Colors.white, size: 20), child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Puce de choix plate.
class Chip2D extends StatelessWidget {
  const Chip2D({super.key, required this.label, required this.selected, required this.onTap, this.color = NsColors.pink, this.height = 38});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: selected ? color : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(height / 2), side: BorderSide(color: selected ? color : kLine, width: 1.2)),
          child: InkWell(
            borderRadius: BorderRadius.circular(height / 2),
            onTap: onTap,
            child: Container(
              height: height,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(widthFactor: 1, child: Text(label, style: TextStyle(fontWeight: FontWeight.w600, color: selected ? Colors.white : NsColors.ink))),
            ),
          ),
        ),
      );
}

/// Pastille ronde plate (icône ou chiffre au centre).
class Dot2D extends StatelessWidget {
  const Dot2D({super.key, required this.color, this.size = 28, this.child});
  final Color color;
  final double size;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: child == null
            ? null
            : DefaultTextStyle.merge(
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.42),
                child: IconTheme.merge(data: IconThemeData(color: Colors.white, size: size * 0.55), child: child!),
              ),
      );
}

/// Barre de progression plate.
class Bar2D extends StatelessWidget {
  const Bar2D({super.key, required this.value, this.color = NsColors.pink, this.height = 10});
  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: LinearProgressIndicator(value: value.clamp(0.0, 1.0), minHeight: height, color: color, backgroundColor: const Color(0xFFF1E6EC)),
      );
}

/// Jauge cœur plate (remplissage depuis le bas).
class Heart2D extends StatelessWidget {
  const Heart2D({super.key, this.size = 120, this.fill = 1, this.color = NsColors.pink, this.child});
  final double size, fill;
  final Color color;
  final Widget? child;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          CustomPaint(size: Size.square(size), painter: _FlatHeart(color, fill)),
          if (child != null) Padding(padding: EdgeInsets.only(bottom: size * 0.1), child: child),
        ]),
      );
}

class _FlatHeart extends CustomPainter {
  _FlatHeart(this.color, this.fill);
  final Color color;
  final double fill;

  Path _p(Size s) {
    final w = s.width, h = s.height;
    return Path()
      ..moveTo(w * 0.5, h * 0.95)
      ..cubicTo(w * 0.1, h * 0.68, -w * 0.02, h * 0.42, w * 0.06, h * 0.24)
      ..cubicTo(w * 0.15, h * 0.03, w * 0.42, h * 0.0, w * 0.5, h * 0.2)
      ..cubicTo(w * 0.58, h * 0.0, w * 0.85, h * 0.03, w * 0.94, h * 0.24)
      ..cubicTo(w * 1.02, h * 0.42, w * 0.9, h * 0.68, w * 0.5, h * 0.95)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size s) {
    final p = _p(s);
    canvas.drawPath(p, Paint()..color = const Color(0xFFF3E4EC));
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, s.height * (0.95 - 0.95 * fill.clamp(0.0, 1.0)), s.width, s.height));
    canvas.drawPath(p, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FlatHeart o) => o.color != color || o.fill != fill;
}

/// Thème de curseur plat.
SliderThemeData slider2D(BuildContext context, Color color) => SliderTheme.of(context).copyWith(
      trackHeight: 6,
      activeTrackColor: color,
      inactiveTrackColor: const Color(0xFFF1E6EC),
      thumbColor: color,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9, elevation: 0, pressedElevation: 0),
      overlayColor: color.withOpacity(0.10),
    );

/// Fleur plate (5 pétales) pour l'aperçu du message à la patiente.
class Flower2D extends StatelessWidget {
  const Flower2D({super.key, this.size = 40, this.color = const Color(0xFFEC508C)});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _FlatFlower(color));
}

class _FlatFlower extends CustomPainter {
  _FlatFlower(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width / 2;
    for (var k = 0; k < 5; k++) {
      final a = k * 2 * pi / 5 - pi / 2;
      canvas.drawCircle(c + Offset(cos(a), sin(a)) * r * 0.55, r * 0.36, Paint()..color = color);
    }
    canvas.drawCircle(c, r * 0.24, Paint()..color = const Color(0xFFFFC94D));
  }

  @override
  bool shouldRepaint(_FlatFlower o) => o.color != color;
}

/// Puce d'état partagée de l'espace médecin (mêmes couleurs partout).
class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key, this.color = NsColors.sub, this.icon});
  final String label;
  final Color color;
  final IconData? icon;

  /// Raccourcis : vert = fait, orange = à lire / doute, rose = prioritaire.
  const StatusChip.ok(this.label, {super.key, this.icon}) : color = NsColors.ok;
  const StatusChip.doubt(this.label, {super.key, this.icon}) : color = NsColors.doubt;
  const StatusChip.alert(this.label, {super.key, this.icon}) : color = NsColors.alert;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.35)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
          Text(label, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w800)),
        ]),
      );
}

/// État vide partagé : icône douce + titre + aide.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.hint});
  final IconData icon;
  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context) => Card2D(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: Column(children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(color: NsColors.blush, shape: BoxShape.circle),
            child: Icon(icon, size: 32, color: NsColors.pink),
          ),
          const SizedBox(height: 12),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: NsColors.ink)),
          if (hint != null) ...[
            const SizedBox(height: 4),
            Text(hint!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: NsColors.sub)),
          ],
        ]),
      );
}
