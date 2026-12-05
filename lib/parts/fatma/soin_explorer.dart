import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/fx3d.dart';
import 'package:neuroscan/widgets/speech.dart';

/// Modes de l'exploration poétique des soins (côté patiente, sans jargon ni score).
enum CareVisualMode { flower, surgery, radio, hormono, chemo }

class CareModeInfo {
  const CareModeInfo({
    required this.mode,
    required this.label,
    required this.subtitle,
    required this.title,
    required this.story,
    required this.reassure,
    required this.color,
    required this.icon,
  });

  final CareVisualMode mode;
  final String label, subtitle, title, story, reassure;
  final Color color;
  final IconData icon;
}

const _catalog = <CareVisualMode, CareModeInfo>{
  CareVisualMode.flower: CareModeInfo(
    mode: CareVisualMode.flower,
    label: 'Ton parcours',
    subtitle: 'Soin sur mesure',
    title: 'Un accompagnement pensé pour toi',
    story: 'Ton médecin a choisi des étapes douces et adaptées à ta situation, pour prendre soin de toi sans traitement inutile.',
    reassure: 'Touche la fleur dans le ciel pour faire danser la lumière ✨',
    color: Color(0xFFE2457F),
    icon: Icons.local_florist_rounded,
  ),
  CareVisualMode.surgery: CareModeInfo(
    mode: CareVisualMode.surgery,
    label: 'Chirurgie',
    subtitle: 'Retirer la zone gênante',
    title: 'Enlever uniquement ce qui doit partir',
    story: 'Le chirurgien retire doucement la zone malade (comme une petite graine abîmée), tout en protégeant au maximum le reste du sein.',
    reassure: 'Le cœur reste préservé et l’équipe veille à ton confort après l’opération.',
    color: Color(0xFFF06CA0),
    icon: Icons.auto_awesome_rounded,
  ),
  CareVisualMode.radio: CareModeInfo(
    mode: CareVisualMode.radio,
    label: 'Radiothérapie',
    subtitle: 'Rayons ciblés sur le sein',
    title: 'Des rayons précis, sans douleur',
    story: 'Comme un faisceau de lumière ciblé sur un seul endroit, les rayons agissent uniquement sur le sein pour éliminer les cellules qui resteraient.',
    reassure: 'Le reste du corps n’est pas touché et chaque séance dure seulement quelques minutes.',
    color: Color(0xFFF2A649),
    icon: Icons.wb_sunny_rounded,
  ),
  CareVisualMode.hormono: CareModeInfo(
    mode: CareVisualMode.hormono,
    label: 'Hormonothérapie',
    subtitle: 'Comprimé protecteur quotidien',
    title: 'Un comprimé chaque jour pour te protéger',
    story: 'Si la tumeur réagit aux hormones, un petit comprimé quotidien forme un bouclier qui empêche ces signaux de la nourrir.',
    reassure: 'Un geste simple chaque jour pour éviter que la maladie revienne.',
    color: Color(0xFF8B6FE8),
    icon: Icons.shield_rounded,
  ),
  CareVisualMode.chemo: CareModeInfo(
    mode: CareVisualMode.chemo,
    label: 'Chimiothérapie',
    subtitle: 'Soin dans tout le corps',
    title: 'Des médicaments qui protègent tout le corps',
    story: 'Alors que la chirurgie ou les rayons agissent à un seul endroit, la chimiothérapie circule dans le sang pour nettoyer les cellules malades partout dans le corps.',
    reassure: 'La fatigue et la chute de cheveux sont temporaires : une fois les cures finies, tout repousse doucement.',
    color: Color(0xFF429EE6),
    icon: Icons.water_drop_rounded,
  ),
};

CareVisualMode careModeForStep(String step) {
  final s = step.toLowerCase();
  if (s.contains('chirurg')) return CareVisualMode.surgery;
  if (s.contains('radio')) return CareVisualMode.radio;
  if (s.contains('hormon')) return CareVisualMode.hormono;
  if (s.contains('chimio')) return CareVisualMode.chemo;
  return CareVisualMode.flower;
}

CareModeInfo careInfoForStep(String step) => _catalog[careModeForStep(step)]!;

/// PARTIE FATMA — Animation poétique intégrée dans « Mon plan de soin ».
/// N'affiche que le traitement sélectionné parmi ceux choisis par le médecin.
class SoinExplorer extends StatefulWidget {
  const SoinExplorer({
    super.key,
    required this.selectedStep,
    this.stepIndex,
    this.onAskFatma,
  });

  final String selectedStep;
  final int? stepIndex;
  final VoidCallback? onAskFatma;

