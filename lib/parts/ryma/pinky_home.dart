import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:neuroscan/theme.dart';

import 'check_screen.dart';
import 'friends_screen.dart';
import 'garden_screen.dart';
import 'mammo_screen.dart';
import 'onboarding.dart';
import 'profile_screen.dart';
import 'promise_screen.dart';
import 'result_screen.dart';
import 'richa.dart';
import 'richa_voice.dart';
import 'ryma_fx.dart';
import 'ryma_i18n.dart';
import 'ryma_link.dart';
import 'ryma_music.dart';
import 'ryma_social.dart';
import 'ryma_state.dart';
import 'ryma_ui.dart';
import 'ryma_widgets.dart';

/// RYMA'S PART — the patient's home after landing: four tabs (Home · Check · Friends · Me) under a floating
/// frosted tab bar. Home = a greeting, the 🔥 hero (streak ring + a meadow with one flower per month), this month's
/// self-check, the friends' goal, shortcuts, and Richa's tip. Never a number about her health.
/// Entry of Ryma's part from Fulla's planet « Pinky Promise »: Richa's welcome the first time, then the home.
class PinkyPromise extends StatelessWidget {
  const PinkyPromise({super.key});

  @override
  Widget build(BuildContext context) => PinkyPromiseStore.instance.onboarded ? const PinkyHome() : const PinkyOnboarding();
}

class PinkyHome extends StatefulWidget {
  const PinkyHome({super.key, this.tab = 0});
  final int tab;

  @override
  State<PinkyHome> createState() => _PinkyHomeState();
}

class _PinkyHomeState extends State<PinkyHome> {
  late int _tab = widget.tab;

  void _go(int t) {
    if (t == _tab) return;
    RymaSfx.pop();
    setState(() => _tab = t);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RymaMusicScope(
        child: RymaBackground(
          child: RymaLocalized(
            builder: (context) => Stack(children: [
              Positioned.fill(
                child: IndexedStack(index: _tab, children: [
                  _HomeTab(onTab: _go),
                  const CheckScreen(embedded: true),
                  const FriendsScreen(embedded: true),
                  const ProfileScreen(embedded: true),
                ]),
              ),
              Positioned(left: 0, right: 0, bottom: 0, child: SafeArea(top: false, child: _NavBar(tab: _tab, onTap: _go))),
            ]),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- the floating tab bar

class _NavBar extends StatelessWidget {
  const _NavBar({required this.tab, required this.onTap});
  final int tab;
  final ValueChanged<int> onTap;

  static const _items = [
    (Icons.home_rounded, 'tabHome'),
    (Icons.back_hand_rounded, 'tabCheck'),
    (Icons.favorite_rounded, 'tabFriends'),
    (Icons.person_rounded, 'tabMe'),
  ];

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: RymaColors.glass,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: RymaColors.glassEdge),
                  boxShadow: [BoxShadow(color: const Color(0xFF8A4FB0).withValues(alpha: 0.14), blurRadius: 30, offset: const Offset(0, 10))],
                ),
                child: Row(children: [
                  for (var i = 0; i < _items.length; i++)
                    Expanded(
                      child: Semantics(
                        selected: i == tab,
                        button: true,
                        label: context.tr(_items[i].$2),
                        excludeSemantics: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onTap(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(gradient: i == tab ? RymaColors.accent : null, borderRadius: BorderRadius.circular(22)),
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              Icon(_items[i].$1, size: 22, color: i == tab ? Colors.white : RymaColors.sub),
                              const SizedBox(height: 2),
                              Text(context.tr(_items[i].$2),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: i == tab ? Colors.white : RymaColors.sub)),
                            ]),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Home

String _date(BuildContext context, DateTime d) => '${d.day} ${context.tr('m${d.month}')}';

class _HomeTab extends StatelessWidget {
  const _HomeTab({required this.onTab});
  final ValueChanged<int> onTab;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: PinkyPromiseStore.instance,
        builder: (context, _) {
          final s = PinkyPromiseStore.instance;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _Header(onMe: () => onTab(3)),
                  const SizedBox(height: 14),
                  const _Hero(),
                  if (s.canFreeze) const _FreezeBanner(),
                  _MonthCheckCard(onStart: () => onTab(1)),
                  _GardenGoalCard(onCheer: () => onTab(2)),
                  _Shortcuts(),
                  const _TipCard(),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(context.tr('q5'), textAlign: TextAlign.center, style: RymaText.caption),
                  ),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onMe});
  final VoidCallback onMe;

  @override
  Widget build(BuildContext context) {
    final s = PinkyPromiseStore.instance;
    final h = DateTime.now().hour;
    final hello = context.tr(h < 12 ? 'goodMorning' : (h < 18 ? 'goodAfternoon' : 'goodEvening'));
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        // back to Fulla's planets (or the sandbox landing)
        if (Navigator.of(context).canPop()) ...[
          GlassButton(tooltip: context.tr('back'), icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop()),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(hello, style: RymaText.caption.copyWith(fontSize: 14)),
            Text(aliasOf(context, s.mySeed), maxLines: 1, overflow: TextOverflow.ellipsis, style: RymaText.display),
          ]),
        ),
        _Bell(count: s.unread),
        const SizedBox(width: 8),
        Tooltip(
          message: context.tr('profile'),
          child: Semantics(button: true, label: context.tr('profile'), child: GestureDetector(onTap: onMe, child: PinkyAvatar(seed: s.mySeed, size: 46, ring: true))),
        ),
      ]),
    );
  }
}

