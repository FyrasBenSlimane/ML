import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:neuroscan/theme.dart';

import 'check_screen.dart';
import 'friends_screen.dart';
import 'garden_painter.dart';
import 'mammo_screen.dart';
import 'profile_screen.dart';
import 'promise_screen.dart';
import 'result_screen.dart';
import 'richa.dart';
import 'richa_voice.dart';
import 'ryma_i18n.dart';
import 'ryma_music.dart';
import 'ryma_social.dart';
import 'ryma_state.dart';
import 'ryma_widgets.dart';

/// RYMA'S PART — the fairy oasis garden you land in on Planet Pinky Promise (patient side).
/// Richa flies over her corner and guides; glowing lanterns lead to the corners of the garden; the top bar
/// carries my 🔥 streak and my avatar (→ profile). Nothing medical or scary here.
class PinkyGarden extends StatefulWidget {
  const PinkyGarden({super.key});

  @override
  State<PinkyGarden> createState() => _PinkyGardenState();
}

/// A lantern = a corner of the garden: (text key, emoji, position in the scene).
typedef _Spot = (String, String, Offset Function(GardenLayout));

final _spots = <_Spot>[
  ('spotCheck', '🖐️', (L) => L.treePos - Offset(L.islandW * 0.3, L.islandW * 0.3)),
  ('spotFriends', '🌷', (L) => L.gazeboPos - Offset(0, L.islandW * 0.27)),
  ('spotPromise', '🤙', (L) => L.farIslands[1] - Offset(0, L.farW * 0.32)),
  ('spotMammo', '🌸', (L) => L.pondC - Offset(L.pondW * 0.3, L.pondH * 1.6)),
  ('spotResult', '💌', (L) => L.pondC + Offset(L.pondW * 0.3, -L.pondH * 1.6)),
];

const _lines = ['q1', 'q2', 'q3', 'q4', 'q5'];

class _PinkyGardenState extends State<PinkyGarden> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(minutes: 10));
  final _scene = GardenScene();
  int _line = 0; // index in _lines; _lines.length = bubble closed
  bool _talking = true;

  @override
  void initState() {
    super.initState();
    _say();
  }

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
    if (_lines.contains(RichaVoice.speaking.value)) RichaVoice.stop();
    _clock.dispose();
    super.dispose();
  }

  /// Richa says each new line aloud (RichaVoice); with her voice off she just "talks" for a moment.
  void _say() {
    RichaVoice.say(_lines[_line]);
    setState(() => _talking = true);
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _talking = false);
    });
  }

  void _next() {
    RymaSfx.pop();
    setState(() => _line = _line >= _lines.length ? 0 : _line + 1);
    if (_line < _lines.length) {
      _say();
    } else {
      RichaVoice.stop(); // bubble closed
    }
  }

  static final _pages = <String, Widget Function()>{
    'spotCheck': () => const CheckScreen(),
    'spotFriends': () => const FriendsScreen(),
    'spotPromise': () => const PromiseScreen(),
    'spotMammo': () => const MammoScreen(),
    'spotResult': () => const ResultScreen(),
  };

  void _open(Widget page) {
    RymaSfx.pop();
    Navigator.of(context).push(softRoute(page));
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Scaffold(
      backgroundColor: const Color(0xFFF4C4E4),
      body: RymaLocalized(
        builder: (context) => LayoutBuilder(builder: (context, box) {
          final L = GardenLayout(box.biggest);
          final q = (box.biggest.shortestSide * 0.3).clamp(120.0, 190.0);
          final text = _line < _lines.length ? context.tr(_lines[_line]) : null;
          return Stack(children: [
            Positioned.fill(
              child: RepaintBoundary(child: CustomPaint(painter: GardenPainter(_scene, _clock, frozenAt: still ? 30 : null))),
            ),
            for (final (key, emoji, at) in _spots)
              _Lantern(
                  clock: _clock,
                  // keep every lantern on screen, below the top bar
                  center: Offset(at(L).dx.clamp(64.0, box.maxWidth - 64), at(L).dy.clamp(120.0, box.maxHeight - 160)),
                  emoji: emoji,
                  label: context.tr(key),
                  onTap: () => _open(_pages[key]!()),
                  still: still),
            // Richa flies a slow loop over her corner, with her speech bubble
            AnimatedBuilder(
              animation: _clock,
              builder: (context, child) {
                final t = still ? 0.0 : _clock.value * 600;
                return PositionedDirectional(
                  start: 4 + 22 * (1 + math.sin(t * 0.35)),
                  bottom: 8 + 16 * (1 + math.sin(t * 0.7)),
                  child: child!,
                );
              },
              child: GestureDetector(
                  onTap: _next,
                  child: ValueListenableBuilder<String?>(
                    valueListenable: RichaVoice.speaking,
                    builder: (context, line, _) => Richa(size: q, talking: _talking || _lines.contains(line)),
                  )),
            ),
            if (text != null)
              PositionedDirectional(
                start: q * 0.95,
                bottom: q * 0.62,
                end: 16,
                child: Align(
                  alignment: AlignmentDirectional.bottomStart,
                  child: GestureDetector(onTap: _next, child: _Bubble(text: text, hint: context.tr('tapMe'))),
                ),
              ),
            // (positioned too: a non-positioned child would make the whole stack only as tall as the bar)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: ListenableBuilder(
                  listenable: PinkyPromiseStore.instance,
                  builder: (context, _) => _GardenBar(onProfile: () => _open(const ProfileScreen())),
                ),
              ),
            ),
          ]);
        }),
      ),
    );
  }
}

