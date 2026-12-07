import 'package:flutter/material.dart';

import 'package:neuroscan/parts/fyras/fyras_model.dart';
import 'package:neuroscan/store.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/fx3d.dart';

/// PARTIE FYRAS — Planète Menthe « Mon équilibre » (côté patiente, 3D).
/// La patiente voit ses bilans sanguins, ses objectifs et ses progrès, en mots doux.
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

class _EquilibreScreenState extends State<EquilibreScreen> {
  bool _celebrated = false;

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
                  final bilans = Bilan.listFrom(FullaStore.instance.current?.answers);
                  _maybeCelebrate(bilans);
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: bilans.isEmpty ? _empty() : _content(bilans),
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

  Widget _empty() => const ClayCard(
        radius: 30,
        padding: EdgeInsets.all(28),
        child: Column(children: [
          Flower3D(size: 80, color: NsColors.ok),
          SizedBox(height: 12),
          Text('Ton bilan arrivera ici', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: NsColors.ink)),
          SizedBox(height: 6),
          Text('Lors du prochain passage, la caravane peut faire une petite prise de sang : '
              'elle aide à prendre soin de ton équilibre (sucre, insuline).',
              textAlign: TextAlign.center, style: TextStyle(color: NsColors.sub, height: 1.4)),
        ]),
      );

  Widget _content(List<Bilan> bilans) {
    final last = bilans.last;
    // base du programme = premier bilan où elle a été inscrite ; ses objectifs restent fixes ensuite
    final base = bilans.where((b) => b.programme).firstOrNull;
    final obj = base == null || !last.programme ? const <String, double>{} : FyrasModel.objectifs(base.values);
    return Column(children: [
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutBack,
        builder: (_, v, child) => Transform.translate(offset: Offset(0, 40 * (1 - v)), child: Opacity(opacity: v.clamp(0.0, 1.0), child: child)),
        child: ClayCard(
          radius: 34,
          shadow: NsColors.ok,
          bottom: const Color(0xFFE6F7EF),
          padding: const EdgeInsets.all(24),
          child: Row(children: [
            const Flower3D(size: 70, color: NsColors.ok),
            const SizedBox(width: 18),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Mon équilibre', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: NsColors.ink)),
                const SizedBox(height: 6),
                Text(EquilibreScreen.message(last.programme), style: const TextStyle(color: NsColors.sub, height: 1.4)),
              ]),
            ),
          ]),
        ),
      ),
      if (obj.isNotEmpty) ...[
        const SizedBox(height: 18),
        ClayCard(
          radius: 30,
          padding: const EdgeInsets.all(22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Mes objectifs', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: NsColors.ink)),
            const Text('Un seul objectif atteint suffit 🌿', style: TextStyle(color: NsColors.sub)),
            for (final MapEntry(key: f, value: target) in obj.entries) ...[
              const SizedBox(height: 14),
              Text(
                  last.values[f]! <= target
                      ? '${FyrasModel.labels[f]} : ${last.values[f]!.toStringAsFixed(0)} ${FyrasModel.units[f]} · objectif atteint ✓'
                      : '${FyrasModel.labels[f]} : ${last.values[f]!.toStringAsFixed(0)} → viser ${target.toStringAsFixed(0)} ${FyrasModel.units[f]}',
                  style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
              const SizedBox(height: 6),
              GlossBar(value: _progress(base!.values[f]!, last.values[f]!, target), color: NsColors.ok),
            ],
          ]),
        ),
      ],
      const SizedBox(height: 18),
      ClayCard(
        radius: 30,
        padding: const EdgeInsets.all(22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Mes bilans', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: NsColors.ink)),
          const SizedBox(height: 8),
          for (var i = 0; i < bilans.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Orb(color: NsColors.ok, size: 26, child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900))),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${bilans[i].date} · glycémie ${bilans[i].values['Glucose']!.toStringAsFixed(0)} · insuline ${bilans[i].values['Insulin']!.toStringAsFixed(1)}'
                    '${i == 0 ? '' : '\n${EquilibreScreen.evo(FyrasModel.evolution(bilans[i - 1].score, bilans[i].score))}'}',
                    style: const TextStyle(color: NsColors.ink, height: 1.35),
                  ),
                ),
              ]),
            ),
        ]),
      ),
      const SizedBox(height: 12),
      const Text('Ce bilan n’est pas un examen du cancer et ne remplace pas la mammographie.',
          textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: NsColors.sub)),
    ]);
  }

  /// Chemin parcouru depuis le début du programme vers l'objectif (0 = départ, 1 = atteint).
  static double _progress(double start, double now, double target) =>
      start == target ? 1 : ((start - now) / (start - target)).clamp(0.0, 1.0);
}
