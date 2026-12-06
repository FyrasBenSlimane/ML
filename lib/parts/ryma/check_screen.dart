import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:neuroscan/theme.dart';

import 'garden_visit_screen.dart';
import 'ryma_fx.dart';
import 'ryma_i18n.dart';
import 'ryma_link.dart';
import 'ryma_music.dart';
import 'ryma_state.dart';
import 'ryma_ui.dart';
import 'ryma_widgets.dart';

/// RYMA'S PART — « Me vérifier »: Richa's monthly self-check guide, for every woman, even far from a clinic.
/// Five animated steps (a little film that can play by itself), what to tell a doctor about, then
/// "I did my self-check" → this month's flower blooms and the 🔥 grows. "I noticed something" → tell a doctor /
/// find a clinic. Abstract drawings only, no body photos; the self-check never replaces a doctor.
class CheckScreen extends StatelessWidget {
  const CheckScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    return PinkyPage(
      titleKey: 'spotCheck',
      embedded: embedded,
      builder: (context) => ListenableBuilder(
        listenable: PinkyPromiseStore.instance,
        builder: (context, _) {
          final s = PinkyPromiseStore.instance;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            RichaSays(text: context.tr('checkIntro'), voice: 'checkIntro'),
            // the month's status + the planned day
            GlassCard(
              gradient: RymaColors.hero,
              child: Row(children: [
                IconTile(icon: s.keptThisMonth ? Icons.check_circle_rounded : Icons.event_rounded, color: s.keptThisMonth ? RymaColors.mint : RymaColors.lilac, size: 48),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(context.tr(s.keptThisMonth ? 'doneThisMonth' : 'monthCheck'), style: RymaText.headline),
                    const SizedBox(height: 2),
                    Text(context.tr('checkWhen'), style: RymaText.caption),
                  ]),
                ),
              ]),
            ),
            const GlassCard(child: _StepFilm()),
            GlassCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  IconTile(icon: Icons.visibility_rounded, color: RymaColors.peach, size: 38),
                  const SizedBox(width: 12),
                  Expanded(child: Text(context.tr('noticeT'), style: RymaText.headline)),
                ]),
                const SizedBox(height: 10),
                for (final line in context.tr('noticeB').split(' · '))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(width: 7, height: 7, margin: const EdgeInsetsDirectional.only(top: 7, end: 10), decoration: const BoxDecoration(gradient: RymaColors.accent, shape: BoxShape.circle)),
                      Expanded(
                          child: Text(line.isEmpty ? line : line[0].toUpperCase() + line.substring(1).replaceAll(RegExp(r'\.$'), ''), style: RymaText.body)),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(height: 4),
            if (s.keptThisMonth)
              Center(child: StatusPill(context.tr('doneAlready'), color: RymaColors.mint, icon: Icons.check_circle_rounded))
            else
              PrimaryButton(
                label: context.tr('doneBtn'),
                icon: Icons.local_florist_rounded,
                expand: true,
                onTap: () {
                  s.keepThisMonth();
                  showBloom(context);
                },
              ),
            const SizedBox(height: 12),
            Center(child: SoftButton(label: context.tr('noticedBtn'), icon: Icons.favorite_border_rounded, color: RymaColors.lilac, onTap: () => _noticed(context))),
          ]);
        },
      ),
    );
  }

  void _noticed(BuildContext context) {
    RymaSfx.pop();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => RymaLocalized(
        builder: (context) => Padding(
          padding: const EdgeInsets.all(12),
          child: GlassCard(
            color: RymaColors.surface,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              RichaSays(text: context.tr('noticedT'), size: 84, voice: 'noticedT'),
              Text(context.tr('noticedB'), textAlign: TextAlign.center, style: RymaText.body),
              const SizedBox(height: 18),
              PrimaryButton(
                label: context.tr('tellDoctor'),
                icon: Icons.medical_services_rounded,
                expand: true,
                onTap: () {
                  RymaSfx.hello();
                  // TODO(integration): send a "please call me" notification to the doctor through FullaStore / the API.
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(behavior: SnackBarBehavior.floating, backgroundColor: RymaColors.ink, content: Text(context.tr('toldDoctor'))));
                },
              ),
              const SizedBox(height: 10),
              Center(
                child: SoftButton(
                  label: context.tr('findClinic'),
                  icon: Icons.place_rounded,
                  onTap: () {
                    final q = switch (rymaLang.value) { RymaLang.fr => 'mammographie', RymaLang.en => 'mammography', RymaLang.ar => 'تصوير الثدي' };
                    if (!openLink('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(q)}')) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(behavior: SnackBarBehavior.floating, backgroundColor: RymaColors.ink, content: Text(context.tr('clinicWeb'))));
                    }
                  },
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
// ---------------------------------------------------------------- the five steps, as a little film

class _StepFilm extends StatefulWidget {
  const _StepFilm();

  @override
  State<_StepFilm> createState() => _StepFilmState();
}

class _StepFilmState extends State<_StepFilm> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(minutes: 10))..repeat();
  int _step = 0;
  Timer? _play;

  @override
  void dispose() {
    _clock.dispose();
    _play?.cancel();
    super.dispose();
  }

  void _go(int s) {
    RymaSfx.pop();
    setState(() => _step = s.clamp(0, 4));
  }

  void _toggle() {
    setState(() {
      if (_play != null) {
        _play!.cancel();
        _play = null;
      } else {
        _play = Timer.periodic(const Duration(seconds: 7), (_) {
          if (!mounted) return;
          setState(() => _step = (_step + 1) % 5);
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Column(children: [
      Row(children: [
        IconTile(icon: Icons.movie_filter_rounded, color: RymaColors.rose, size: 38),
        const SizedBox(width: 12),
        Expanded(child: Text(context.tr('checkVideo'), style: RymaText.headline)),
        IconButton.filledTonal(
          tooltip: context.tr('checkVideo'),
          onPressed: _toggle,
          icon: Icon(_play == null ? Icons.play_arrow_rounded : Icons.pause_rounded, color: NsColors.pink),
        ),
      ]),
      AspectRatio(
        aspectRatio: 16 / 10,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: AnimatedBuilder(
            animation: _clock,
            builder: (context, _) => CustomPaint(painter: _StepPainter(_step, still ? 2.0 : _clock.value * 600)),
          ),
        ),
      ),
      const SizedBox(height: 12),
      // step dots
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < 5; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == _step ? 22 : 9,
            height: 9,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), gradient: i == _step ? RymaColors.accent : null, color: i == _step ? null : RymaColors.line),
          ),
      ]),
      const SizedBox(height: 10),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: Column(key: ValueKey('$_step${rymaLang.value}'), crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${context.tr('step')} ${_step + 1} · ${context.tr('step${_step + 1}t')}',
              style: RymaText.headline),
          const SizedBox(height: 4),
          Text(context.tr('step${_step + 1}b'), style: RymaText.body),
        ]),
      ),
      const SizedBox(height: 10),
      Row(children: [
        if (_step > 0)
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: NsColors.sub),
            onPressed: () => _go(_step - 1),
            icon: const Icon(Icons.chevron_left_rounded),
            label: Text(context.tr('prev')),
          ),
        const Spacer(),
        if (_step < 4) PrimaryButton(label: context.tr('next'), icon: Icons.chevron_right_rounded, onTap: () => _go(_step + 1)),
      ]),
    ]);
  }
}

