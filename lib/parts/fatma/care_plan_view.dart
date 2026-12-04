import 'package:flutter/material.dart';

import 'package:neuroscan/store.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/fx3d.dart';

/// PARTIE FATMA — côté patiente : « Mon plan de soin » (dans la Planète Soin).
/// Message doux, frise en cœurs, bouton « J'ai une question ». Jamais de score ni de mot « risque ».
class CarePlanView extends StatefulWidget {
  const CarePlanView({super.key, required this.patient});
  final PatientRecord patient;

  @override
  State<CarePlanView> createState() => _CarePlanViewState();
}

class _CarePlanViewState extends State<CarePlanView> {
  final _store = FullaStore.instance;
  final _q = TextEditingController();
  bool _asking = false;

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
      backgroundColor: Color(0xFF2F966E),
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
    final steps = [
      ('Rendez-vous avec ton médecin', rdv == null ? 'la date arrive bientôt' : '${rdv.date} · ${rdv.hour} · ${rdv.transport}', true),
      ('Ton parcours expliqué ensemble', 'le médecin répond à toutes tes questions', true),
      ('Les étapes suivantes', 's’afficheront ici, une à une', false),
    ];
    return Column(children: [
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutBack,
        builder: (_, v, child) => Transform.translate(offset: Offset(0, 40 * (1 - v)), child: Opacity(opacity: v.clamp(0.0, 1.0), child: child)),
        child: const ClayCard(
          radius: 34,
          shadow: NsColors.pink,
          bottom: Color(0xFFFFEEF6),
          padding: EdgeInsets.all(24),
          child: Row(children: [
            Flower3D(size: 80),
            SizedBox(width: 20),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Ton médecin a préparé ton plan de soin', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: NsColors.ink)),
                SizedBox(height: 6),
                Text('Il t’attend pour en parler ensemble, avec douceur.', style: TextStyle(fontSize: 16, color: NsColors.sub)),
              ]),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 30),
      LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth > 700;
        final items = [
          for (var i = 0; i < steps.length; i++)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: Duration(milliseconds: 700 + 250 * i),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: 0.4 + 0.6 * v, child: child),
              child: SizedBox(
                width: 260,
                child: Column(children: [
                  Heart3D(
                    size: 110,
                    color: steps[i].$3 ? NsColors.pink : const Color(0xFFECC4DC),
                    child: Text('${i + 1}', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: Colors.white,
                        shadows: [Shadow(color: steps[i].$3 ? const Color(0xFF8A1E4E) : const Color(0xFFB98AA6), offset: const Offset(0, 2))])),
                  ),
                  const SizedBox(height: 8),
                  Text(steps[i].$1, textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: steps[i].$3 ? NsColors.ink : NsColors.sub)),
                  const SizedBox(height: 4),
                  Text(steps[i].$2, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: NsColors.sub)),
                ]),
              ),
            ),
        ];
        if (!wide || items.length < 3) return Column(children: [for (final w in items) Padding(padding: const EdgeInsets.only(bottom: 18), child: w)]);
        return Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          items[0],
          Padding(padding: const EdgeInsets.only(top: 48), child: SizedBox(width: 60, child: GlossBar(value: 1, height: 12))),
          items[1],
          Padding(padding: const EdgeInsets.only(top: 48), child: SizedBox(width: 60, child: GlossBar(value: 0, height: 12, color: const Color(0xFFECC4DC)))),
          items[2],
        ]);
      }),
      const SizedBox(height: 10),
      const Text('Aucun score, aucun résultat ici : tout est expliqué de vive voix', style: TextStyle(color: NsColors.sub)),
      const SizedBox(height: 22),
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
              const Orb(color: Color(0xFF2F966E), size: 22, child: Icon(Icons.check_rounded)),
              const SizedBox(width: 8),
              Flexible(child: Text('« $qq » · envoyée', style: const TextStyle(color: NsColors.ink, fontStyle: FontStyle.italic))),
            ]),
          ),
      ],
    ]);
  }
}
