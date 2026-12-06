import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/fx3d.dart' show celebrate;

import 'friends_screen.dart';
import 'ryma_fx.dart';
import 'ryma_i18n.dart';
import 'ryma_social.dart';
import 'ryma_state.dart';
import 'ryma_widgets.dart';

/// RYMA'S PART — « Ma promesse »: the pinky-promise ritual, my little promises, and my friends' garden
/// (the friends' garden itself lives in friends_screen.dart).
class PromiseScreen extends StatelessWidget {
  const PromiseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PinkyPage(
      titleKey: 'spotPromise',
      builder: (context) => ListenableBuilder(
        listenable: PinkyPromiseStore.instance,
        builder: (context, _) {
          final s = PinkyPromiseStore.instance;
          return Column(children: [
            RichaSays(text: context.tr('promiseIntro'), voice: 'promiseIntro'),
            SoftCard(child: _PinkyRitual(done: s.promised)),
            SoftCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SectionTitle(context.tr('myPromises')),
                for (var i = 0; i < 4; i++)
                  _PromiseRow(text: context.tr('p${i + 1}'), on: s.promises.contains(i), onTap: () => s.togglePromise(i)),
              ]),
            ),
            SoftCard(
              padding: EdgeInsets.zero,
              child: InkWell(
                borderRadius: BorderRadius.circular(26),
                onTap: () => Navigator.of(context).push(softRoute(const FriendsScreen())),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    const Text('🌷', style: TextStyle(fontSize: 28)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(context.tr('circle'), style: const TextStyle(fontWeight: FontWeight.w900, color: NsColors.ink, fontSize: 16)),
                        Text(context.tr('circleHint'), style: const TextStyle(color: NsColors.sub, height: 1.3)),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    StreakBadge(n: s.myStreak, atRisk: !s.keptThisMonth),
                  ]),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- the ritual

class _PinkyRitual extends StatefulWidget {
  const _PinkyRitual({required this.done});
  final bool done;

  @override
  State<_PinkyRitual> createState() => _PinkyRitualState();
}

class _PinkyRitualState extends State<_PinkyRitual> with TickerProviderStateMixin {
  late final AnimationController _hold = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))
    ..addStatusListener((st) {
      if (st == AnimationStatus.completed && !PinkyPromiseStore.instance.promised) {
        PinkyPromiseStore.instance.makePromise();
        celebrate(context);
      }
    });
  late final AnimationController _idle = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();

  @override
  void initState() {
    super.initState();
    if (widget.done) _hold.value = 1;
  }

  @override
  void dispose() {
    _hold.dispose();
    _idle.dispose();
    super.dispose();
  }

  void _press() {
    if (!PinkyPromiseStore.instance.promised) _hold.forward();
  }

  void _release() {
    if (!PinkyPromiseStore.instance.promised) _hold.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final done = PinkyPromiseStore.instance.promised;
    return Semantics(
      button: true,
      label: context.tr(done ? 'promised' : 'holdToPromise'),
      excludeSemantics: true,
      onTap: () => _hold.animateTo(1, duration: const Duration(milliseconds: 600)),
      child: GestureDetector(
        onTapDown: (_) => _press(),
        onTapUp: (_) => _release(),
        onTapCancel: _release,
        child: Column(children: [
          SizedBox(
            height: 190,
            width: double.infinity,
            child: AnimatedBuilder(
              animation: Listenable.merge([_hold, _idle]),
              builder: (context, _) => CustomPaint(painter: _PinkyPainter(Curves.easeInOut.transform(_hold.value), _idle.value)),
            ),
          ),
          AnimatedBuilder(
            animation: _hold,
            builder: (context, _) => Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                gradient: LinearGradient(colors: [
                  Color.lerp(const Color(0xFFFFE3EF), const Color(0xFFFF8FC2), _hold.value)!,
                  Color.lerp(const Color(0xFFF1E4FB), const Color(0xFFC9B8FF), _hold.value)!,
                ]),
              ),
              child: Text(context.tr(done ? 'promised' : 'holdToPromise'),
                  style: TextStyle(fontWeight: FontWeight.w800, color: _hold.value > 0.6 ? Colors.white : NsColors.ink)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Two pastel mittens whose little fingers reach for each other and hook together (p: 0 → 1).
class _PinkyPainter extends CustomPainter {
  _PinkyPainter(this.p, this.idle);
  final double p, idle;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.62);
    final u = math.min(size.width / 2.6, size.height * 0.85);
    final gap = u * (0.62 - 0.36 * p);
    final bob = math.sin(idle * 2 * math.pi) * 3;
    for (final side in [-1.0, 1.0]) {
      final col = hexColor(side < 0 ? 0xFFB3D6 : 0xD9C2FF);
      final fist = c + Offset(side * gap, u * 0.18 + bob * side);
      // sleeve
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: fist + Offset(side * u * 0.32, u * 0.16), width: u * 0.34, height: u * 0.36),
              Radius.circular(u * 0.1)),
          Paint()..color = Color.lerp(col, Colors.white, 0.45)!);
      // mitten
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: fist, width: u * 0.46, height: u * 0.4), Radius.circular(u * 0.18)),
          Paint()..shader = ui.Gradient.radial(fist - Offset(u * 0.08, u * 0.1), u * 0.4, [Colors.white, col]));
      // the little finger: rises from the inner top corner, curls towards the other one, hooks at p = 1
      final base = fist + Offset(-side * u * 0.17, -u * 0.12);
      final tip = c + Offset(-side * u * 0.02 * (1 - p) + side * u * 0.05 * p, -u * (0.18 + 0.12 * (1 - p)));
      final ctrl = Offset((base.dx + tip.dx) / 2 - side * u * 0.05, tip.dy - u * 0.12 * (1 - p) + u * 0.02);
      final finger = Path()
        ..moveTo(base.dx, base.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, tip.dx, tip.dy);
      if (p > 0.85) {
        // hook: the tip curls down, interlocking with the other little finger
        final hook = tip + Offset(side * u * 0.07, u * 0.08);
        finger.quadraticBezierTo(tip.dx + side * u * 0.09, tip.dy - u * 0.02, hook.dx, hook.dy);
      }
      canvas.drawPath(
          finger,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = u * 0.11
            ..color = Color.lerp(col, hexColor(0xE2457F), 0.25)!);
      canvas.drawPath(
          finger,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = u * 0.07
            ..color = col);
    }
    // a heart blooms above the promise
    final h = Curves.elasticOut.transform(((p - 0.8) / 0.2).clamp(0.0, 1.0));
    if (h > 0) {
      final hc = c - Offset(0, u * (0.62 + 0.04 * math.sin(idle * 2 * math.pi)));
      final s = u * 0.22 * h;
      canvas.drawCircle(hc, s * 1.4,
          Paint()
            ..color = hexColor(0xFF8FC2).withValues(alpha: 0.45)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.6));
      canvas.drawPath(
          Path()
            ..moveTo(hc.dx, hc.dy + s * 0.7)
            ..cubicTo(hc.dx - s * 1.3, hc.dy - s * 0.1, hc.dx - s * 0.6, hc.dy - s * 1.0, hc.dx, hc.dy - s * 0.35)
            ..cubicTo(hc.dx + s * 0.6, hc.dy - s * 1.0, hc.dx + s * 1.3, hc.dy - s * 0.1, hc.dx, hc.dy + s * 0.7),
          Paint()..shader = ui.Gradient.radial(hc - Offset(s * 0.3, s * 0.4), s * 1.3, [hexColor(0xFFE3EF), hexColor(0xE2457F)]));
      for (var k = 0; k < 6; k++) {
        final a = k / 6 * 2 * math.pi + idle * 2 * math.pi * 0.2;
        drawStar(canvas, hc + Offset(math.cos(a), math.sin(a)) * s * 2.1, s * 0.28 * (0.6 + 0.4 * math.sin(idle * 12 + k)),
            Paint()..color = Colors.white);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PinkyPainter old) => old.p != p || old.idle != idle;
}

// ---------------------------------------------------------------- my little promises

class _PromiseRow extends StatelessWidget {
  const _PromiseRow({required this.text, required this.on, required this.onTap});
  final String text;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: on,
      button: true,
      label: text,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
          child: Row(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? const Color(0xFFFF8FC2) : Colors.white,
                border: Border.all(color: const Color(0xFFFFB3D6), width: 2),
              ),
              child: on ? const Text('🌸', style: TextStyle(fontSize: 15)) : null,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 15, color: NsColors.ink, fontWeight: FontWeight.w600))),
          ]),
        ),
      ),
    );
  }
}
