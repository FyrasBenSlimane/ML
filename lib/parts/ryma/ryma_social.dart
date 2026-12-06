import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'ryma_fx.dart';
import 'ryma_i18n.dart';

/// RYMA'S PART — privacy-first identities for the friends' garden. A seed gives a poetic alias
/// ("Luciole rosée 27" · "Rosy Firefly 27" · "يراعة وردية 27") and a pastel avatar (a smiling flower, moon,
/// star, cloud, heart or butterfly). Never a real name, never a real face.

const _nouns = [
  ('Luciole', 'Firefly', 'يراعة'), ('Étoile', 'Star', 'نجمة'), ('Perle', 'Pearl', 'لؤلؤة'), ('Plume', 'Feather', 'ريشة'),
  ('Rose', 'Rose', 'وردة'), ('Brume', 'Cloud', 'غيمة'), ('Libellule', 'Butterfly', 'فراشة'), ('Brise', 'Breeze', 'نسمة'),
  ('Bulle', 'Bubble', 'فقاعة'), ('Fleur', 'Blossom', 'زهرة'), ('Abeille', 'Bee', 'نحلة'), ('Bougie', 'Candle', 'شمعة'),
];
const _adjs = [
  ('rosée', 'Rosy', 'وردية'), ('dorée', 'Golden', 'ذهبية'), ('lilas', 'Lilac', 'ليلكية'), ('nacrée', 'Pearly', 'لؤلؤية'),
  ('douce', 'Gentle', 'حنونة'), ('rêveuse', 'Dreamy', 'حالمة'), ('pétillante', 'Sparkly', 'متلألئة'), ('soyeuse', 'Silky', 'حريرية'),
  ('lumineuse', 'Shining', 'مضيئة'), ('argentée', 'Silver', 'فضية'), ('sucrée', 'Sweet', 'سكّرية'), ('étoilée', 'Starry', 'نجمية'),
];

/// The alias for [seed] in the current language.
String aliasOf(BuildContext context, int seed) {
  final n = _nouns[seed % 12], a = _adjs[(seed ~/ 12) % 12];
  final num = 10 + (seed ~/ 144) % 90;
  context.tr('me'); // subscribe to language changes
  return switch (rymaLang.value) {
    RymaLang.fr => '${n.$1} ${a.$1} $num',
    RymaLang.en => '${a.$2} ${n.$2} $num',
    RymaLang.ar => '${n.$3} ${a.$3} $num',
  };
}

const _pastels = [0xFFB3D6, 0xD9C2FF, 0xBDEFFF, 0xC8F5DF, 0xFFE3A3, 0xFFC9B0, 0xF5C2FF, 0xB8D8FF];

/// A round pastel avatar with a smiling motif, generated from [seed].
class PinkyAvatar extends StatelessWidget {
  const PinkyAvatar({super.key, required this.seed, this.size = 56, this.ring = false});
  final int seed;
  final double size;

  /// A glowing ring (my own avatar, or a friend with a fresh hello).
  final bool ring;

  @override
  Widget build(BuildContext context) =>
      SizedBox.square(dimension: size, child: CustomPaint(painter: _AvatarPainter(seed, ring)));
}

