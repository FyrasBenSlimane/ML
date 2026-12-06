import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/fx3d.dart' show celebrate;

import 'ryma_fx.dart';
import 'ryma_i18n.dart';
import 'ryma_widgets.dart';

/// RYMA'S PART — « Les six portes enchantées »: the professor's six points (business objectives, problem,
/// methodology, algorithms & models, data, results). Each gate opens with a quick cute question and blooms
/// open on the key points of the project.

/// (title, emoji, question, options, index of the right answer, key points, colour)
typedef _Gate = (String, String, String, List<String>, int, List<String>, int);

const _gates = <_Gate>[
  ('g1t', '🎯', 'g1q', ['g1o1', 'g1o2', 'g1o3'], 0, ['g1b1', 'g1b2', 'g1b3'], 0xFF8FC2),
  ('g2t', '❓', 'g2q', ['22', '50', '78'], 2, ['g2b1', 'g2b2', 'g2b3'], 0xE7B4FF),
  ('g3t', '🧭', 'g3q', ['g3o2', 'L9(3⁴)', 'g3o3'], 1, ['g3b1', 'g3b2', 'g3b3'], 0xFFBE9C),
  ('g4t', '🧠', 'g4q', ['KNN', 'Dummy', 'g4o1'], 2, ['g4b1', 'g4b2', 'g4b3'], 0xA8E6CF),
  ('g5t', '🗂️', 'g5q', ['g5o2', 'g5o1', 'g5o3'], 1, ['g5b1', 'g5b2', 'g5b3'], 0xC9B8FF),
  ('g6t', '🏆', 'g6q', ['4', '28', '90'], 1, ['g6b1', 'g6b2', 'g6b3'], 0xFFB3D6),
];

class GatesScreen extends StatefulWidget {
  const GatesScreen({super.key});

  @override
  State<GatesScreen> createState() => _GatesScreenState();
}

class _GatesScreenState extends State<GatesScreen> {
  final Set<int> _open = {};

  Future<void> _ask(int i) async {
    final (title, emoji, q, options, right, _, color) = _gates[i];
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => RymaLocalized(builder: (context) => _Question(title: title, emoji: emoji, q: q, options: options, right: right, color: color)),
    );
    if (ok != true || !mounted) return;
    setState(() => _open.add(i));
    celebrate(context);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (mounted) _show(i);
  }

  void _show(int i) {
    final (title, emoji, _, _, _, points, color) = _gates[i];
    showDialog<void>(
      context: context,
      builder: (_) => RymaLocalized(
        builder: (context) => Dialog(
          backgroundColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SoftCard(
              tint: Color.lerp(Colors.white, hexColor(color), 0.12)!,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$emoji ${context.tr(title)}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: NsColors.ink)),
                const SizedBox(height: 12),
                for (final k in points)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('🌸 ', style: TextStyle(fontSize: 15)),
                      Expanded(child: Text(context.tr(k), style: const TextStyle(fontSize: 15.5, height: 1.45, color: NsColors.ink))),
                    ]),
                  ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.tr('back'))),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PinkyPage(
      titleKey: 'gatesTitle',
      maxWidth: 900,
      builder: (context) => Column(children: [
        RichaSays(text: context.tr(_open.length == 6 ? 'allOpen' : 'gatesHint'), voice: _open.length == 6 ? 'allOpen' : 'gatesHint'),
        Text('${_open.length} / 6 ${context.tr('gatesOpen')}', style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
        const SizedBox(height: 12),
        Wrap(spacing: 14, runSpacing: 14, alignment: WrapAlignment.center, children: [
          for (var i = 0; i < _gates.length; i++)
            _GateTile(
              title: context.tr(_gates[i].$1),
              emoji: _gates[i].$2,
              color: hexColor(_gates[i].$7),
              open: _open.contains(i),
              onTap: () => _open.contains(i) ? _show(i) : _ask(i),
            ),
        ]),
      ]),
    );
  }
}

class _Question extends StatefulWidget {
  const _Question({required this.title, required this.emoji, required this.q, required this.options, required this.right, required this.color});
  final String title, emoji, q;
  final List<String> options;
  final int right, color;

  @override
  State<_Question> createState() => _QuestionState();
}

class _QuestionState extends State<_Question> {
  int? _wrong;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SoftCard(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${widget.emoji} ${context.tr(widget.title)}', style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.sub)),
            const SizedBox(height: 8),
            Text(context.tr(widget.q), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: NsColors.ink)),
            const SizedBox(height: 14),
            for (var i = 0; i < widget.options.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                      side: BorderSide(color: _wrong == i ? const Color(0xFFDE8028) : hexColor(widget.color), width: 2),
                      backgroundColor: Colors.white,
                    ),
                    onPressed: () => i == widget.right ? Navigator.of(context).pop(true) : setState(() => _wrong = i),
                    child: Text(context.tr(widget.options[i]), style: const TextStyle(fontWeight: FontWeight.w700, color: NsColors.ink, fontSize: 15)),
                  ),
                ),
              ),
            if (_wrong != null) Text(context.tr('almost'), style: const TextStyle(color: Color(0xFFDE8028), fontWeight: FontWeight.w800)),
          ]),
        ),
      ),
    );
  }
}