class _Bell extends StatelessWidget {
  const _Bell({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    return Stack(clipBehavior: Clip.none, children: [
      GlassButton(tooltip: context.tr('notifT'), icon: Icons.notifications_rounded, glow: count > 0, onTap: () => showNotifications(context)),
      if (count > 0)
        PositionedDirectional(
          top: -3,
          end: -3,
          child: Container(
            constraints: const BoxConstraints(minWidth: 19),
            height: 19,
            alignment: Alignment.center,
            decoration: BoxDecoration(gradient: RymaColors.flame, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white, width: 2)),
            child: Text('$count', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
          ),
        ),
    ]);
  }
}

/// The hero: my 🔥 ring (progress towards the next badge), the month's status, Richa, and a meadow of my 12 months.
class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    final s = PinkyPromiseStore.instance;
    final streak = s.myStreak;
    const goals = [1, 3, 6, 12];
    final next = goals.firstWhere((g) => g > streak, orElse: () => 12);
    return GlassCard(
      gradient: RymaColors.hero,
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: 236,
        child: Stack(children: [
          Positioned.fill(child: ClipRRect(borderRadius: BorderRadius.circular(24), child: _Meadow(months: s.months, frozen: s.frozen))),
          const PositionedDirectional(end: -4, top: -2, child: Richa(size: 136)),
          Padding(
            // the end padding keeps the texts clear of Richa
            padding: const EdgeInsetsDirectional.fromSTEB(18, 18, 118, 18),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              StreakRing(
                value: streak / next,
                size: 118,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ShaderMask(
                    shaderCallback: (r) => RymaColors.flame.createShader(r),
                    child: Text('$streak', style: const TextStyle(fontSize: 40, height: 1, fontWeight: FontWeight.w900, color: Colors.white)),
                  ),
                  const Text('🔥', style: TextStyle(fontSize: 16)),
                ]),
              ),
              const SizedBox(width: 14),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(context.tr('streak'), style: RymaText.headline),
                    const SizedBox(height: 8),
                    s.keptThisMonth
                        ? StatusPill(context.tr('doneThisMonth'), color: RymaColors.mint, icon: Icons.check_circle_rounded)
                        : StatusPill(context.tr('daysLeftN').replaceAll('{n}', '${s.daysLeft}'), color: RymaColors.peach, icon: Icons.hourglass_bottom_rounded),
                  ]),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// A hill with one flower per month (bloomed · resting bud · frozen ice flower), swaying, with drifting sparkles.
class _Meadow extends StatefulWidget {
  const _Meadow({required this.months, required this.frozen});
  final List<bool> months;
  final Set<int> frozen;

  @override
  State<_Meadow> createState() => _MeadowState();
}

class _MeadowState extends State<_Meadow> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(minutes: 10));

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
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(painter: _MeadowPainter(_clock, widget.months, widget.frozen, FullaTheme.dark), size: Size.infinite));
}

