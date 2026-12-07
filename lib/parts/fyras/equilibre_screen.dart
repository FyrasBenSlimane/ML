import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:neuroscan/parts/fyras/fyras_model.dart';
import 'package:neuroscan/store.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/fx3d.dart';
import 'package:neuroscan/widgets/speech.dart';

/// PARTIE FYRAS — Planète Menthe « Mon jardin d'équilibre » (côté patiente, 3D).
/// Une menthe pousse avec ses bilans : une feuille par bilan, une fleur quand un objectif est atteint.
/// Elle touche une feuille pour revoir ce bilan ; « Écouter » lui lit tout en français.
/// Elle ne voit JAMAIS le score du réseau (ressemblance au profil des patientes atteintes), ni le mot « risque ».
class EquilibreScreen extends StatefulWidget {
  const EquilibreScreen({super.key});

  /// Message montré à la patiente (repris tel quel dans l'aperçu du médecin).
  static String message(bool programme) => programme
      ? 'Tu fais partie du programme Fulla Équilibre 🌿\nProchain bilan dans 3 mois.'
      : 'Ton bilan est dans l’habituel. Continue comme ça 🌸';

  static String evo(Evolution e) => switch (e) {
        Evolution.amelioration => 'Tu progresses, bravo 🌿',
        Evolution.stable => 'Stable : on garde le cap',
        Evolution.degradation => 'On en reparle avec ton médecin',
      };

  @override
  State<EquilibreScreen> createState() => _EquilibreScreenState();
}

const _mint = Color(0xFF2FA57A);
const _gardenH = 340.0;

class _EquilibreScreenState extends State<EquilibreScreen> with TickerProviderStateMixin {
  late final AnimationController _grow = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..forward();
  late final AnimationController _wind = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
  bool _celebrated = false;
  int? _picked; // feuille touchée (index du bilan) ; null = le dernier
  bool _speaking = false;

