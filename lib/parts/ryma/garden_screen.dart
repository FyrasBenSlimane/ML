import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:neuroscan/theme.dart';

import 'garden_painter.dart';
import 'court_screen.dart';
import 'gates_screen.dart';
import 'mammo_screen.dart';
import 'promise_screen.dart';
import 'quinze.dart';
import 'result_screen.dart';
import 'ryma_i18n.dart';
import 'ryma_music.dart';
import 'ryma_widgets.dart';

/// RYMA'S PART — the fairy oasis garden you land in on Planet Pinky Promise.
/// Quinze welcomes the visitor; glowing lanterns lead to the corners of the garden (built in Stage 6).
class PinkyGarden extends StatefulWidget {
  const PinkyGarden({super.key});

  @override
  State<PinkyGarden> createState() => _PinkyGardenState();
}

/// A lantern = a corner of the garden: (text key, emoji, position in the scene).
typedef _Spot = (String, String, Offset Function(GardenLayout));

final _spots = <_Spot>[
  ('spotPromise', '🤙', (L) => L.treePos - Offset(L.islandW * 0.3, L.islandW * 0.3)),
  ('spotCourt', '⚖️', (L) => L.gazeboPos - Offset(0, L.islandW * 0.27)),
  ('spotGates', '🗝️', (L) => L.farIslands[1] - Offset(0, L.farW * 0.32)),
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
    _clock.dispose();
    RymaMusic.stop();
    super.dispose();
  }

  /// Quinze "talks" for a moment each time she says something new.
  void _say() {
    setState(() => _talking = true);
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _talking = false);
    });
  }

  void _next() {
    setState(() => _line = _line >= _lines.length ? 0 : _line + 1);
    if (_line < _lines.length) _say();
  }

  static final _pages = <String, Widget Function()>{
    'spotPromise': () => const PromiseScreen(),
    'spotMammo': () => const MammoScreen(),
    'spotResult': () => const ResultScreen(),
    'spotCourt': () => const CourtScreen(),
    'spotGates': () => const GatesScreen(),
  };

  void _lantern(String key) => Navigator.of(context).push(softRoute(_pages[key]!()));

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Scaffold(
      backgroundColor: const Color(0xFFF4C4E4),
      body: RymaLocalized(
        builder: (context) => LayoutBuilder(builder: (context, box) {
          final L = GardenLayout(box.biggest);
          final q = (box.biggest.shortestSide * 0.24).clamp(96.0, 150.0);
          final text = _line < _lines.length ? context.tr(_lines[_line]) : null;
          return Stack(children: [
            Positioned.fill(
              child: RepaintBoundary(child: CustomPaint(painter: GardenPainter(_scene, _clock, frozenAt: still ? 30 : null))),
            ),
            for (final (key, emoji, at) in _spots)
              _Lantern(
                  clock: _clock,
                  // keep every lantern on screen, below the top bar
                  center: Offset(at(L).dx.clamp(64.0, box.maxWidth - 64), at(L).dy.clamp(96.0, box.maxHeight - 140)),
                  emoji: emoji,
                  label: context.tr(key),
                  onTap: () => _lantern(key),
                  still: still),
            // Quinze and her speech bubble (bottom-start corner)
            PositionedDirectional(
              start: 6,
              bottom: 4,
              child: GestureDetector(onTap: _next, child: Quinze(size: q, talking: _talking)),
            ),
            if (text != null)
              PositionedDirectional(
                start: q * 0.92,
                bottom: q * 0.58,
                end: 16,
                child: Align(
                  alignment: AlignmentDirectional.bottomStart,
                  child: GestureDetector(onTap: _next, child: _Bubble(text: text, hint: context.tr('tapMe'))),
                ),
              ),
            // (positioned too: a non-positioned child would make the whole stack only as tall as the bar)
            Positioned(
                top: 0, left: 0, right: 0, child: SafeArea(child: PinkyTopBar(title: context.tr('garden')))),
          ]);
        }),
      ),
    );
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
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(colors: [Color(0xFFFFFFFF), Color(0xFFFFD6EA), Color(0xFFFFA8CF)], stops: [0, 0.55, 1]),
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [BoxShadow(color: const Color(0xFFFF8FC2).withValues(alpha: 0.75), blurRadius: 22, spreadRadius: 2)],
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 22)),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(20)),
                child: Text(label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: NsColors.ink)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