  @override
  State<SoinExplorer> createState() => _SoinExplorerState();
}

class _SoinExplorerState extends State<SoinExplorer> with TickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(seconds: 12))..repeat();
  late final AnimationController _phase = AnimationController(vsync: this, duration: const Duration(milliseconds: 5200))..repeat();
  late final AnimationController _ripple = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  Offset? _tapNorm;
  bool _speaking = false;

  CareVisualMode get _mode => careModeForStep(widget.selectedStep);
  CareModeInfo get _info => _catalog[_mode]!;

  @override
  void didUpdateWidget(covariant SoinExplorer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedStep != widget.selectedStep) {
      _phase.forward(from: 0);
      _phase.repeat();
      if (_speaking) _speakCurrent();
    }
  }

  @override
  void dispose() {
    stopSpeaking();
    _loop.dispose();
    _phase.dispose();
    _ripple.dispose();
    super.dispose();
  }

  void _onCanvasTap(TapDownDetails d, Size size) {
    setState(() {
      _tapNorm = Offset(
        (d.localPosition.dx / size.width).clamp(0.1, 0.9),
        (d.localPosition.dy / size.height).clamp(0.1, 0.9),
      );
    });
    _ripple.forward(from: 0);
  }

  void _toggleVoice() {
    if (_speaking) {
      stopSpeaking();
      setState(() => _speaking = false);
    } else {
      setState(() => _speaking = true);
      _speakCurrent();
    }
  }

  void _speakCurrent() {
    stopSpeaking();
    final info = _info;
    speakNow(
      cleanForSpeech('${info.label}. ${info.title}. ${info.story} ${info.reassure}'),
      pitch: 1.05,
      rate: 0.98,
      onEnd: () {
        if (mounted) setState(() => _speaking = false);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    return ClayCard(
      radius: 30,
      padding: const EdgeInsets.all(20),
      shadow: const Color(0xFF4F2B78),
      bottom: const Color(0xFFF6EEFF),
      child: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth > 720;
        final stage = _stageWidget(info, height: wide ? 330 : 260);
        final story = _storyPanel(info);
        if (wide) {
          return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(flex: 11, child: stage),
            const SizedBox(width: 22),
            Expanded(flex: 10, child: story),
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          stage,
          const SizedBox(height: 18),
          story,
        ]);
      }),
    );
  }

  Widget _stageWidget(CareModeInfo info, {required double height}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: LayoutBuilder(builder: (context, box) {
        final sz = Size(box.maxWidth, height);
        return GestureDetector(
          onTapDown: (d) => _onCanvasTap(d, sz),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Container(
              height: height,
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.15),
                  radius: 1.05,
                  colors: [Color(0xFF2B1848), Color(0xFF140A28), Color(0xFF0C0618)],
                ),
              ),
              child: Stack(children: [
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_loop, _phase, _ripple]),
                    builder: (_, _) => CustomPaint(
                      painter: _PoeticCarePainter(
                        mode: _mode,
                        loop: _loop.value,
                        phase: _phase.value,
                        ripple: _ripple.value,
                        tapNorm: _tapNorm,
                        accent: info.color,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  top: 14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(info.icon, size: 15, color: lighten(info.color, 0.35)),
                      const SizedBox(width: 6),
                      Text(info.subtitle, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        );
      }),
    );
  }

  Widget _storyPanel(CareModeInfo info) {
    final badgeText = widget.stepIndex != null ? 'Étape ${widget.stepIndex! + 1} · ${widget.selectedStep}' : info.label;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: Column(
        key: ValueKey('${info.mode}-${widget.stepIndex}'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: info.color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Orb(color: info.color, size: 18, child: Icon(info.icon, size: 11)),
              const SizedBox(width: 8),
              Text(badgeText, style: TextStyle(color: darken(info.color, 0.18), fontWeight: FontWeight.w800, fontSize: 13)),
            ]),
          ),
          const SizedBox(height: 12),
          Text(info.title, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: NsColors.ink, height: 1.15)),
          const SizedBox(height: 10),
          Text(info.story, style: const TextStyle(fontSize: 15.5, color: NsColors.ink, height: 1.48)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: insetDecoration(color: const Color(0xFFFBEAF5), radius: 18),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.favorite_rounded, color: NsColors.pink, size: 18),
              const SizedBox(width: 10),
              Expanded(child: Text(info.reassure, style: const TextStyle(fontSize: 13.5, color: NsColors.sub, fontWeight: FontWeight.w700, height: 1.35))),
            ]),
          ),
          const SizedBox(height: 16),
          Wrap(spacing: 10, runSpacing: 10, children: [
            Pill3D(
              height: 42,
              color: _speaking ? const Color(0xFF7D63D9) : info.color,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              onTap: _toggleVoice,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(_speaking ? Icons.stop_rounded : Icons.volume_up_rounded, size: 18),
                const SizedBox(width: 7),
                Text(_speaking ? 'Couper la voix' : 'Écouter l’explication', style: const TextStyle(fontSize: 13.5)),
              ]),
            ),
            if (widget.onAskFatma != null)
              Pill3D(
                height: 42,
                color: const Color(0xFF6E8FD8),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                onTap: widget.onAskFatma,
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.chat_bubble_rounded, size: 16),
                  SizedBox(width: 7),
                  Text('Parler à Fatma', style: TextStyle(fontSize: 13.5)),
                ]),
              ),
          ]),
        ],
      ),
    );
  }
}