  @override
  void dispose() {
    stopSpeaking();
    _grow.dispose();
    _wind.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Aurora(
        base: const [Color(0xFFE9FBF3), Color(0xFFFFEEF5)],
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
              child: Row(children: [
                IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded, color: NsColors.ink)),
                Image.asset('assets/images/planet_menthe.png', width: 52),
                const SizedBox(width: 10),
                Text('Planète Menthe', style: brandTitle(size: 26, color: NsColors.ok)),
              ]),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: FullaStore.instance,
                builder: (context, _) {
                  final bilans = Bilan.listFrom(FullaStore.instance.current?.bilans);
                  _maybeCelebrate(bilans);
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: _content(bilans),
                      ),
                    ),
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }

  /// Une petite fête quand le dernier contrôle montre un vrai progrès (au-delà du bruit du labo).
  void _maybeCelebrate(List<Bilan> b) {
    if (_celebrated || b.length < 2) return;
    if (FyrasModel.evolution(b[b.length - 2].score, b.last.score) != Evolution.amelioration) return;
    _celebrated = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) celebrate(context);
    });
  }

  /// Objectifs fixés au premier bilan du programme (ils ne bougent plus ensuite).
  static Map<String, double> _objectifs(List<Bilan> bilans) {
    final base = bilans.where((b) => b.programme).firstOrNull;
    return base == null || !bilans.last.programme ? const {} : FyrasModel.objectifs(base.values);
  }

  static bool _reached(List<Bilan> bilans, Map<String, double> obj) =>
      obj.entries.any((e) => bilans.last.values[e.key]! <= e.value);

  /// Jours avant le contrôle (3 mois après le dernier bilan) ; null hors programme.
  static int? _daysToNext(List<Bilan> bilans) {
    if (bilans.isEmpty || !bilans.last.programme) return null;
    final next = DateTime.parse(bilans.last.date).add(const Duration(days: 91));
    final today = DateUtils.dateOnly(DateTime.now());
    return next.difference(today).inDays;
  }

  Widget _content(List<Bilan> bilans) {
    final obj = bilans.isEmpty ? const <String, double>{} : _objectifs(bilans);
    final bloom = bilans.isNotEmpty && (!bilans.last.programme || _reached(bilans, obj));
    final days = _daysToNext(bilans);
    final pick = bilans.isEmpty ? null : (_picked ?? bilans.length - 1).clamp(0, bilans.length - 1);
    return Column(children: [
      _garden(bilans, bloom, pick),
      const SizedBox(height: 14),
      Text(
        bilans.isEmpty
            ? 'Ton jardin commence au premier bilan 🌱'
            : bilans.last.programme
                ? (bloom ? 'Ta menthe a fleuri : un objectif est atteint 🌸' : 'Ta menthe grandit avec toi 🌿')
                : 'Ta menthe est en fleur 🌸',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: NsColors.ink),
      ),
      const SizedBox(height: 6),
      Text(
        bilans.isEmpty
            ? 'Lors du prochain passage, la caravane peut faire une petite prise de sang : '
                'elle aide à prendre soin de ton équilibre (sucre, insuline).'
            : EquilibreScreen.message(bilans.last.programme).split('\n').first,
        textAlign: TextAlign.center,
        style: const TextStyle(color: NsColors.sub, height: 1.4),
      ),
      if (days != null) ...[
        const SizedBox(height: 12),
        _NextChip(days),
      ],
      if (bilans.isNotEmpty) ...[
        const SizedBox(height: 14),
        Pill3D(
          height: 46,
          color: _mint,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          onTap: () => _listen(bilans, obj, days),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(_speaking ? Icons.stop_rounded : Icons.volume_up_rounded, color: Colors.white),
            const SizedBox(width: 8),
            Text(_speaking ? 'Arrêter' : 'Écouter', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          ]),
        ),
      ],
      if (obj.isNotEmpty) ...[
        const SizedBox(height: 18),
        ClayCard(
          radius: 30,
          padding: const EdgeInsets.all(22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Mon chemin', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: NsColors.ink)),
            const Text('Un seul objectif atteint suffit 🌿', style: TextStyle(color: NsColors.sub)),
            for (final MapEntry(key: f, value: target) in obj.entries) ...[
              const SizedBox(height: 16),
              _Path(
                label: FyrasModel.labels[f]!,
                unit: FyrasModel.units[f]!,
                start: bilans.firstWhere((b) => b.programme).values[f]!,
                now: bilans.last.values[f]!,
                target: target,
              ),
            ],
          ]),
        ),
      ],
      if (pick != null) ...[
        const SizedBox(height: 18),
        _bilanCard(bilans, pick),
      ],
      const SizedBox(height: 12),
      const Text('Ce bilan n’est pas un examen du cancer et ne remplace pas la mammographie.',
          textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: NsColors.sub)),
    ]);
  }

  Widget _garden(List<Bilan> bilans, bool bloom, int? pick) {
    final leaves = [
      for (var i = 0; i < bilans.length; i++)
        i == 0 ? Evolution.stable : FyrasModel.evolution(bilans[i - 1].score, bilans[i].score),
    ];
    return ClayCard(
      radius: 34,
      shadow: NsColors.ok,
      bottom: const Color(0xFFE6F7EF),
      padding: EdgeInsets.zero,
      child: LayoutBuilder(builder: (context, box) {
        final size = Size(box.maxWidth, _gardenH);
        return GestureDetector(
          onTapUp: (d) {
            final hit = _GardenPainter.leafAt(size, leaves.length, d.localPosition);
            if (hit != null) setState(() => _picked = hit);
          },
          child: AnimatedBuilder(
            animation: Listenable.merge([_grow, _wind]),
            builder: (_, _) => CustomPaint(
              size: size,
              painter: _GardenPainter(
                leaves: leaves,
                picked: pick,
                bloom: bloom,
                grow: Curves.easeOutCubic.transform(_grow.value),
                wind: _wind.value,
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _bilanCard(List<Bilan> bilans, int i) {
    final b = bilans[i];
    final evo = i == 0 ? null : EquilibreScreen.evo(FyrasModel.evolution(bilans[i - 1].score, b.score));
    String v(String f) => '${b.values[f]!.toStringAsFixed(f == 'Insulin' ? 1 : 0)} ${FyrasModel.units[f]}';
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: ClayCard(
        key: ValueKey(i),
        radius: 30,
        padding: const EdgeInsets.all(22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Orb(color: NsColors.ok, size: 30, child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900))),
            const SizedBox(width: 12),
            Expanded(
              child: Text('Bilan du ${_frDate(b.date)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: NsColors.ink)),
            ),
            if (bilans.length > 1) const Text('touche une feuille 🍃', style: TextStyle(fontSize: 12, color: NsColors.sub)),
          ]),
          const SizedBox(height: 12),
          Text('Glycémie : ${v('Glucose')}', style: const TextStyle(color: NsColors.ink, fontWeight: FontWeight.w700)),
          Text('Insuline : ${v('Insulin')}', style: const TextStyle(color: NsColors.ink, fontWeight: FontWeight.w700)),
          if (evo != null) ...[
            const SizedBox(height: 8),
            Text(evo, style: const TextStyle(color: _mint, fontWeight: FontWeight.w800)),
          ],
        ]),
      ),
    );
  }

  static String _frDate(String iso) {
    const mois = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
    final d = DateTime.parse(iso);
    return '${d.day} ${mois[d.month - 1]} ${d.year}';
  }

  /// Lecture à voix haute (pour les patientes qui lisent peu) : tout ce que l'écran dit, en phrases simples.
  void _listen(List<Bilan> bilans, Map<String, double> obj, int? days) {
    if (_speaking) {
      stopSpeaking();
      setState(() => _speaking = false);
      return;
    }
    final last = bilans.last;
    final parts = <String>[
      last.programme ? 'Tu fais partie du programme Fulla Équilibre.' : 'Ton bilan est dans l’habituel. Continue comme ça.',
      'Ton dernier bilan date du ${_frDate(last.date)}.',
      if (bilans.length > 1) EquilibreScreen.evo(FyrasModel.evolution(bilans[bilans.length - 2].score, last.score)),
      for (final MapEntry(key: f, value: t) in obj.entries)
        last.values[f]! <= t
            ? '${FyrasModel.labels[f]} : objectif atteint, bravo.'
            : '${FyrasModel.labels[f]} : tu es à ${last.values[f]!.toStringAsFixed(0)}, l’objectif est ${t.toStringAsFixed(0)}.',
      if (obj.isNotEmpty) 'Un seul objectif atteint suffit.',
      if (days != null) days > 0 ? 'Ton prochain bilan est dans $days jours.' : 'C’est le moment de ton bilan de contrôle.',
    ];
    setState(() => _speaking = true);
    speakNow(cleanForSpeech(parts.join(' ')), pitch: 1.0, onEnd: () {
      if (mounted) setState(() => _speaking = false);
    });
  }
}

/// Compte à rebours doux vers le contrôle.
class _NextChip extends StatelessWidget {
  const _NextChip(this.days);
  final int days;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFBFE8D5)),
        ),
        child: Text(
          days > 0 ? '🗓️ Prochain bilan dans $days jours' : '🗓️ C’est le moment de ton bilan de contrôle',
          style: const TextStyle(fontWeight: FontWeight.w800, color: _mint),
        ),
      );
}