/// Abstract, gentle drawings of each step: a mirror with a little figure (look), a fingertip drawing circles,
/// three pressures, the lawn-mower path, the shower. No anatomy photos.
class _StepPainter extends CustomPainter {
  _StepPainter(this.step, this.t);
  final int step;
  final double t;

  static final _finger = Paint()..color = hexColor(0xE2457F);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size,
        Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(size.width, size.height), FullaTheme.dark ? [hexColor(0x3A2650), hexColor(0x2E2A5C), hexColor(0x1F3A55)] : [hexColor(0xFFEAF4), hexColor(0xEFE6FF), hexColor(0xE3F6FF)], const [0, 0.55, 1]));
    for (var k = 0; k < 7; k++) {
      final p = Offset((k * 0.17 + 0.05) * size.width, (0.15 + 0.7 * ((k * 0.37) % 1)) * size.height);
      drawStar(canvas, p, 4 + 2 * math.sin(t * 2 + k), Paint()..color = Colors.white.withValues(alpha: 0.9), angle: t * 0.3 + k);
    }
    final c = size.center(Offset.zero);
    final R = size.shortestSide * 0.34;
    switch (step) {
      case 0:
        _look(canvas, c, R);
      case 1:
        _area(canvas, c, R);
        _circles(canvas, c, R);
      case 2:
        _area(canvas, c, R);
        _pressures(canvas, c, R);
      case 3:
        _area(canvas, c, R);
        _lawn(canvas, c, R);
      default:
        _area(canvas, c, R);
        _shower(canvas, c, R, size);
    }
  }

  /// The soft area to check (a round cushion) and the armpit corner (a dotted little circle).
  void _area(Canvas canvas, Offset c, double R) {
    canvas.drawCircle(c, R * 1.08, Paint()
      ..color = hexColor(0xFFB3D6).withValues(alpha: 0.35)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, R * 0.15));
    canvas.drawCircle(c, R, Paint()..shader = ui.Gradient.radial(c - Offset(R * 0.3, R * 0.35), R * 1.3, [Colors.white, hexColor(0xFFD9E9)]));
    canvas.drawCircle(c, R * 0.09, Paint()..color = hexColor(0xF4B6CF));
    final arm = c + Offset(R * 1.25, -R * 0.75);
    for (var k = 0; k < 16; k++) {
      final a = k / 16 * 2 * math.pi;
      canvas.drawCircle(arm + Offset(math.cos(a), math.sin(a)) * R * 0.28, R * 0.025, Paint()..color = hexColor(0xC9B8FF));
    }
  }

  void _fingertip(Canvas canvas, Offset p, double R, {double press = 0}) {
    canvas.drawCircle(p, R * (0.2 + 0.08 * press), Paint()
      ..color = hexColor(0xFF8FC2).withValues(alpha: 0.35)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, R * 0.08));
    for (final dx in [-1.0, 0.0, 1.0]) {
      canvas.drawCircle(p + Offset(dx * R * 0.1, dx.abs() * R * 0.03), R * 0.055 * (1 + 0.25 * press), _finger);
    }
  }

  void _look(Canvas canvas, Offset c, double R) {
    final mirror = Rect.fromCenter(center: c, width: R * 1.5, height: R * 2.05);
    canvas.drawOval(mirror.inflate(R * 0.09), Paint()..shader = ui.Gradient.linear(mirror.topLeft, mirror.bottomRight, [hexColor(0xFFD45C), hexColor(0xFF8FC2)]));
    canvas.drawOval(mirror, Paint()..shader = ui.Gradient.linear(mirror.topLeft, mirror.bottomRight, [Colors.white, hexColor(0xDDEBFF)]));
    canvas.drawLine(mirror.topLeft + Offset(R * 0.35, R * 0.45), mirror.topLeft + Offset(R * 0.6, R * 0.2),
        Paint()
          ..color = Colors.white
          ..strokeWidth = R * 0.06
          ..strokeCap = StrokeCap.round);
    // a little figure taking the three poses: arms down · hands on hips · arms up
    final pose = (t / 1.6).floor() % 3;
    final ink = Paint()
      ..color = hexColor(0xB06AA8)
      ..strokeWidth = R * 0.07
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final head = c - Offset(0, R * 0.5);
    canvas.drawCircle(head, R * 0.15, Paint()..color = hexColor(0xF7D3BF));
    canvas.drawCircle(head - Offset(0, R * 0.08), R * 0.16, Paint()..color = hexColor(0xC99BF0));
    canvas.drawCircle(head + Offset(0, R * 0.03), R * 0.12, Paint()..color = hexColor(0xF7D3BF));
    canvas.drawLine(head + Offset(0, R * 0.17), c + Offset(0, R * 0.35), ink);
    canvas.drawPath(
        Path()
          ..moveTo(c.dx - R * 0.22, c.dy + R * 0.7)
          ..lineTo(c.dx, c.dy + R * 0.3)
          ..lineTo(c.dx + R * 0.22, c.dy + R * 0.7),
        ink);
    final sh = head + Offset(0, R * 0.25);
    for (final s in [-1.0, 1.0]) {
      final arm = switch (pose) {
        0 => Path()..moveTo(sh.dx, sh.dy)..lineTo(sh.dx + s * R * 0.22, sh.dy + R * 0.45),
        1 => Path()..moveTo(sh.dx, sh.dy)..lineTo(sh.dx + s * R * 0.3, sh.dy + R * 0.2)..lineTo(sh.dx + s * R * 0.08, sh.dy + R * 0.42),
        _ => Path()..moveTo(sh.dx, sh.dy)..lineTo(sh.dx + s * R * 0.25, sh.dy - R * 0.25)..lineTo(sh.dx + s * R * 0.2, sh.dy - R * 0.55),
      };
      canvas.drawPath(arm, ink);
    }
    for (var k = 0; k < 3; k++) {
      canvas.drawCircle(c + Offset((k - 1) * R * 0.3, R * 1.22), R * 0.06, Paint()..color = hexColor(k == pose ? 0xE2457F : 0xF3DCEB));
    }
  }

  void _circles(Canvas canvas, Offset c, double R) {
    Offset at(double tt) {
      final a = tt * 0.55;
      final ring = R * (0.3 + 0.55 * (0.5 + 0.5 * math.sin(tt * 0.13)));
      return c + Offset(math.cos(a), math.sin(a)) * ring + Offset(math.cos(tt * 6), math.sin(tt * 6)) * R * 0.08;
    }
    for (var k = 40; k >= 1; k--) {
      canvas.drawCircle(at(t - k * 0.04), R * 0.025, Paint()..color = hexColor(0xFF8FC2).withValues(alpha: 0.6 * (1 - k / 41)));
    }
    _fingertip(canvas, at(t), R);
  }

  void _pressures(Canvas canvas, Offset c, double R) {
    final phase = (t / 1.2) % 3; // light → medium → firm
    final level = phase.floor();
    final p = c + Offset(-R * 0.35, -R * 0.1);
    for (var k = 0; k < 3; k++) {
      final on = k <= level;
      canvas.drawCircle(p, R * (0.22 + 0.17 * k), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = R * 0.04
        ..color = hexColor([0xFFB3D6, 0xC9B8FF, 0x9B7BE0][k]).withValues(alpha: on ? 0.9 : 0.2));
    }
    _fingertip(canvas, p, R, press: level / 2 + 0.2 * math.sin((phase % 1) * math.pi));
    for (var k = 0; k < 3; k++) {
      canvas.drawCircle(c + Offset(R * 0.6, (k - 1) * R * 0.32), R * (0.05 + 0.03 * k), Paint()..color = hexColor(k <= level ? 0xE2457F : 0xF3DCEB));
    }
  }

  void _lawn(Canvas canvas, Offset c, double R) {
    const lanes = 7;
    final total = (t * 0.35) % lanes; // lanes travelled so far
    final w = 2 * R / lanes;
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: R)));
    final path = Paint()
      ..color = hexColor(0xC9B8FF)
      ..strokeWidth = R * 0.05
      ..strokeCap = StrokeCap.round;
    Offset tip = c;
    for (var i = 0; i <= total.floor() && i < lanes; i++) {
      final x = c.dx - R + w * (i + 0.5);
      final frac = i < total.floor() ? 1.0 : total % 1;
      final down = i.isEven;
      final y0 = down ? c.dy - R : c.dy + R, y1 = down ? c.dy + R : c.dy - R;
      tip = Offset(x, y0 + (y1 - y0) * frac);
      canvas.drawLine(Offset(x, y0), tip, path);
    }
    canvas.restore();
    _fingertip(canvas, tip, R);
  }

  void _shower(Canvas canvas, Offset c, double R, Size size) {
    for (var k = 0; k < 14; k++) {
      final x = (k * 0.071 + 0.02) * size.width;
      final y = ((t * 0.6 + k * 0.29) % 1) * size.height;
      canvas.drawPath(
          Path()
            ..moveTo(x, y - 7)
            ..quadraticBezierTo(x + 4, y + 2, x, y + 4)
            ..quadraticBezierTo(x - 4, y + 2, x, y - 7),
          Paint()..color = hexColor(0x9ED8F5).withValues(alpha: 0.8));
    }
    for (var k = 0; k < 5; k++) {
      final a = t * 0.8 + k * 1.3;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a * 1.3)) * R * 0.75, R * (0.06 + 0.02 * math.sin(t * 3 + k)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = Colors.white);
    }
    final a = t * 0.9;
    _fingertip(canvas, c + Offset(math.cos(a), math.sin(a)) * R * 0.45 + Offset(math.cos(a * 6), math.sin(a * 6)) * R * 0.08, R);
  }

  @override
  bool shouldRepaint(covariant _StepPainter old) => old.t != t || old.step != step;
}