/// Top of the garden: back · title · 🔥 streak · music · languages · my avatar (→ profile), and the ⏳ reminder.
class _GardenBar extends StatelessWidget {
  const _GardenBar({required this.onProfile});
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    final s = PinkyPromiseStore.instance;
    final narrow = MediaQuery.sizeOf(context).width < 560;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(children: [
          GlassButton(
            tooltip: context.tr('back'),
            icon: Directionality.of(context) == TextDirection.rtl ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded,
            onTap: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: narrow
                ? const SizedBox()
                : Text(context.tr('garden'),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: NsColors.ink, shadows: [
                      Shadow(color: Colors.white, blurRadius: 12),
                    ])),
          ),
          StreakBadge(n: s.myStreak, atRisk: !s.keptThisMonth),
          const SizedBox(width: 8),
          if (RymaMusic.supported) ...[
            ValueListenableBuilder<bool>(
              valueListenable: RymaMusic.playing,
              builder: (context, on, _) => GlassButton(
                tooltip: context.tr('music'),
                icon: on ? Icons.music_note_rounded : Icons.music_off_rounded,
                glow: on,
                onTap: RymaMusic.toggle,
              ),
            ),
            const SizedBox(width: 8),
          ],
          if (!narrow) ...[const LangSwitcher(dark: true), const SizedBox(width: 8)],
          Tooltip(
            message: context.tr('profile'),
            child: Semantics(
              button: true,
              label: context.tr('profile'),
              child: GestureDetector(
                onTap: onProfile,
                child: Stack(clipBehavior: Clip.none, children: [
                  PinkyAvatar(seed: s.mySeed, size: 46, ring: true),
                  if (s.freshHellos > 0)
                    PositionedDirectional(
                      top: -2,
                      end: -2,
                      child: Container(
                        width: 18,
                        height: 18,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: NsColors.pink, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                        child: Text('${s.freshHellos}', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ]),
      ),
      if (narrow) const LangSwitcher(dark: true),
      if (!s.keptThisMonth)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(20)),
            child: Text(context.tr('streakRisk').replaceAll('{n}', '${s.daysLeft}'),
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: NsColors.ink)),
          ),
        ),
    ]);
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, required this.hint});
  final String text, hint;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        transitionBuilder: (child, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(a), child: child)),
        child: Container(
          key: ValueKey(text),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.94),
            borderRadius: const BorderRadiusDirectional.only(
              topStart: Radius.circular(22), topEnd: Radius.circular(22), bottomEnd: Radius.circular(22), bottomStart: Radius.circular(6),
            ).resolve(Directionality.of(context)),
            border: Border.all(color: const Color(0xFFFFC4DC), width: 2),
            boxShadow: [BoxShadow(color: const Color(0xFFE2457F).withValues(alpha: 0.18), blurRadius: 16, offset: const Offset(0, 6))],
          ),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: const TextStyle(fontSize: 15.5, height: 1.35, color: NsColors.ink, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('• • •  $hint', style: const TextStyle(fontSize: 11, color: NsColors.sub)),
          ]),
        ),
      ),
    );
  }
}

/// A glowing lantern floating over a corner of the garden.
class _Lantern extends StatelessWidget {
  const _Lantern({required this.clock, required this.center, required this.emoji, required this.label, required this.onTap, required this.still});
  final Animation<double> clock;
  final Offset center;
  final String emoji, label;
  final VoidCallback onTap;
  final bool still;

  @override
  Widget build(BuildContext context) {
    const w = 120.0;
    return Positioned(
      left: center.dx - w / 2,
      top: center.dy - 28,
      width: w,
      child: AnimatedBuilder(
        animation: clock,
        builder: (context, child) {
          final t = still ? 0.0 : clock.value * 600;
          final ph = center.dx * 0.01;
          return Transform.translate(offset: Offset(0, math.sin(t * 1.2 + ph) * 5), child: child);
        },
        child: Semantics(
          button: true,
          label: label,
          excludeSemantics: true, // the visible label is already the accessible name
          child: GestureDetector(
            onTap: onTap,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 50,
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(colors: [Color(0xFFFFFFFF), Color(0xFFFFD6EA), Color(0xFFFFA8CF)], stops: [0, 0.55, 1]),
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [BoxShadow(color: const Color(0xFFFF8FC2).withValues(alpha: 0.75), blurRadius: 22, spreadRadius: 2)],
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 23)),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(20)),
                child: Text(label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: NsColors.ink)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