class _MeadowPainter extends CustomPainter {
  _MeadowPainter(this.clock, this.months, this.frozen, this.night) : super(repaint: clock);
  final Animation<double> clock;
  final List<bool> months;
  final Set<int> frozen;
  final bool night;

  static const _cols = [0xFF8FC2, 0xC9B8FF, 0x7CC8F0, 0xFFB86B, 0xF5A3E0, 0x8FD9B6];

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value * 600;
    final w = size.width, h = size.height;
    double hill(double x) => h * 0.80 - math.sin(x / w * math.pi) * h * 0.1;
    // two soft hills
    final hills = night ? [(0.06, 0x1F4A48, 0x163634), (0.0, 0x2A5C57, 0x1B403E)] : [(0.06, 0xD9F2E6, 0xC4EBD8), (0.0, 0xE6F8EF, 0xCDEFDF)];
    for (final (dy, a, b) in hills) {
      final path = Path()..moveTo(0, h);
      for (var x = 0.0; x <= w; x += 6) {
        path.lineTo(x, hill(x) + h * dy + math.sin(x / 40 + dy * 30) * 3);
      }
      path
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(path, Paint()..shader = ui.Gradient.linear(Offset(0, h * 0.7), Offset(0, h), [hexColor(a), hexColor(b)]));
    }
    // the 12 months, from left (a year ago) to right (this month)
    final n = months.length;
    for (var i = 0; i < n; i++) {
      final x = w * (0.06 + 0.88 * i / (n - 1));
      final base = Offset(x, hill(x) + 6);
      final sway = math.sin(t * 1.6 + i * 0.9) * 2.5;
      final tall = months[i] ? 26.0 + (i % 3) * 5 : 16.0;
      final top = base + Offset(sway, -tall);
      canvas.drawLine(base, top, Paint()
        ..color = hexColor(0x8FCFB0)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round);
      if (frozen.contains(i)) {
        drawStar(canvas, top, 8, Paint()..color = hexColor(0xBDEFFF));
        drawStar(canvas, top, 5, Paint()..color = Colors.white, angle: math.pi / 4);
      } else if (months[i]) {
        drawFlower(canvas, top, 8 + (i == n - 1 ? 2 : 0), hexColor(_cols[i % _cols.length]), glow: night ? 1.0 : 0.6, spin: t * 0.4 + i);
      } else {
        drawFlower(canvas, top, 5, hexColor(night ? 0x6E5F80 : 0xE6D6E6), open: 0.05);
      }
    }
    // drifting sparkles
    for (var k = 0; k < 7; k++) {
      final ph = (t * 0.05 + k / 7) % 1;
      final p = Offset(w * ((k * 0.23 + 0.1) % 1) + math.sin(t + k) * 6, h * (0.75 - 0.6 * ph));
      drawStar(canvas, p, 3.2 * (1 - ph) + 0.5, Paint()..color = Colors.white.withValues(alpha: 1 - ph), angle: t + k);
    }
  }

  @override
  bool shouldRepaint(covariant _MeadowPainter old) => old.months != months || old.night != night;
}

class _FreezeBanner extends StatelessWidget {
  const _FreezeBanner();

  @override
  Widget build(BuildContext context) {
    final s = PinkyPromiseStore.instance;
    return GlassCard(
      color: RymaColors.skySoft,
      child: Row(children: [
        IconTile(emoji: '🧊', color: RymaColors.sky),
        const SizedBox(width: 12),
        Expanded(child: Text(context.tr('freezeNow'), style: RymaText.body)),
        const SizedBox(width: 8),
        SoftButton(
          label: context.tr('useFreeze'),
          color: RymaColors.sky,
          onTap: () {
            RymaSfx.bloom();
            s.useFreeze();
          },
        ),
      ]),
    );
  }
}

