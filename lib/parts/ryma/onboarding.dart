import 'package:flutter/material.dart';

import 'pinky_home.dart';
import 'richa.dart';
import 'richa_voice.dart';
import 'ryma_i18n.dart';
import 'ryma_music.dart';
import 'ryma_social.dart';
import 'ryma_state.dart';
import 'ryma_ui.dart';
import 'ryma_widgets.dart';

/// RYMA'S PART — the first visit: Richa says hello, reveals the patient's secret identity (generated alias + avatar,
/// reshuffle at will) and lets her choose her monthly self-check day. Then the home.
class PinkyOnboarding extends StatefulWidget {
  const PinkyOnboarding({super.key});

  @override
  State<PinkyOnboarding> createState() => _PinkyOnboardingState();
}

class _PinkyOnboardingState extends State<PinkyOnboarding> {
  final _pages = PageController();
  int _page = 0;
  int _day = PinkyPromiseStore.instance.checkDay;

  @override
  void initState() {
    super.initState();
    // Richa introduces herself on the first page (again when she is tapped)
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? RichaVoice.say('ob1') : null);
  }

  @override
  void dispose() {
    if (RichaVoice.speaking.value == 'ob1') RichaVoice.stop();
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    RymaSfx.pop();
    if (_page < 2) {
      _pages.nextPage(duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
    } else {
      _finish();
    }
  }

  void _finish() {
    PinkyPromiseStore.instance.finishOnboarding(_day);
    RymaSfx.bloom();
    Navigator.of(context).pushReplacement(softRoute(const PinkyHome()));
  }

  @override
  Widget build(BuildContext context) {
    return RymaMusicScope(
        child: Scaffold(
      backgroundColor: Colors.transparent,
      body: RymaBackground(
        child: SafeArea(
          child: RymaLocalized(
            builder: (context) => Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                    child: Row(children: [
                      const LangButton(),
                      const Spacer(),
                      TextButton(onPressed: _finish, child: Text(context.tr('skip'), style: const TextStyle(color: RymaColors.sub, fontWeight: FontWeight.w700))),
                    ]),
                  ),
                  Expanded(
                    child: PageView(
                      controller: _pages,
                      onPageChanged: (p) {
                        if (p != 0 && RichaVoice.speaking.value == 'ob1') RichaVoice.stop();
                        setState(() => _page = p);
                      },
                      children: [_welcome(context), _identity(context), _dayPicker(context)],
                    ),
                  ),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var i = 0; i < 3; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _page ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(gradient: i == _page ? RymaColors.accent : null, color: i == _page ? null : RymaColors.line, borderRadius: BorderRadius.circular(8)),
                      ),
                  ]),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 22),
                    child: PrimaryButton(label: context.tr(_page < 2 ? 'continue' : 'letsGo'), expand: true, onTap: _next),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    ));
  }

  Widget _step(String title, String body, Widget art, {Widget? extra}) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(children: [
          const SizedBox(height: 12),
          art,
          const SizedBox(height: 18),
          Text(title, textAlign: TextAlign.center, style: RymaText.display),
          const SizedBox(height: 10),
          Text(body, textAlign: TextAlign.center, style: RymaText.body.copyWith(color: RymaColors.sub)),
          if (extra != null) ...[const SizedBox(height: 20), extra],
        ]),
      );

  Widget _welcome(BuildContext context) => _step(context.tr('ob1T'), context.tr('ob1B'), GestureDetector(
        onTap: () => RichaVoice.say('ob1'),
        child: ValueListenableBuilder<String?>(
          valueListenable: RichaVoice.speaking,
          builder: (context, line, _) => Richa(size: 260, talking: line == 'ob1' || !RichaVoice.on.value),
        ),
      ));

  Widget _identity(BuildContext context) => ListenableBuilder(
        listenable: PinkyPromiseStore.instance,
        builder: (context, _) {
          final s = PinkyPromiseStore.instance;
          return _step(
            context.tr('ob2T'),
            context.tr('ob2B'),
            Padding(
              padding: const EdgeInsets.only(top: 30),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 450),
                transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.elasticOut), child: c),
                child: PinkyAvatar(key: ValueKey(s.mySeed), seed: s.mySeed, size: 170, ring: true),
              ),
            ),
            extra: Column(children: [
              Text(aliasOf(context, s.mySeed), style: RymaText.title.copyWith(fontSize: 24)),
              const SizedBox(height: 12),
              SoftButton(
                label: context.tr('shuffle'),
                icon: Icons.shuffle_rounded,
                onTap: () {
                  RymaSfx.pop();
                  s.shuffleMe();
                },
              ),
            ]),
          );
        },
      );

  Widget _dayPicker(BuildContext context) => _step(
        context.tr('ob3T'),
        context.tr('ob3B'),
        const Padding(padding: EdgeInsets.only(top: 20), child: IconTile(icon: Icons.event_available_rounded, color: RymaColors.lilac, size: 110)),
        extra: Column(children: [
          Text(context.tr('dayN').replaceAll('{n}', '$_day'), style: RymaText.headline.copyWith(color: RymaColors.rose)),
          const SizedBox(height: 14),
          DayGrid(value: _day, onChanged: (d) => setState(() => _day = d)),
        ]),
      );
}

/// Days 1–28 as soft round chips (28 so that every month has the day).
class DayGrid extends StatelessWidget {
  const DayGrid({super.key, required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
        for (var d = 1; d <= 28; d++)
          Semantics(
            selected: d == value,
            button: true,
            label: '$d',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: () {
                RymaSfx.pop();
                onChanged(d);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: d == value ? RymaColors.accent : null,
                  color: d == value ? null : Colors.white.withValues(alpha: 0.85),
                  boxShadow: d == value ? [BoxShadow(color: RymaColors.rose.withValues(alpha: 0.35), blurRadius: 10)] : null,
                ),
                child: Text('$d', style: TextStyle(fontWeight: FontWeight.w800, color: d == value ? Colors.white : RymaColors.ink)),
              ),
            ),
          ),
      ]);
}