/// Le chemin vers un objectif : départ → aujourd'hui (feuille) → objectif (fleur).
class _Path extends StatelessWidget {
  const _Path({required this.label, required this.unit, required this.start, required this.now, required this.target});
  final String label, unit;
  final double start, now, target;

  @override
  Widget build(BuildContext context) {
    final done = now <= target;
    final p = start == target ? 1.0 : ((start - now) / (start - target)).clamp(0.0, 1.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
        done ? '$label : ${now.toStringAsFixed(0)} $unit · objectif atteint ✓' : '$label : ${now.toStringAsFixed(0)} → viser ${target.toStringAsFixed(0)} $unit',
        style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink),
      ),
      const SizedBox(height: 8),
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: p),
        duration: const Duration(milliseconds: 1400),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => SizedBox(
          height: 34,
          child: LayoutBuilder(builder: (_, box) {
            final w = box.maxWidth - 34;
            return Stack(clipBehavior: Clip.none, children: [
              Positioned(left: 14, right: 14, top: 14, child: Container(height: 6, decoration: BoxDecoration(color: const Color(0xFFDDF1E7), borderRadius: BorderRadius.circular(3)))),
              Positioned(left: 14, top: 14, child: Container(width: w * v, height: 6, decoration: BoxDecoration(color: _mint, borderRadius: BorderRadius.circular(3)))),
              Positioned(right: 0, top: 2, child: Text(done ? '🌸' : '🌼', style: const TextStyle(fontSize: 24))),
              if (!done) Positioned(left: w * v, top: 0, child: const Text('🍃', style: TextStyle(fontSize: 24))),
            ]);
          }),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(children: [
          Text('départ ${start.toStringAsFixed(0)}', style: const TextStyle(fontSize: 11, color: NsColors.sub)),
          const Spacer(),
          Text('objectif ${target.toStringAsFixed(0)}', style: const TextStyle(fontSize: 11, color: NsColors.sub)),
        ]),
      ),
    ]);
  }
}