class _MonthCheckCard extends StatelessWidget {
  const _MonthCheckCard({required this.onStart});
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final s = PinkyPromiseStore.instance;
    return GlassCard(
      onTap: onStart,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconTile(icon: Icons.back_hand_rounded, color: RymaColors.rose, size: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.tr('monthCheck'), style: RymaText.headline),
              const SizedBox(height: 2),
              Text(context.tr('monthCheckSub'), style: RymaText.caption),
            ]),
          ),
          if (s.keptThisMonth) Icon(Icons.check_circle_rounded, color: RymaColors.mint, size: 28),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Icon(Icons.event_rounded, size: 18, color: RymaColors.lilac),
          const SizedBox(width: 6),
          Expanded(child: Text('${context.tr('nextCheckOn')} · ${_date(context, s.nextCheck)}', style: RymaText.caption)),
          if (!s.keptThisMonth) PrimaryButton(label: context.tr('start'), icon: Icons.play_arrow_rounded, onTap: onStart),
        ]),
        // the same day every month in her own calendar: a reminder even when the app is closed
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => _addToCalendar(context),
            style: TextButton.styleFrom(foregroundColor: RymaColors.lilac, padding: const EdgeInsets.symmetric(horizontal: 4)),
            icon: const Icon(Icons.calendar_month_rounded, size: 18),
            label: Text(context.tr('calAdd'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          ),
        ),
      ]),
    );
  }

  /// A monthly all-day event on her check day, with a reminder at 9:00 (RFC 5545 .ics, read by every calendar app).
  static void _addToCalendar(BuildContext context) {
    final s = PinkyPromiseStore.instance;
    String d(DateTime t) => '${t.year}${t.month.toString().padLeft(2, '0')}${t.day.toString().padLeft(2, '0')}';
    String text(String key) => context.tr(key).replaceAll(r'\', r'\\').replaceAll(',', r'\,').replaceAll(';', r'\;'); // RFC 5545 TEXT
    final start = s.nextCheck;
    final now = DateTime.now().toUtc();
    final ics = [
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//Fulla//Pinky Promise//FR',
      'BEGIN:VEVENT',
      'UID:pinky-promise-self-check@fulla',
      'DTSTAMP:${d(now)}T${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}00Z',
      'DTSTART;VALUE=DATE:${d(start)}',
      'DTEND;VALUE=DATE:${d(start.add(const Duration(days: 1)))}',
      'RRULE:FREQ=MONTHLY;BYMONTHDAY=${s.checkDay}',
      'SUMMARY:${text('calTitle')}',
      'DESCRIPTION:${text('calBody')}',
      'BEGIN:VALARM',
      'TRIGGER:PT9H',
      'ACTION:DISPLAY',
      'DESCRIPTION:${text('calTitle')}',
      'END:VALARM',
      'END:VEVENT',
      'END:VCALENDAR',
      '',
    ].join('\r\n');
    final ok = saveTextFile('pinky-promise.ics', 'text/calendar', ics);
    if (ok) RymaSfx.bloom();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: ok ? RymaColors.lilac : RymaColors.peach,
      content: Text(context.tr(ok ? 'calDone' : 'calSoon')),
    ));
  }
}

class _GardenGoalCard extends StatelessWidget {
  const _GardenGoalCard({required this.onCheer});
  final VoidCallback onCheer;

  @override
  Widget build(BuildContext context) {
    final s = PinkyPromiseStore.instance;
    final total = s.friends.length + 1;
    final done = s.bloomedThisMonth;
    final people = [(s.mySeed, s.keptThisMonth), for (final f in s.friends) (f.seed, f.months.last)];
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconTile(icon: Icons.local_florist_rounded, color: RymaColors.mint, size: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.tr('gardenGoal'), style: RymaText.headline),
              Text(context.tr('gardenGoalSub').replaceAll('{n}', '$done').replaceAll('{m}', '$total'), style: RymaText.caption),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        SoftProgress(value: done / total, gradient: const LinearGradient(colors: [Color(0xFF7FDDB8), Color(0xFF5DB8EC)])),
        const SizedBox(height: 14),
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 10, children: [
          SizedBox(
            height: 38,
            width: 26.0 * people.length + 14,
            child: Stack(children: [
              for (var i = 0; i < people.length; i++)
                PositionedDirectional(
                  start: 26.0 * i,
                  child: Opacity(opacity: people[i].$2 ? 1 : 0.35, child: PinkyAvatar(seed: people[i].$1, size: 38)),
                ),
            ]),
          ),
          SoftButton(label: context.tr('cheerOthers'), icon: Icons.favorite_rounded, onTap: onCheer),
        ]),
      ]),
    );
  }
}

