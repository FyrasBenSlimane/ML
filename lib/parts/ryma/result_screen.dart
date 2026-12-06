import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/fx3d.dart' show celebrate;

import 'richa.dart';
import 'ryma_i18n.dart';
import 'ryma_music.dart';
import 'ryma_pick.dart';
import 'ryma_state.dart';
import 'ryma_ui.dart';
import 'ryma_widgets.dart';

/// RYMA'S PART — « Mon résultat »: the doctor-approved result, explained gently. Never a raw probability:
/// the patient only sees what her doctor validated (follow-up, talk together, or a biopsy), what happens next,
/// and help to keep her follow-up appointment. A clearly labelled demo switch shows the 4 states.
class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PinkyPage(
      titleKey: 'spotResult',
      builder: (context) => ListenableBuilder(
        listenable: PinkyPromiseStore.instance,
        builder: (context, _) {
          final s = PinkyPromiseStore.instance;
          return Column(children: [
            _SendMammogram(store: s),
            _DemoSwitch(value: s.demoResult, onChanged: s.showResult),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              child: KeyedSubtree(
                key: ValueKey(s.demoResult),
                child: switch (s.demoResult) {
                  0 => const _Waiting(),
                  1 => _Result(color: const Color(0xFF2F966E), title: 'greenT', body: 'greenB', extra: const _Appointment(monthsLater: 6)),
                  2 => _Result(color: const Color(0xFFDE8028), title: 'orangeT', body: 'orangeB', extra: const _Questions()),
                  _ => _Result(color: const Color(0xFFD9407A), title: 'redT', body: 'redB', extra: const _BiopsyHelp()),
                },
              ),
            ),
          ]);
        },
      ),
    );
  }
}

/// "Send my mammogram to my doctor": the picture goes to the doctor's reading room, where Richa pre-reads it and
/// the doctor decides. The patient sees "sent", then her doctor's decision below — never Richa's numbers.
class _SendMammogram extends StatelessWidget {
  const _SendMammogram({required this.store});
  final PinkyPromiseStore store;

  Future<void> _send(BuildContext context) async {
    if (!canPickImage) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: NsColors.pink, content: Text(context.tr('pickWeb'))));
      return;
    }
    final picked = await pickImage();
    if (picked == null) return;
    store.sendMammogram(picked.$1, picked.$2);
    RymaSfx.hello();
  }

  @override
  Widget build(BuildContext context) {
    final last = store.mammograms.isEmpty ? null : store.mammograms.last;
    return GlassCard(
      gradient: RymaColors.hero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (last != null)
            ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(last.bytes, width: 48, height: 64, fit: BoxFit.cover))
          else
            const IconTile(icon: Icons.cloud_upload_rounded, color: RymaColors.lilac, size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.tr(last == null ? 'sendMammo' : 'mammoSent'), style: RymaText.headline),
              const SizedBox(height: 2),
              Text(context.tr('sendMammoHint'), style: RymaText.caption),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        PrimaryButton(label: context.tr('sendMammo'), icon: Icons.upload_rounded, expand: true, onTap: () => _send(context)),
      ]),
    );
  }
}

class _DemoSwitch extends StatelessWidget {
  const _DemoSwitch({required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const keys = ['stWaiting', 'stGreen', 'stOrange', 'stRed'];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(children: [
        Text('🎬 ${context.tr('demoLabel')}', style: const TextStyle(fontSize: 12, color: NsColors.sub, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
          for (var i = 0; i < 4; i++)
            ChoiceChip(
              label: Text(context.tr(keys[i])),
              selected: value == i,
              onSelected: (_) => onChanged(i),
              selectedColor: const Color(0xFFFFC4DC),
              backgroundColor: Colors.white.withValues(alpha: 0.7),
              shape: const StadiumBorder(),
            ),
        ]),
      ]),
    );
  }
}

// ---------------------------------------------------------------- waiting: never lonely

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionTitle(context.tr('waitT')),
          Text(context.tr('waitB'), style: const TextStyle(color: NsColors.ink, height: 1.4)),
          const SizedBox(height: 12),
          for (var i = 1; i <= 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFFC4DC)),
                  child: Text('$i', style: const TextStyle(fontWeight: FontWeight.w900, color: NsColors.ink)),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(context.tr('step$i'), style: const TextStyle(fontWeight: FontWeight.w700, color: NsColors.ink))),
              ]),
            ),
        ]),
      ),
      const SoftCard(child: _Breathe()),
    ]);
  }
}

