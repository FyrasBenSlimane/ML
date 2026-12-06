import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:neuroscan/widgets/fx3d.dart' show celebrate;

import 'check_screen.dart';
import 'ryma_fx.dart';
import 'ryma_i18n.dart';
import 'ryma_music.dart';
import 'ryma_social.dart';
import 'ryma_state.dart';
import 'ryma_ui.dart';
import 'ryma_widgets.dart';

/// RYMA'S PART — visiting a garden: mine ([friend] == null) or a friend's. Her last 12 months as a flower bed
/// (bloomed = self-check done, resting bud = not that month — never a red cross, ice flower = a streak freeze), her 🔥,
/// our shared 🔥, and gentle hellos to send. Only the alias and the generated avatar are ever shown.
class GardenVisitScreen extends StatelessWidget {
  const GardenVisitScreen({super.key, this.friend});
  final PinkyFriend? friend;

  @override
  Widget build(BuildContext context) {
    return PinkyPage(
      titleKey: friend == null ? 'myGarden' : 'herGarden',
      builder: (context) => ListenableBuilder(
        listenable: PinkyPromiseStore.instance,
        builder: (context, _) {
          final s = PinkyPromiseStore.instance;
          final f = friend;
          final seed = f?.seed ?? s.mySeed;
          final months = f?.months ?? s.months;
          final streak = streakOf(months);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            GlassCard(
              gradient: RymaColors.hero,
              child: Column(children: [
                PinkyAvatar(seed: seed, size: 96, ring: f == null),
                const SizedBox(height: 10),
                Text(aliasOf(context, seed), textAlign: TextAlign.center, style: RymaText.title.copyWith(fontSize: 22)),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                  StreakBadge(n: streak, big: true, atRisk: !months.last),
                  if (f != null) StatusPill('🔥 ${s.togetherStreak(f)} ${context.tr('together')}', color: RymaColors.rose),
                ]),
              ]),
            ),
            GlassCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.tr(f == null ? 'myFlowers' : 'herFlowers'), style: RymaText.headline),
                const SizedBox(height: 10),
                FlowerBed(months: months, frozen: f == null ? s.frozen : const {}),
              ]),
            ),
            if (f == null && !s.keptThisMonth)
              Center(
                child: PrimaryButton(
                  label: context.tr('doCheck'),
                  icon: Icons.local_florist_rounded,
                  onTap: () => Navigator.of(context).push(softRoute(const CheckScreen())),
                ),
              ),
            if (f != null)
              GlassCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.tr('sendHello'), style: RymaText.headline),
                  const SizedBox(height: 12),
                  for (var k = 0; k < 3; k++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: [RymaColors.roseSoft, RymaColors.lilacSoft, RymaColors.peachSoft][k],
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            RymaSfx.hello();
                            // TODO(integration): deliver through the team's notifications (FullaStore → API).
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              behavior: SnackBarBehavior.floating,
                              backgroundColor: RymaColors.ink,
                              content: Text('${context.tr('nudgeSent')} ${aliasOf(context, f.seed)} 💌'),
                            ));
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            child: Row(children: [
                              Expanded(child: Text(context.tr('hello$k'), style: RymaText.body.copyWith(fontWeight: FontWeight.w700))),
                              const Icon(Icons.send_rounded, size: 18, color: RymaColors.rose),
                            ]),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}

/// The last 12 months as flowers in little pots (most recent last), gently swaying.
class FlowerBed extends StatefulWidget {
  const FlowerBed({super.key, required this.months, this.frozen = const {}, this.compact = false});
  final List<bool> months;
  final Set<int> frozen;

  /// Smaller pots and no explanation line (inside the profile).
  final bool compact;

  @override
  State<FlowerBed> createState() => _FlowerBedState();
}

class _FlowerBedState extends State<FlowerBed> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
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
    final now = DateTime.now().month;
    final m = widget.months;
    final w = widget.compact ? 44.0 : 54.0;
    String month(int i) => context.tr('m${(now - (m.length - 1 - i) - 1) % 12 + 1}');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 4, runSpacing: 8, alignment: WrapAlignment.center, children: [
        for (var i = 0; i < m.length; i++)
          Semantics(
            label: '${month(i)}: ${widget.frozen.contains(i) ? '🧊' : context.tr(m[i] ? 'bloomed' : 'resting')}',
            excludeSemantics: true,
            child: SizedBox(
              width: w,
              child: Column(children: [
                SizedBox(
                  height: w * 1.1,
                  width: w,
                  child: AnimatedBuilder(
                    animation: _clock,
                    builder: (context, _) => CustomPaint(
                      painter: _PotPainter(m[i], i, _clock.value, current: i == m.length - 1, frozen: widget.frozen.contains(i), scale: w / 54),
                    ),
                  ),
                ),
                Text(month(i), style: RymaText.caption.copyWith(fontSize: 10.5, color: i == m.length - 1 ? RymaColors.rose : RymaColors.sub)),
              ]),
            ),
          ),
      ]),
      if (!widget.compact) ...[
        const SizedBox(height: 10),
        Text(context.tr('restingHint'), style: RymaText.caption),
      ],
    ]);
  }
}

