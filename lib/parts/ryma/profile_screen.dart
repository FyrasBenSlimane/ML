import 'package:flutter/material.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/theme_toggle.dart';

import 'court_screen.dart';
import 'friends_screen.dart';
import 'garden_visit_screen.dart';
import 'gates_screen.dart';
import 'onboarding.dart' show DayGrid;
import 'richa_voice.dart';
import 'ryma_i18n.dart';
import 'ryma_music.dart';
import 'ryma_session.dart';
import 'ryma_social.dart';
import 'ryma_state.dart';
import 'ryma_ui.dart';
import 'ryma_widgets.dart';

/// RYMA'S PART — « Moi »: my generated identity (alias + avatar, reshuffle any time), my friend code, my 🔥, badges and
/// last 12 months, the hellos I received, and my settings (check day, language, music, privacy). No medical data.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    // the new hellos glow for a moment, then count as read
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) PinkyPromiseStore.instance.readHellos();
    });
  }

  /// Longest run of kept months in my history (badges never disappear when a month rests).
  static int _best(List<bool> m) {
    var best = 0, run = 0;
    for (final k in m) {
      run = k ? run + 1 : 0;
      if (run > best) best = run;
    }
    return best;
  }

  Future<void> _pickDay(BuildContext context) async {
    final s = PinkyPromiseStore.instance;
    var day = s.checkDay;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => RymaLocalized(
        builder: (context) => StatefulBuilder(
          builder: (context, set) => Padding(
            padding: const EdgeInsets.all(12),
            child: GlassCard(
              color: RymaColors.surface,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(context.tr('checkDaySet'), style: RymaText.title),
                const SizedBox(height: 4),
                Text(context.tr('dayN').replaceAll('{n}', '$day'), style: RymaText.headline.copyWith(color: RymaColors.rose)),
                const SizedBox(height: 14),
                DayGrid(value: day, onChanged: (d) => set(() => day = d)),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: context.tr('continue'),
                  expand: true,
                  onTap: () {
                    s.setCheckDay(day);
                    Navigator.of(context).pop();
                  },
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
      titleKey: 'tabMe',
      embedded: widget.embedded,
      builder: (context) => ListenableBuilder(
        listenable: PinkyPromiseStore.instance,
        builder: (context, _) {
          final s = PinkyPromiseStore.instance;
          final best = _best(s.months);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // identity
            GlassCard(
              gradient: RymaColors.hero,
              child: Column(children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.elasticOut), child: c),
                  child: PinkyAvatar(key: ValueKey(s.mySeed), seed: s.mySeed, size: 104, ring: true),
                ),
                const SizedBox(height: 10),
                Text(aliasOf(context, s.mySeed), textAlign: TextAlign.center, style: RymaText.title.copyWith(fontSize: 23)),
                const SizedBox(height: 4),
                Text(context.tr('privacy'), textAlign: TextAlign.center, style: RymaText.caption),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                  SoftButton(
                    label: context.tr('shuffle'),
                    icon: Icons.shuffle_rounded,
                    onTap: () {
                      RymaSfx.pop();
                      s.shuffleMe();
                    },
                  ),
                  MyCodeChip(seed: s.mySeed),
                ]),
              ]),
            ),
            // streak + badges
            GlassCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  StreakBadge(n: s.myStreak, big: true, atRisk: !s.keptThisMonth),
                  const SizedBox(width: 12),
                  Expanded(child: Text(context.tr('streak'), style: RymaText.headline)),
                  StatusPill('🧊 ${s.freezes}', color: RymaColors.sky),
                ]),
                const SizedBox(height: 16),
                Text(context.tr('badges').toUpperCase(), style: RymaText.overline),
                const SizedBox(height: 10),
                LayoutBuilder(builder: (context, box) {
                  final w = (box.maxWidth - 30) / 4;
                  return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    for (final (n, key, emoji) in [(1, 'badge1', '🌱'), (3, 'badge3', '🌷'), (6, 'badge6', '💐'), (12, 'badge12', '🌳')])
                      SizedBox(
                        width: w,
                        child: _Badge(emoji: emoji, title: context.tr(key), sub: n == 1 ? context.tr('month1') : context.tr('monthsN').replaceAll('{n}', '$n'), won: best >= n),
                      ),
                  ]);
                }),
              ]),
            ),
            // my last 12 months
            GlassCard(
              onTap: () => Navigator.of(context).push(softRoute(const GardenVisitScreen())),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(context.tr('myFlowers'), style: RymaText.headline)),
                  Icon(Icons.chevron_right_rounded, color: RymaColors.faint),
                ]),
                const SizedBox(height: 8),
                FlowerBed(months: s.months, frozen: s.frozen, compact: true),
              ]),
            ),
            // hellos
            GlassCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.tr('inboxT'), style: RymaText.headline),
                const SizedBox(height: 8),
                if (s.inbox.isEmpty) Text(context.tr('inboxEmpty'), style: RymaText.caption),
                for (final h in s.inbox)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      PinkyAvatar(seed: h.fromSeed, size: 40, ring: h.fresh),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text.rich(TextSpan(children: [
                          TextSpan(text: '${aliasOf(context, h.fromSeed)} ', style: const TextStyle(fontWeight: FontWeight.w800)),
                          TextSpan(text: '${context.tr('helloFrom')} ', style: TextStyle(color: RymaColors.sub)),
                          TextSpan(text: context.tr('hello${h.kind}')),
                        ]), style: RymaText.body),
                      ),
                    ]),
                  ),
                const SizedBox(height: 4),
                SoftButton(label: context.tr('addFriend'), icon: Icons.person_add_alt_1_rounded, onTap: () => addFriendDialog(context)),
              ]),
            ),
            // settings
            GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(children: [
                _SettingRow(
                  icon: Icons.event_rounded,
                  color: RymaColors.lilac,
                  title: context.tr('checkDaySet'),
                  value: context.tr('dayN').replaceAll('{n}', '${s.checkDay}'),
                  onTap: () => _pickDay(context),
                ),
                _SettingRow(icon: Icons.language_rounded, color: RymaColors.sky, title: context.tr('language'), trailing: const LangButton()),
                _SettingRow(
                    icon: FullaTheme.dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                    color: RymaColors.gold,
                    title: context.tr('appearance'),
                    trailing: const _ThemeChoice()),
                if (RymaMusic.supported)
                  ValueListenableBuilder<bool>(
                    valueListenable: RymaMusic.playing,
                    builder: (context, on, _) => _SettingRow(
                      icon: Icons.music_note_rounded,
                      color: RymaColors.rose,
                      title: context.tr('music'),
                      trailing: Switch(value: on, activeTrackColor: RymaColors.rose, onChanged: (_) => RymaMusic.toggle()),
                    ),
                  ),
                ValueListenableBuilder<bool>(
                  valueListenable: RichaVoice.on,
                  builder: (context, on, _) => _SettingRow(
                    icon: Icons.record_voice_over_rounded,
                    color: RymaColors.lilac,
                    title: context.tr('richaVoice'),
                    trailing: Switch(
                        value: on,
                        activeTrackColor: RymaColors.lilac,
                        onChanged: (v) {
                          RichaVoice.on.value = v;
                          if (v) {
                            RichaVoice.say('q1'); // she says hello again
                          } else {
                            RichaVoice.stop();
                          }
                        }),
                  ),
                ),
                _SettingRow(
                  icon: Icons.ac_unit_rounded,
                  color: RymaColors.sky,
                  title: context.tr('freezeT'),
                  value: context.tr('freezeSub').replaceAll('{n}', '${s.freezes}'),
                ),
                _SettingRow(
                  icon: Icons.shield_moon_rounded,
                  color: RymaColors.mint,
                  title: context.tr('about'),
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (_) => RymaLocalized(
                      builder: (context) => AlertDialog(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                        title: Text(context.tr('about'), style: RymaText.title),
                        content: Text(context.tr('aboutB'), style: RymaText.body),
                        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK'))],
                      ),
                    ),
                  ),
                ),
                // Ryma's own class presentation (not part of the patient's garden): the paper on trial, the six points
                _SettingRow(
                  icon: Icons.school_rounded,
                  color: RymaColors.lilac,
                  title: context.tr('presentation'),
                  onTap: () => showModalBottomSheet<void>(
                    context: context,
                    backgroundColor: RymaColors.surface,
                    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
                    builder: (_) => RymaLocalized(
                      builder: (context) => SafeArea(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          const SizedBox(height: 8),
                          for (final (emoji, key, page) in [('⚖️', 'spotCourt', () => const CourtScreen()), ('🗝️', 'spotGates', () => const GatesScreen())])
                            ListTile(
                              leading: Text(emoji, style: const TextStyle(fontSize: 24)),
                              title: Text(context.tr(key), style: RymaText.headline.copyWith(fontSize: 15)),
                              onTap: () {
                                Navigator.of(context).pop();
                                Navigator.of(context).push(softRoute(page()));
                              },
                            ),
                          const SizedBox(height: 8),
                        ]),
                      ),
                    ),
                  ),
                ),
                _SettingRow(
                  icon: Icons.logout_rounded,
                  color: RymaColors.peach,
                  title: context.tr('logout'),
                  onTap: () => RymaHost.logout(context),
                ),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}