class _Shortcuts extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = PinkyPromiseStore.instance;
    final result = switch (s.demoResult) { 1 => 'greenT', 2 => 'orangeT', 3 => 'redT', _ => 'stWaiting' };
    final tiles = [
      (Icons.mail_rounded, RymaColors.rose, 'spotResult', context.tr(result), () => const ResultScreen()),
      (Icons.auto_stories_rounded, RymaColors.lilac, 'learn', context.tr('learnSub'), () => const MammoScreen()),
      (Icons.handshake_rounded, RymaColors.peach, 'spotPromise', context.tr('promiseSub'), () => const PromiseScreen()),
      (Icons.park_rounded, RymaColors.mint, 'garden', context.tr('magicGarden'), () => const PinkyGarden()),
    ];
    return LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth > 520 ? 4 : 2;
      final w = (box.maxWidth - 12 * (cols - 1)) / cols;
      return Wrap(spacing: 12, children: [
        for (final (icon, col, title, sub, page) in tiles)
          SizedBox(
            width: w,
            child: GlassCard(
              padding: const EdgeInsets.all(14),
              onTap: () {
                RymaSfx.pop();
                Navigator.of(context).push(softRoute(page()));
              },
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                IconTile(icon: icon, color: col, size: 40),
                const SizedBox(height: 10),
                Text(context.tr(title), maxLines: 1, overflow: TextOverflow.ellipsis, style: RymaText.headline.copyWith(fontSize: 15)),
                const SizedBox(height: 2),
                Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: RymaText.caption),
              ]),
            ),
          ),
      ]);
    });
  }
}

class _TipCard extends StatelessWidget {
  const _TipCard();

  @override
  Widget build(BuildContext context) {
    final tip = 'tip${DateTime.now().day % 5}';
    return GlassCard(
      color: RymaColors.lilacSoft,
      child: Row(children: [
        // tap Richa to hear today's tip
        GestureDetector(
          onTap: () => RichaVoice.say(tip),
          child: ValueListenableBuilder<String?>(
            valueListenable: RichaVoice.speaking,
            builder: (context, line, _) => Richa(size: 64, talking: line == tip),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.tr('tipT').toUpperCase(), style: RymaText.overline),
            const SizedBox(height: 4),
            Text(context.tr(tip), style: RymaText.body),
          ]),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- the bell

/// Hellos from friends, the doctor's answer about a sent mammogram, and the next self-check reminder.
Future<void> showNotifications(BuildContext context) async {
  final s = PinkyPromiseStore.instance;
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => RymaLocalized(
      builder: (context) => Padding(
        padding: const EdgeInsets.all(12),
        child: GlassCard(
          color: RymaColors.surface,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.tr('notifT'), style: RymaText.title),
            const SizedBox(height: 12),
            for (final m in s.mammograms.where((m) => m.decision != null))
              _NotifRow(
                leading: IconTile(icon: Icons.mail_rounded, color: RymaColors.rose),
                text: context.tr('notifDecision'),
                fresh: !m.seen,
                action: context.tr('open'),
                onAction: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(softRoute(const ResultScreen()));
                },
              ),
            for (final h in s.inbox)
              _NotifRow(
                leading: PinkyAvatar(seed: h.fromSeed, size: 44),
                text: '${aliasOf(context, h.fromSeed)} ${context.tr('helloFrom')} ${context.tr('hello${h.kind}')}',
                fresh: h.fresh,
              ),
            _NotifRow(
              leading: IconTile(icon: Icons.event_rounded, color: RymaColors.lilac),
              text: '${context.tr('notifReminder')} ${_date(context, s.nextCheck)}',
              fresh: false,
            ),
          ]),
        ),
      ),
    ),
  );
  s.readAll();
}

class _NotifRow extends StatelessWidget {
  const _NotifRow({required this.leading, required this.text, required this.fresh, this.action, this.onAction});
  final Widget leading;
  final String text;
  final bool fresh;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          leading,
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: RymaText.body.copyWith(fontWeight: fresh ? FontWeight.w800 : FontWeight.w500))),
          if (fresh) Container(width: 9, height: 9, margin: const EdgeInsets.symmetric(horizontal: 6), decoration: BoxDecoration(color: RymaColors.rose, shape: BoxShape.circle)),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ]),
      );
}