class _PotPainter extends CustomPainter {
  _PotPainter(this.bloomed, this.i, this.t, {required this.current, this.frozen = false, this.scale = 1});
  final bool bloomed, current, frozen;
  final int i;
  final double t, scale;

  static const _cols = [0xFF8FC2, 0xC9B8FF, 0x7CC8F0, 0xFFB86B, 0xF5A3E0, 0x8FD9B6];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(scale);
    final base = Offset(size.width / scale / 2, size.height / scale);
    final sway = math.sin(t * 2 * math.pi + i) * 2.5;
    canvas.drawRRect(
        RRect.fromRectAndCorners(Rect.fromLTRB(base.dx - 13, base.dy - 14, base.dx + 13, base.dy),
            topLeft: const Radius.circular(3), topRight: const Radius.circular(3), bottomLeft: const Radius.circular(8), bottomRight: const Radius.circular(8)),
        Paint()..color = hexColor(current ? 0xFFCFE3 : 0xF4E4F1));
    final top = base + Offset(sway, -14 - (bloomed ? 30 : 20));
    canvas.drawLine(base - const Offset(0, 14), top,
        Paint()
          ..color = hexColor(0x8FCFB0)
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round);
    canvas.drawOval(Rect.fromCenter(center: base + Offset(6 + sway / 2, -25), width: 11, height: 5.5), Paint()..color = hexColor(0xA8E6CF));
    if (frozen) {
      canvas.drawCircle(top, 13, Paint()
        ..color = hexColor(0xBDEFFF).withValues(alpha: 0.6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
      drawStar(canvas, top, 11, Paint()..color = hexColor(0x9FDDF5));
      drawStar(canvas, top, 7, Paint()..color = Colors.white, angle: math.pi / 4);
    } else if (bloomed) {
      drawFlower(canvas, top, 12, hexColor(_cols[i % _cols.length]), glow: 0.8, spin: t * 0.6);
      if ((t * 6 + i) % 6 < 0.8) drawStar(canvas, top + const Offset(12, -10), 3.5, Paint()..color = Colors.white);
    } else {
      // a resting bud: closed and soft, with three sleepy dots
      drawFlower(canvas, top, 8, hexColor(0xE9D7E6), open: 0.05);
      for (var k = 0; k < 3; k++) {
        final ph = (t * 2 + k / 3) % 1;
        canvas.drawCircle(top + Offset(8 + k * 3.5, -8 - ph * 10), 1.6 * (1 - ph) + 0.4, Paint()..color = hexColor(0xC8B6D2).withValues(alpha: 1 - ph));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PotPainter old) => old.t != t || old.bloomed != bloomed || old.frozen != frozen;
}

/// The bloom moment: a big flower opens, the 🔥 grows, a sparkle sound and confetti.
Future<void> showBloom(BuildContext context) {
  RymaSfx.bloom();
  celebrate(context);
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0xFF34203F).withValues(alpha: 0.25),
    builder: (_) => RymaLocalized(builder: (context) => const _BloomDialog()),
  );
}

class _BloomDialog extends StatefulWidget {
  const _BloomDialog();

  @override
  State<_BloomDialog> createState() => _BloomDialogState();
}

class _BloomDialogState extends State<_BloomDialog> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..forward();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = PinkyPromiseStore.instance;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: GlassCard(
          color: Colors.white,
          padding: const EdgeInsets.all(22),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              height: 180,
              width: 220,
              child: AnimatedBuilder(
                animation: _a,
                builder: (context, _) => CustomPaint(painter: _BigBloomPainter(Curves.elasticOut.transform(_a.value.clamp(0.0, 1.0)), _a.value)),
              ),
            ),
            Text(context.tr('keptBanner'), textAlign: TextAlign.center, style: RymaText.title),
            const SizedBox(height: 12),
            StreakBadge(n: s.myStreak, big: true),
            const SizedBox(height: 18),
            PrimaryButton(label: '💗', expand: true, onTap: () => Navigator.of(context).pop()),
          ]),
        ),
      ),
    );
  }
}

class _BigBloomPainter extends CustomPainter {
  _BigBloomPainter(this.open, this.t);
  final double open, t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(const Offset(0, 6));
    for (var k = 0; k < 10; k++) {
      final a = k / 10 * 2 * math.pi + t * 2;
      drawStar(canvas, c + Offset(math.cos(a), math.sin(a)) * 80 * open, 7 * (1 - (t - 0.5).abs()), Paint()..color = hexColor([0xFFE3A3, 0xFFB3D6, 0xD9C2FF, 0xBDEFFF][k % 4]));
    }
    drawFlower(canvas, c, 58 * (0.3 + 0.7 * open), hexColor(0xFF8FC2), open: open.clamp(0.0, 1.0), glow: 1, spin: t * 0.5);
  }

  @override
  bool shouldRepaint(covariant _BigBloomPainter old) => old.open != open || old.t != t;
}
