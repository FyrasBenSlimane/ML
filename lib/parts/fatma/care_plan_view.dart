import 'package:flutter/material.dart';

import 'package:neuroscan/parts/fatma/soin_explorer.dart';
import 'package:neuroscan/store.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/fx3d.dart';

/// PARTIE FATMA — côté patiente : « Mon plan de soin » (dans la Planète Soin).
/// Message doux, frise des soins choisis par le médecin + explication poétique animée, bouton « J'ai une question ».
/// Jamais de score ni de mot « risque ».
class CarePlanView extends StatefulWidget {
  const CarePlanView({super.key, required this.patient, this.onAskFatma});
  final PatientRecord patient;
  final VoidCallback? onAskFatma;

  @override
  State<CarePlanView> createState() => _CarePlanViewState();
}

class _CarePlanViewState extends State<CarePlanView> {
  final _store = FullaStore.instance;
  final _q = TextEditingController();
  bool _asking = false;
  int _selected = 0;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _sendQuestion() {
    final uid = _store.currentUid;
    if (uid == null || _q.text.trim().isEmpty) return;
    _store.askQuestion(uid, _q.text);
    _q.clear();
    setState(() => _asking = false);
    celebrate(context);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      backgroundColor: NsColors.ok,
      content: Text('Envoyée à ton médecin, il te répondra 🌸'),
    ));
  }

  @override
  Widget build(BuildContext context) => _planTab(widget.patient);

  Widget _planTab(PatientRecord p) {
    final plan = p.carePlan;
    if (plan == null) {
      return const ClayCard(
        padding: EdgeInsets.all(28),
        child: Column(children: [
          Flower3D(size: 80),
          SizedBox(height: 12),
          Text('Ton plan de soin arrivera ici', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: NsColors.ink)),
          SizedBox(height: 6),
          Text('Quand ton médecin l’aura préparé, une petite fleur apparaîtra sur ta planète.',
              textAlign: TextAlign.center, style: TextStyle(color: NsColors.sub)),
        ]),
      );
    }
    final rdv = p.appointment;
    final chosen = plan.steps;
    final safeIdx = chosen.isEmpty ? 0 : _selected.clamp(0, chosen.length - 1);
    final activeStep = chosen.isEmpty ? 'Ton parcours' : chosen[safeIdx];

    return Column(children: [
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutBack,
        builder: (_, v, child) => Transform.translate(offset: Offset(0, 40 * (1 - v)), child: Opacity(opacity: v.clamp(0.0, 1.0), child: child)),
        child: ClayCard(
          radius: 34,
          shadow: NsColors.pink,
          bottom: const Color(0xFFFFEEF6),
          padding: const EdgeInsets.all(24),
          child: Row(children: [
            const Flower3D(size: 80),
            const SizedBox(width: 20),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Ton médecin a préparé ton plan de soin', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: NsColors.ink)),
                const SizedBox(height: 6),
                Text(
                  rdv == null
                      ? 'Il t’attend pour en parler ensemble, avec douceur.'
                      : 'Rendez-vous : ${rdv.date} · ${rdv.hour} · ${rdv.transport}',
                  style: const TextStyle(fontSize: 16, color: NsColors.sub),
                ),
              ]),
            ),
          ]),
        ),
      ),
      if (chosen.isNotEmpty) ...[
        const SizedBox(height: 26),
        if (chosen.length > 1)
          const Padding(
            padding: EdgeInsets.only(bottom: 14),
            child: Text('Touche une étape de ton parcours pour voir son explication en douceur :',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: NsColors.sub)),
          ),
        LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth > 700;
          final items = [
            for (var i = 0; i < chosen.length; i++)
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: 650 + 180 * i),
                curve: Curves.elasticOut,
                builder: (_, v, child) => Transform.scale(scale: 0.4 + 0.6 * v, child: child),
                child: GestureDetector(
                  onTap: () => setState(() => _selected = i),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: AnimatedScale(
                      duration: const Duration(milliseconds: 220),
                      scale: i == safeIdx ? 1.07 : 0.96,
                      child: SizedBox(
                        width: 190,
                        child: Column(children: [
                          Heart3D(
                            size: 102,
                            color: i == safeIdx ? careInfoForStep(chosen[i]).color : const Color(0xFFE9B9D4),
                            child: Text('${i + 1}',
                                style: TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  shadows: [Shadow(color: darken(i == safeIdx ? careInfoForStep(chosen[i]).color : NsColors.pink, 0.4), offset: const Offset(0, 2))],
                                )),
                          ),
                          const SizedBox(height: 8),
                          Text(chosen[i],
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: i == safeIdx ? NsColors.ink : NsColors.sub)),
                          const SizedBox(height: 3),
                          Text(careInfoForStep(chosen[i]).subtitle,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: i == safeIdx ? careInfoForStep(chosen[i]).color : NsColors.sub)),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
          ];
          if (!wide) {
            return Wrap(spacing: 12, runSpacing: 16, alignment: WrapAlignment.center, children: items);
          }
          return Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 46),
                  child: SizedBox(width: chosen.length > 3 ? 34 : 52, child: GlossBar(value: i <= safeIdx ? 1 : 0, height: 11)),
                ),
              Flexible(child: items[i]),
            ],
          ]);
        }),
      ],
      const SizedBox(height: 22),
      SoinExplorer(
        selectedStep: activeStep,
        stepIndex: chosen.isEmpty ? null : safeIdx,
        onAskFatma: widget.onAskFatma,
      ),
      const SizedBox(height: 16),
      const Text('Aucun score, aucun résultat chiffré ici : tout est expliqué de vive voix', style: TextStyle(color: NsColors.sub)),
      const SizedBox(height: 20),
      if (!_asking)
        Pill3D(
          width: 360,
          color: const Color(0xFFF59AC4),
          onTap: () => setState(() => _asking = true),
          child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Orb(color: NsColors.pink, size: 26, child: Icon(Icons.chat_bubble_rounded)),
            SizedBox(width: 10),
            Text('J’ai une question', style: TextStyle(fontSize: 18)),
          ]),
        )
      else
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 6, 8, 6),
            decoration: insetDecoration(color: const Color(0xFFFBEAF4), radius: 40),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _q,
                  autofocus: true,
                  onSubmitted: (_) => _sendQuestion(),
                  decoration: const InputDecoration(border: InputBorder.none, hintText: 'Écris ta question (ex. : puis-je venir avec ma sœur ?)'),
                ),
              ),
              GestureDetector(onTap: _sendQuestion, child: const Orb(color: NsColors.pink, size: 52, child: Icon(Icons.send_rounded))),
            ]),
          ),
        ),
      if (p.questions.isNotEmpty) ...[
        const SizedBox(height: 18),
        for (final qq in p.questions)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Orb(color: NsColors.ok, size: 22, child: Icon(Icons.check_rounded)),
              const SizedBox(width: 8),
              Flexible(child: Text('« $qq » · envoyée', style: const TextStyle(color: NsColors.ink, fontStyle: FontStyle.italic))),
            ]),
          ),
      ],
    ]);
  }
}