/// La menthe : une tige qui pousse avec le nombre de bilans, une paire de feuilles par bilan
/// (teinte selon l'évolution, jamais de rouge), un bouton ou une fleur au sommet, des lucioles.
class _GardenPainter extends CustomPainter {
  _GardenPainter({required this.leaves, required this.picked, required this.bloom, required this.grow, required this.wind});
  final List<Evolution> leaves;
  final int? picked;
  final bool bloom;
  final double grow, wind;

  static const _maxLeaves = 8;

  static Offset _base(Size s) => Offset(s.width / 2, s.height - 46);
  static double _height(Size s, int n) => math.min(s.height - 100, 100.0 + 30 * math.min(n, _maxLeaves));

  /// Point de la tige à t ∈ [0, 1] (0 = sol), avec le balancement du vent.
  static Offset _stem(Size s, int n, double t, double sway, double grow) {
    final b = _base(s);
    final h = _height(s, n) * grow;
    return Offset(b.dx + sway * t * t, b.dy - h * t);
  }

  /// Centre de la feuille i (côté alterné).
  static Offset _leaf(Size s, int n, int i, double sway, double grow) {
    final m = math.min(n, _maxLeaves);
    final t = (i + 1) / (m + 1);
    final p = _stem(s, n, t, sway, grow);
    return p + Offset((i.isEven ? -1 : 1) * 36, -8);
  }