/// Auto (like the phone) · Light · Dark — remembered for the next visit.
class _ThemeChoice extends StatelessWidget {
  const _ThemeChoice();

  @override
  Widget build(BuildContext context) {
    final now = FullaTheme.mode.value;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: RymaColors.line, borderRadius: BorderRadius.circular(14)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final (m, key) in [(ThemeMode.system, 'themeAuto'), (ThemeMode.light, 'themeLight'), (ThemeMode.dark, 'themeDark')])
          Semantics(
            button: true,
            selected: m == now,
            child: GestureDetector(
              onTap: () {
                RymaSfx.pop();
                setThemeMode(m);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(gradient: m == now ? RymaColors.accent : null, borderRadius: BorderRadius.circular(11)),
                child: Text(context.tr(key),
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: m == now ? Colors.white : RymaColors.sub)),
              ),
            ),
          ),
      ]),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({required this.icon, required this.color, required this.title, this.value, this.trailing, this.onTap});
  final IconData icon;
  final Color color;
  final String title;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(children: [
            IconTile(icon: icon, color: color, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: RymaText.headline.copyWith(fontSize: 15)),
                if (value != null) Text(value!, style: RymaText.caption),
              ]),
            ),
            if (trailing != null) trailing! else if (onTap != null) Icon(Icons.chevron_right_rounded, color: RymaColors.faint),
          ]),
        ),
      );
}

class _Badge extends StatelessWidget {
  const _Badge({required this.emoji, required this.title, required this.sub, required this.won});
  final String emoji, title, sub;
  final bool won;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$title, $sub${won ? '' : ' 🔒'}',
      excludeSemantics: true,
      child: Opacity(
        opacity: won ? 1 : 0.45,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: won ? RymaColors.hero : null,
            color: won ? null : RymaColors.line.withValues(alpha: 0.5),
          ),
          child: Column(children: [
            Text(won ? emoji : '🔒', style: const TextStyle(fontSize: 26)),
            const SizedBox(height: 4),
            Text(title, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: RymaText.caption.copyWith(color: RymaColors.ink, fontWeight: FontWeight.w800)),
            Text(sub, textAlign: TextAlign.center, style: RymaText.caption.copyWith(fontSize: 11)),
          ]),
        ),
      ),
    );
  }
}