/// An enchanted gate: closed with a heart lock, then the doors swing aside and the arch blooms.
class _GateTile extends StatelessWidget {
  const _GateTile({required this.title, required this.emoji, required this.color, required this.open, required this.onTap});
  final String title, emoji;
  final Color color;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: title,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 170,
          child: Column(children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: open ? 1 : 0),
              duration: const Duration(milliseconds: 1100),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => SizedBox(height: 200, width: 170, child: CustomPaint(painter: _GatePainter(v, color, emoji))),
            ),
            const SizedBox(height: 6),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, color: NsColors.ink)),
          ]),
        ),
      ),
    );
  }
}

class _GatePainter extends CustomPainter {
  _GatePainter(this.open, this.color, this.emoji);
  final double open;
  final Color color;
  final String emoji;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final archRect = Rect.fromLTWH(w * 0.14, h * 0.08, w * 0.72, h * 0.86);
    final arch = Path()
      ..moveTo(archRect.left, archRect.bottom)
      ..lineTo(archRect.left, archRect.top + archRect.width / 2)
      ..arcToPoint(Offset(archRect.right, archRect.top + archRect.width / 2), radius: Radius.circular(archRect.width / 2))
      ..lineTo(archRect.right, archRect.bottom)
      ..close();
    // what lies behind the gate: a glowing garden
    canvas.drawPath(
        arch,
        Paint()
          ..shader = ui.Gradient.radial(archRect.center, archRect.height * 0.7,
              [Color.lerp(Colors.white, color, 0.2)!, Color.lerp(const Color(0xFFF1E4FB), color, 0.35 + 0.3 * open)!]));
    final tp = TextPainter(text: TextSpan(text: emoji, style: TextStyle(fontSize: 30 + 14 * open)), textDirection: TextDirection.ltr)..layout();
    tp.paint(canvas, archRect.center - Offset(tp.width / 2, tp.height / 2 - h * 0.05));
    // the two doors slide aside as the gate opens
    canvas.save();
    canvas.clipPath(arch);
    final doorW = archRect.width / 2 * (1 - 0.82 * open);
    final door = Paint()..shader = ui.Gradient.linear(archRect.topCenter, archRect.bottomCenter, [Colors.white, Color.lerp(Colors.white, color, 0.55)!]);
    canvas.drawRect(Rect.fromLTWH(archRect.left, archRect.top, doorW, archRect.height), door);
    canvas.drawRect(Rect.fromLTWH(archRect.right - doorW, archRect.top, doorW, archRect.height), door);
    final bar = Paint()
      ..color = Color.lerp(color, Colors.white, 0.2)!
      ..strokeWidth = 2;
    for (var k = 1; k < 4; k++) {
      final x1 = archRect.left + doorW * k / 4, x2 = archRect.right - doorW * k / 4;
      canvas.drawLine(Offset(x1, archRect.top), Offset(x1, archRect.bottom), bar);
      canvas.drawLine(Offset(x2, archRect.top), Offset(x2, archRect.bottom), bar);
    }
    canvas.restore();
    // heart lock, fading away
    if (open < 0.6) {
      final lc = Offset(w / 2, archRect.center.dy + h * 0.05);
      final s = w * 0.09;
      final a = 1 - open / 0.6;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: lc, width: s * 2, height: s * 1.7), Radius.circular(s * 0.4)),
          Paint()..color = hexColor(0xFFD36E).withValues(alpha: a));
      canvas.drawArc(Rect.fromCenter(center: lc - Offset(0, s * 0.9), width: s * 1.2, height: s * 1.3), math.pi, math.pi, false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.28
            ..color = hexColor(0xE5A93A).withValues(alpha: a));
      canvas.drawCircle(lc, s * 0.25, Paint()..color = hexColor(0xB9792A).withValues(alpha: a));
    }
    // frame + vines with flowers that bloom when it opens
    canvas.drawPath(
        arch,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.05
          ..color = Color.lerp(color, Colors.white, 0.35)!);
    final metrics = arch.computeMetrics().first;
    for (var k = 0; k < 9; k++) {
      final pos = metrics.getTangentForOffset(metrics.length * (0.06 + k * 0.08))!.position;
      drawFlower(canvas, pos, w * (0.035 + 0.035 * open), [hexColor(0xFF8FC2), hexColor(0xFFFFFF), color][k % 3],
          open: 0.3 + 0.7 * open, glow: open);
    }
    if (open > 0.5) {
      for (var k = 0; k < 5; k++) {
        final a = k / 5 * 2 * math.pi;
        drawStar(canvas, archRect.center + Offset(math.cos(a), math.sin(a)) * w * 0.3, w * 0.04 * (open - 0.5) * 2, Paint()..color = Colors.white);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GatePainter old) => old.open != open || old.color != color;
}