/// 4 seconds in, 4 seconds out, with Richa growing and shrinking.
class _Breathe extends StatefulWidget {
  const _Breathe();

  @override
  State<_Breathe> createState() => _BreatheState();
}

class _BreatheState extends State<_Breathe> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 8));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    still ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SectionTitle('🫧 ${context.tr('breathe')}'),
      AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final inhale = _c.value < 0.5;
          final s = 0.75 + 0.25 * (0.5 - 0.5 * math.cos(_c.value * 2 * math.pi)); // small → big (in) → small (out)
          return Column(children: [
            Container(
              width: 170,
              height: 170,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                // fade to a transparent lilac (fading to Colors.transparent = transparent black would leave a grey ring)
                gradient: RadialGradient(colors: [const Color(0xFFFFE3EF), const Color(0xFFD9C2FF).withValues(alpha: 0.6), const Color(0x00D9C2FF)]),
              ),
              child: Transform.scale(scale: s, child: const Richa(size: 140)),
            ),
            Text(context.tr(inhale ? 'inhale' : 'exhale'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: NsColors.pink)),
          ]);
        },
      ),
    ]);
  }
}

// ---------------------------------------------------------------- a validated result

class _Result extends StatelessWidget {
  const _Result({required this.color, required this.title, required this.body, required this.extra});
  final Color color;
  final String title, body;
  final Widget extra;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SoftCard(
        tint: Color.lerp(Colors.white, color, 0.08)!,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 14, height: 14, decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: color)),
              child: Text('✔ ${context.tr('validated')}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color)),
            ),
          ]),
          const SizedBox(height: 12),
          Text(context.tr(title), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: NsColors.ink)),
          const SizedBox(height: 8),
          Text(context.tr(body), style: const TextStyle(fontSize: 15.5, height: 1.45, color: NsColors.ink)),
        ]),
      ),
      extra,
      RichaSays(text: context.tr('q5'), voice: 'q5'),
    ]);
  }
}

class _Questions extends StatelessWidget {
  const _Questions();

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final k in ['qa', 'qb', 'qc'])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('💬 ', style: TextStyle(fontSize: 16)),
              Expanded(child: Text(context.tr(k), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: NsColors.ink))),
            ]),
          ),
      ]),
    );
  }
}

class _BiopsyHelp extends StatelessWidget {
  const _BiopsyHelp();

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      const _Appointment(daysLater: 7),
      SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionTitle('👜 ${context.tr('bring')}'),
          for (final k in ['bring1', 'bring2', 'bring3'])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text('• ${context.tr(k)}', style: const TextStyle(fontSize: 15, color: NsColors.ink)),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: NsColors.pink, shape: const StadiumBorder()),
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              backgroundColor: NsColors.pink,
              content: Text('${context.tr('nudgeSent')} Amira 💌'),
            )),
            icon: const Icon(Icons.favorite_rounded),
            label: Text(context.tr('tellFriend')),
          ),
        ]),
      ),
    ]);
  }
}

/// The follow-up appointment, with a "I'll keep it" promise that makes the garden bloom.
class _Appointment extends StatelessWidget {
  const _Appointment({this.monthsLater = 0, this.daysLater = 0});
  final int monthsLater, daysLater;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final d = DateTime(now.year, now.month + monthsLater, now.day + daysLater, 10);
    String two(int v) => v.toString().padLeft(2, '0');
    final s = PinkyPromiseStore.instance;
    return SoftCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionTitle('📅 ${context.tr('appt')}'),
        Text('${two(d.day)}/${two(d.month)}/${d.year} · 10:00', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: NsColors.ink)),
        const SizedBox(height: 10),
        s.appointmentKept
            ? Text(context.tr('apptKept'), style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF2F966E)))
            : FilledButton(
                style: FilledButton.styleFrom(backgroundColor: NsColors.pink, shape: const StadiumBorder()),
                onPressed: () {
                  s.keepAppointment();
                  celebrate(context);
                },
                child: Text(context.tr('keepAppt')),
              ),
      ]),
    );
  }
}