  /// Feuille touchée (index du bilan) ou null.
  static int? leafAt(Size s, int n, Offset tap) {
    final m = math.min(n, _maxLeaves);
    for (var i = 0; i < m; i++) {
      if ((_leaf(s, n, i, 0, 1) - tap).distance < 40) return n - m + i; // les plus anciennes au-delà de 8 ne s'affichent plus
    }
    return null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final n = leaves.length;
    final m = math.min(n, _maxLeaves);
    final sway = 7 * math.sin(wind * 2 * math.pi);

    // sol : une petite colline
    final b = _base(size);
    canvas.drawOval(Rect.fromCenter(center: b + const Offset(0, 22), width: 300, height: 70),
        Paint()..shader = const RadialGradient(colors: [Color(0xFFB9E6CF), Color(0xFF8ED1B0)]).createShader(Rect.fromCenter(center: b + const Offset(0, 22), width: 300, height: 70)));

    // lucioles qui montent
    for (var k = 0; k < 9; k++) {
      final ph = (wind + k / 9) % 1;
      final x = size.width * (0.15 + 0.7 * ((k * 0.37) % 1)) + 10 * math.sin((ph + k) * 2 * math.pi);
      final y = size.height - 20 - ph * (size.height - 30);
      canvas.drawCircle(Offset(x, y), 2.2, Paint()..color = const Color(0xFFFFD86B).withValues(alpha: 0.7 * (1 - ph)));
    }

    // tige
    final path = Path()..moveTo(b.dx, b.dy);
    for (var t = 0.05; t <= 1.0001; t += 0.05) {
      final p = _stem(size, n, t, sway, grow);
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path, Paint()
      ..color = const Color(0xFF3E9C6F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round);

    // feuilles : une par bilan, elles sortent l'une après l'autre
    for (var i = 0; i < m; i++) {
      final appear = ((grow * (m + 1)) - i - 0.6).clamp(0.0, 1.0);
      if (appear <= 0) continue;
      final idx = n - m + i;
      final c = _leaf(size, n, i, sway, grow);
      final left = i.isEven;
      final color = switch (leaves[idx]) {
        Evolution.amelioration => const Color(0xFF2FBF85),
        Evolution.stable => const Color(0xFF5CC79A),
        Evolution.degradation => const Color(0xFFA9D9BC),
      };
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate((left ? -0.5 : 0.5) + 0.06 * math.sin(wind * 2 * math.pi + i));
      canvas.scale(appear);
      final leaf = Path()
        ..moveTo(left ? 34 : -34, 0)
        ..quadraticBezierTo(0, -27, left ? -36 : 36, 0)
        ..quadraticBezierTo(0, 27, left ? 34 : -34, 0);
      if (idx == picked) {
        canvas.drawPath(leaf, Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
      }
      canvas.drawPath(leaf, Paint()
        ..shader = LinearGradient(colors: [color, Color.lerp(color, const Color(0xFF1E6B4A), 0.35)!], begin: Alignment.topCenter, end: Alignment.bottomCenter)
            .createShader(const Rect.fromLTWH(-36, -27, 72, 54)));
      canvas.drawLine(Offset(left ? 31 : -31, 0), Offset(left ? -31 : 31, 0), Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..strokeWidth = 1.4);
      canvas.restore();
    }

    // sommet : fleur (objectif atteint ou bilan habituel) ou bouton (on y va)
    if (n > 0 && grow > 0.85) {
      final top = _stem(size, n, 1, sway, grow);
      final k = ((grow - 0.85) / 0.15).clamp(0.0, 1.0);
      if (bloom) {
        for (var j = 0; j < 5; j++) {
          final a = j * 2 * math.pi / 5 + wind * 0.6;
          canvas.drawCircle(top + Offset(math.cos(a), math.sin(a)) * 18 * k, 15 * k, Paint()..color = const Color(0xFFFF8FC0));
        }
        canvas.drawCircle(top, 11 * k, Paint()..color = const Color(0xFFFFD86B));
      } else {
        canvas.drawOval(Rect.fromCenter(center: top - const Offset(0, 6), width: 18 * k, height: 28 * k), Paint()..color = const Color(0xFFFFA9CF));
      }
    }

    // pas encore de bilan : une graine qui germe
    if (n == 0) {
      canvas.drawOval(Rect.fromCenter(center: b - const Offset(0, 4), width: 18, height: 12), Paint()..color = const Color(0xFF8B6B4A));
      final g = grow;
      canvas.drawLine(b - const Offset(0, 8), b - Offset(0, 8 + 22 * g), Paint()
        ..color = const Color(0xFF3E9C6F)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(_GardenPainter o) => true; // animée en continu (vent)
}