class _AvatarPainter extends CustomPainter {
  _AvatarPainter(this.seed, this.ring);
  final int seed;
  final bool ring;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(seed);
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final a = hexColor(_pastels[rnd.nextInt(8)]), b = hexColor(_pastels[rnd.nextInt(8)]);
    // the picture matches the name: 0 flower · 1 moon · 2 star · 3 cloud · 4 heart · 5 butterfly
    final motif = const [2, 2, 1, 5, 0, 3, 5, 3, 4, 0, 4, 2][seed % 12];
    final mc = hexColor([0xFF8FC2, 0xB28CF0, 0x7CC8F0, 0x6FD3A8, 0xF5B83D, 0xFF9A7A][rnd.nextInt(6)]);
    if (ring) {
      canvas.drawCircle(c, r,
          Paint()..shader = ui.Gradient.sweep(c, [hexColor(0xFF8FC2), hexColor(0xC9B8FF), hexColor(0xBDEFFF), hexColor(0xFF8FC2)], const [0, 0.4, 0.75, 1]));
    }
    final ri = ring ? r * 0.86 : r;
    canvas.drawCircle(c, ri, Paint()..shader = ui.Gradient.linear(c - Offset(ri, ri), c + Offset(ri, ri), [Color.lerp(a, Colors.white, 0.4)!, b]));
    canvas.drawCircle(c, ri, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = ri * 0.06
      ..color = Colors.white);
    final s = ri * 0.55;
    switch (motif) {
      case 0:
        drawFlower(canvas, c, s * 1.15, mc);
      case 1: // crescent moon
        canvas.saveLayer(Rect.fromCircle(center: c, radius: ri), Paint());
        canvas.drawCircle(c, s, Paint()..color = mc);
        canvas.drawCircle(c + Offset(s * 0.55, -s * 0.35), s * 0.85, Paint()..blendMode = BlendMode.clear);
        canvas.restore();
      case 2:
        drawStar(canvas, c, s * 1.25, Paint()..color = mc);
      case 3:
        drawCloud(canvas, c + Offset(0, s * 0.1), s * 1.7);
      case 4: // heart
        canvas.drawPath(
            Path()
              ..moveTo(c.dx, c.dy + s * 0.8)
              ..cubicTo(c.dx - s * 1.4, c.dy - s * 0.1, c.dx - s * 0.65, c.dy - s * 1.1, c.dx, c.dy - s * 0.4)
              ..cubicTo(c.dx + s * 0.65, c.dy - s * 1.1, c.dx + s * 1.4, c.dy - s * 0.1, c.dx, c.dy + s * 0.8),
            Paint()..color = mc);
      default:
        drawButterfly(canvas, c + Offset(0, s * 0.25), s * 0.85, -math.pi / 2, 1, mc, Color.lerp(mc, Colors.white, 0.5)!);
    }
    // a tiny happy face on every motif
    final f = motif == 1 ? c - Offset(s * 0.25, -s * 0.05) : c + Offset(0, motif == 4 ? -s * 0.05 : 0);
    final ink = Paint()..color = hexColor(0x4A2A55);
    for (final dx in [-1.0, 1.0]) {
      canvas.drawCircle(f + Offset(dx * s * 0.22, -s * 0.05), s * 0.07, ink);
      canvas.drawCircle(f + Offset(dx * s * 0.38, s * 0.12), s * 0.08, Paint()..color = hexColor(0xFF7FA8).withValues(alpha: 0.5));
    }
    canvas.drawArc(Rect.fromCenter(center: f + Offset(0, s * 0.08), width: s * 0.22, height: s * 0.16), 0.3, math.pi - 0.6, false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = s * 0.06
          ..color = hexColor(0x4A2A55));
  }

  @override
  bool shouldRepaint(covariant _AvatarPainter old) => old.seed != seed || old.ring != ring;
}

/// 🔥 n — the streak badge (greyed when the streak is 0).
class StreakBadge extends StatelessWidget {
  const StreakBadge({super.key, required this.n, this.big = false, this.atRisk = false});
  final int n;
  final bool big, atRisk;

  @override
  Widget build(BuildContext context) {
    final on = n > 0;
    return Semantics(
      label: '$n ${context.tr('streak')}',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: big ? 14 : 9, vertical: big ? 6 : 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: on ? const LinearGradient(colors: [Color(0xFFFFB86B), Color(0xFFFF6FA8)]) : null,
          color: on ? null : Colors.white.withValues(alpha: 0.8),
          boxShadow: on ? [BoxShadow(color: const Color(0xFFFF8F6B).withValues(alpha: 0.45), blurRadius: big ? 16 : 8)] : null,
        ),
        child: Text('${on ? '🔥' : '🌱'} $n${atRisk ? ' ⏳' : ''}',
            style: TextStyle(fontSize: big ? 20 : 13, fontWeight: FontWeight.w900, color: on ? Colors.white : const Color(0xFF78648A))),
      ),
    );
  }
}
