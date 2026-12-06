import 'package:flutter/material.dart';

import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/space.dart';

import 'court_screen.dart';
import 'doctor_panel.dart';
import 'gates_screen.dart';
import 'onboarding.dart';
import 'pinky_home.dart';
import 'pinky_planet.dart';
import 'ryma_i18n.dart';
import 'ryma_state.dart';
import 'ryma_widgets.dart';

/// RYMA'S PART — sandbox: opens the Pinky Promise planet directly, without touching the home screen or
/// the other members' parts. Tap the planet to land: Richa's welcome the first time, then the home.
///   flutter run -t lib/parts/ryma/main_ryma.dart
void main() => runApp(const MaterialApp(
      title: 'Pinky Promise',
      debugShowCheckedModeBanner: false,
      home: PinkyPreview(),
    ));

class PinkyPreview extends StatefulWidget {
  const PinkyPreview({super.key});

  @override
  State<PinkyPreview> createState() => _PinkyPreviewState();
}

class _PinkyPreviewState extends State<PinkyPreview> with SingleTickerProviderStateMixin {
  /// The landing: the planet rushes towards you, a pink-white glow fills the screen, the garden appears.
  late final AnimationController _land = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void dispose() {
    _land.dispose();
    super.dispose();
  }

  Future<void> _goLand() async {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!still) await _land.forward(from: 0);
    if (!mounted) return;
    await Navigator.of(context).push(PageRouteBuilder<void>(
      transitionDuration: Duration(milliseconds: still ? 0 : 900),
      reverseTransitionDuration: const Duration(milliseconds: 500),
      pageBuilder: (_, _, _) => PinkyPromiseStore.instance.onboarded ? const PinkyHome() : const PinkyOnboarding(),
      transitionsBuilder: (_, a, _, child) => Stack(children: [
        child,
        IgnorePointer(child: FadeTransition(opacity: ReverseAnimation(a), child: const _Glow())),
      ]),
    ));
    _land.value = 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SpaceBackground(
        child: SafeArea(
          child: RymaLocalized(
            builder: (context) => LayoutBuilder(builder: (context, box) {
              final big = (box.biggest.shortestSide * 0.74).clamp(260.0, 600.0);
              return AnimatedBuilder(
                animation: _land,
                builder: (context, _) {
                  final a = Curves.easeInCubic.transform(_land.value);
                  return Stack(children: [
                    Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Transform.scale(
                          scale: 1 + a * 3.5,
                          child: Semantics(
                            button: true,
                            label: context.tr('land'),
                            child: GestureDetector(onTap: _goLand, child: PinkyPlanet(size: big)),
                          ),
                        ),
                        Opacity(opacity: 1 - a, child: const _Label()),
                        const SizedBox(height: 10),
                        Opacity(
                          opacity: 1 - a,
                          child: Text('✨ ${context.tr('land')} ✨',
                              style: const TextStyle(color: Color(0xFFF3DCEB), fontSize: 14, fontWeight: FontWeight.w600)),
                        ),
                      ]),
                    ),
                    const PositionedDirectional(top: 16, end: 16, child: LangSwitcher()),
                    // sandbox shortcut to the doctor panel (in Fulla it will live in the doctor space)
                    PositionedDirectional(
                      top: 16,
                      start: 16,
                      child: Opacity(
                        opacity: 1 - a,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          TextButton.icon(
                            style: TextButton.styleFrom(foregroundColor: const Color(0xFFF3DCEB)),
                            onPressed: () => Navigator.of(context).push(softRoute(const PinkyDoctorPage())),
                            icon: const Icon(Icons.medical_services_rounded),
                            label: Text(context.tr('doctorSpace')),
                          ),
                          // for the class only (not part of the patient's garden): the paper on trial, the six points
                          PopupMenuButton<Widget Function()>(
                            tooltip: context.tr('presentation'),
                            onSelected: (page) => Navigator.of(context).push(softRoute(page())),
                            itemBuilder: (_) => [
                              PopupMenuItem(value: () => const CourtScreen(), child: Text('⚖️ ${context.tr('spotCourt')}')),
                              PopupMenuItem(value: () => const GatesScreen(), child: Text('🗝️ ${context.tr('spotGates')}')),
                            ],
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                const Icon(Icons.school_rounded, color: Color(0xFFF3DCEB), size: 18),
                                const SizedBox(width: 8),
                                Text(context.tr('presentation'), style: const TextStyle(color: Color(0xFFF3DCEB), fontWeight: FontWeight.w500)),
                              ]),
                            ),
                          ),
                        ]),
                      ),
                    ),
                    if (box.maxWidth > 760 && a == 0)
                      PositionedDirectional(
                        end: 24,
                        bottom: 24,
                        child: Column(children: [
                          const PinkyPlanet(size: 200),
                          Text(context.tr('homeSize'), style: const TextStyle(color: Color(0xFFF3DCEB), fontSize: 12)),
                        ]),
                      ),
                    if (a > 0) IgnorePointer(child: Opacity(opacity: Curves.easeIn.transform(_land.value), child: const _Glow())),
                  ]);
                },
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// The soft pink-white glow of the landing.
class _Glow extends StatelessWidget {
  const _Glow();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(radius: 1.0, colors: [Color(0xFFFFFFFF), Color(0xFFFFE3F0), Color(0xFFF4C4E4)], stops: [0, 0.5, 1]),
      ),
      child: SizedBox.expand(),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F7),
        borderRadius: BorderRadius.circular(30),
        boxShadow: [BoxShadow(color: NsColors.pink.withValues(alpha: 0.55), blurRadius: 18, offset: const Offset(0, 4))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(context.tr('planet'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: NsColors.ink)),
        Text(context.tr('planetSub'), style: const TextStyle(fontSize: 12.5, color: NsColors.sub)),
      ]),
    );
  }
}