class _PoeticCarePainter extends CustomPainter {
  _PoeticCarePainter({
    required this.mode,
    required this.loop,
    required this.phase,
    required this.ripple,
    required this.tapNorm,
    required this.accent,
  });

  final CareVisualMode mode;
  final double loop, phase, ripple;
  final Offset? tapNorm;
  final Color accent;

  static final _stars = List.generate(48, (i) {
    final r = math.Random(i * 37 + 11);
    return (r.nextDouble(), r.nextDouble() * 0.82, 0.8 + r.nextDouble() * 1.6, r.nextDouble() * 6.28);
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final starP = Paint();
    for (final s in _stars) {
      final alpha = 0.25 + 0.65 * (0.5 + 0.5 * math.sin(loop * 2 * math.pi * 3 + s.$4));
      starP.color = Colors.white.withValues(alpha: alpha);
      canvas.drawCircle(Offset(s.$1 * w, s.$2 * h), s.$3, starP);
    }

    final groundPath = Path()
      ..moveTo(0, h * 0.83)
      ..quadraticBezierTo(w * 0.5, h * 0.76, w, h * 0.83)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      groundPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF28194A), Color(0xFF150B2A)],
        ).createShader(Rect.fromLTWH(0, h * 0.75, w, h * 0.25)),
    );

    _paintSingleFlowerScene(canvas, size);

    if (tapNorm != null && ripple > 0 && ripple < 1) {
      final center = Offset(tapNorm!.dx * w, tapNorm!.dy * h);
      final rad = 18 + ripple * 110;
      canvas.drawCircle(
        center,
        rad,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * (1 - ripple)
          ..color = lighten(accent, 0.45).withValues(alpha: (1 - ripple) * 0.75),
      );
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 3 + ripple * 1.4;
        final p = center + Offset(math.cos(a), math.sin(a)) * (rad * 0.85);
        canvas.drawCircle(p, 3.2 * (1 - ripple), Paint()..color = const Color(0xFFFFD6EC).withValues(alpha: 1 - ripple));
      }
    }
  }

  void _paintSingleFlowerScene(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final base = Offset(w * 0.5, h * 0.83);
    final sway = math.sin(loop * 2 * math.pi) * 6;
    final head = Offset(w * 0.5 + sway, h * 0.46 + math.sin(loop * 2 * math.pi * 2) * 3);
    final flowerR = math.min(w, h) * 0.22;

    canvas.drawCircle(
      head,
      flowerR * 1.65,
      Paint()
        ..shader = RadialGradient(
          colors: [accent.withValues(alpha: 0.35), accent.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: head, radius: flowerR * 1.65)),
    );

    _drawStem(canvas, base, head, flowerR);

    final missingPetal = mode == CareVisualMode.chemo && phase > 0.25 && phase < 0.72;
    final regrow = mode == CareVisualMode.chemo && phase >= 0.72 ? ((phase - 0.72) / 0.28).clamp(0.0, 1.0) : 1.0;
    final highlightIdx = mode == CareVisualMode.radio ? 1 : -1;
    _drawFlower(
      canvas,
      head,
      flowerR,
      petalColor: mode == CareVisualMode.chemo ? const Color(0xFFFFA3CB) : const Color(0xFFFF7CB4),
      highlightPetal: highlightIdx,
      highlightStrength: mode == CareVisualMode.radio ? (0.5 + 0.5 * math.sin(phase * 2 * math.pi * 3)) : 0,
      seventhPetalScale: missingPetal ? 0.0 : regrow,
    );

    switch (mode) {
      case CareVisualMode.flower:
        _paintFireflies(canvas, head, flowerR * 1.5);
        break;
      case CareVisualMode.surgery:
        _paintSurgerySeed(canvas, head, flowerR);
        break;
      case CareVisualMode.radio:
        _paintRadioBeam(canvas, head, flowerR);
        break;
      case CareVisualMode.hormono:
        _paintShield(canvas, head, flowerR);
        break;
      case CareVisualMode.chemo:
        _paintChemoCirculation(canvas, base, head, flowerR);
        _paintFloatingPetal(canvas, head, flowerR);
        break;
    }
  }

  void _drawStem(Canvas canvas, Offset base, Offset head, double flowerR) {
    final ctrl = Offset((base.dx + head.dx) / 2 - 12, (base.dy + head.dy) / 2);
    final path = Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(ctrl.dx, ctrl.dy, head.dx, head.dy + flowerR * 0.35);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF5DC48E),
    );
    final mid = Offset((base.dx + head.dx) / 2 - 5, (base.dy + head.dy) / 2 + 12);
    for (final dir in [-1.0, 1.0]) {
      final leaf = Path()
        ..moveTo(mid.dx, mid.dy)
        ..quadraticBezierTo(mid.dx + dir * 32, mid.dy - 18, mid.dx + dir * 42, mid.dy - 4)
        ..quadraticBezierTo(mid.dx + dir * 24, mid.dy + 12, mid.dx, mid.dy);
      canvas.drawPath(leaf, Paint()..color = const Color(0xFF4FB37E));
    }
  }

  void _drawFlower(
    Canvas canvas,
    Offset c,
    double r, {
    required Color petalColor,
    int highlightPetal = -1,
    double highlightStrength = 0,
    double seventhPetalScale = 1.0,
  }) {
    const n = 8;
    for (var i = 0; i < n; i++) {
      final scale = (i == 6) ? seventhPetalScale : 1.0;
      if (scale <= 0.02) continue;
      final angle = i * (2 * math.pi / n) + loop * 0.25;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(angle);
      final pr = r * scale;
      final rect = Rect.fromCenter(center: Offset(0, -pr * 0.68), width: pr * 0.62, height: pr * 1.12);
      final isHit = i == highlightPetal;
      final col = isHit ? Color.lerp(petalColor, const Color(0xFFFFE58F), highlightStrength * 0.7)! : petalColor;
      canvas.drawOval(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [lighten(col, 0.35), col],
          ).createShader(rect),
      );
      if (isHit && highlightStrength > 0.1) {
        canvas.drawOval(
          rect.inflate(4),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = const Color(0xFFFFE58F).withValues(alpha: highlightStrength * 0.8),
        );
      }
      canvas.restore();
    }
    canvas.drawCircle(
      c,
      r * 0.34,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFFFF4B8), Color(0xFFFFBE55)],
        ).createShader(Rect.fromCircle(center: c, radius: r * 0.34)),
    );
  }

  void _paintFireflies(Canvas canvas, Offset c, double radius) {
    for (var i = 0; i < 12; i++) {
      final a = i * (2 * math.pi / 12) + loop * 2 * math.pi;
      final dist = radius * (0.72 + 0.22 * math.sin(loop * 2 * math.pi * 2 + i));
      final p = c + Offset(math.cos(a) * dist, math.sin(a) * dist * 0.85);
      canvas.drawCircle(p, 4.5, Paint()..color = const Color(0xFFFFE49E).withValues(alpha: 0.25));
      canvas.drawCircle(p, 2.2, Paint()..color = const Color(0xFFFFF3CC));
    }
  }

  void _paintSurgerySeed(Canvas canvas, Offset c, double r) {
    final start = c + Offset(r * 0.28, -r * 0.18);
    if (phase < 0.78) {
      final lift = phase < 0.35 ? 0.0 : ((phase - 0.35) / 0.43);
      final ease = Curves.easeInOutCubic.transform(lift);
      final pos = Offset.lerp(start, start + Offset(14, -r * 1.35), ease)!;
      if (lift > 0) {
        canvas.drawLine(
          pos,
          Offset(pos.dx, 0),
          Paint()
            ..color = const Color(0xFFFFAED3).withValues(alpha: 0.75)
            ..strokeWidth = 2,
        );
      }
      canvas.drawCircle(pos, 10, Paint()..color = const Color(0xFF472F5F));
      canvas.drawCircle(pos, 12, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = const Color(0xFFFFB5D8).withValues(alpha: 0.7));
    } else {
      final burst = (phase - 0.78) / 0.22;
      final pos = start + Offset(14, -r * 1.35);
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4 + burst;
        final sp = pos + Offset(math.cos(a), math.sin(a)) * (10 + burst * 45);
        canvas.drawCircle(sp, 3.5 * (1 - burst), Paint()..color = const Color(0xFFFFE2F1).withValues(alpha: 1 - burst));
      }
    }
  }

  void _paintRadioBeam(Canvas canvas, Offset c, double r) {
    final target = c + Offset(r * 0.45, -r * 0.45);
    final pulse = 0.55 + 0.45 * math.sin(phase * 2 * math.pi * 3);
    final beam = Path()
      ..moveTo(target.dx - 16, 0)
      ..lineTo(target.dx + 16, 0)
      ..lineTo(target.dx + 28, target.dy)
      ..lineTo(target.dx - 28, target.dy)
      ..close();
    canvas.drawPath(
      beam,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0xFFFFE082).withValues(alpha: 0.05), const Color(0xFFFFCC66).withValues(alpha: 0.32 * pulse)],
        ).createShader(Rect.fromLTWH(target.dx - 30, 0, 60, target.dy)),
    );
    canvas.drawCircle(
      target,
      26 * (0.9 + 0.15 * pulse),
      Paint()..color = const Color(0xFFFFD875).withValues(alpha: 0.35 * pulse),
    );
  }

  void _paintShield(Canvas canvas, Offset c, double r) {
    const tint = Color(0xFFA98CFF);
    final shieldR = r * 1.38;
    final breath = 1.0 + 0.03 * math.sin(loop * 2 * math.pi * 2);
    final rad = shieldR * breath;
    canvas.drawCircle(
      c,
      rad,
      Paint()
        ..shader = RadialGradient(
          stops: const [0.65, 1.0],
          colors: [tint.withValues(alpha: 0.02), tint.withValues(alpha: 0.28)],
        ).createShader(Rect.fromCircle(center: c, radius: rad)),
    );
    canvas.drawCircle(
      c,
      rad,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..color = lighten(tint, 0.35).withValues(alpha: 0.75),
    );
    for (var i = 0; i < 4; i++) {
      final a = i * (math.pi / 2) + 0.4;
      final t = (phase + i * 0.25) % 1.0;
      final dist = rad + 8 + (t < 0.5 ? (0.5 - t) * 55 : (t - 0.5) * 70);
      final p = c + Offset(math.cos(a), math.sin(a)) * dist;
      canvas.drawCircle(p, 4, Paint()..color = Colors.white.withValues(alpha: 0.45));
    }
  }

  void _paintChemoCirculation(Canvas canvas, Offset base, Offset head, double r) {
    // Perles lumineuses qui remontent le long de la tige puis circulent dans chaque pétale
    final ctrl = Offset((base.dx + head.dx) / 2 - 12, (base.dy + head.dy) / 2);
    final stemEnd = Offset(head.dx, head.dy + r * 0.2);
    for (var i = 0; i < 4; i++) {
      final t = (phase * 1.5 + i * 0.25) % 1.0;
      final omt = 1 - t;
      final pos = Offset(
        omt * omt * base.dx + 2 * omt * t * ctrl.dx + t * t * stemEnd.dx,
        omt * omt * base.dy + 2 * omt * t * ctrl.dy + t * t * stemEnd.dy,
      );
      canvas.drawCircle(pos, 5.5, Paint()..color = const Color(0xFF8BE0FF).withValues(alpha: 0.35));
      canvas.drawCircle(pos, 2.8, Paint()..color = const Color(0xFFD6F5FF));
    }
    for (var i = 0; i < 8; i++) {
      final angle = i * (2 * math.pi / 8) + loop * 0.25 - math.pi / 2;
      final t = (phase * 1.4 + i * 0.125) % 1.0;
      final dist = r * (0.18 + 0.92 * t);
      final pos = head + Offset(math.cos(angle), math.sin(angle)) * dist;
      final fade = 1 - (t * 0.7);
      canvas.drawCircle(pos, 5.5 * fade, Paint()..color = const Color(0xFF5DC4FF).withValues(alpha: 0.4 * fade));
      canvas.drawCircle(pos, 2.6 * fade, Paint()..color = const Color(0xFFE0F7FF).withValues(alpha: fade));
    }
  }

  void _paintFloatingPetal(Canvas canvas, Offset c, double r) {
    if (phase < 0.25 || phase > 0.72) return;
    final t = ((phase - 0.25) / 0.47).clamp(0.0, 1.0);
    final pos = c + Offset(-r * 0.5 - t * 65, -r * 0.3 + math.sin(t * 5) * 14 + t * 55);
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(t * 2.2);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 0.38, height: r * 0.65),
      Paint()..color = const Color(0xFFFFB2D6).withValues(alpha: 1 - t * 0.75),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PoeticCarePainter oldDelegate) => true;
}
