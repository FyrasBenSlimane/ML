import 'package:flutter/material.dart';

import 'package:neuroscan/store.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/space.dart';
import 'package:neuroscan/widgets/fx3d.dart';

/// Planète Rendez-vous : la patiente suit son parcours et reçoit son rendez-vous.
/// Jamais de score ni de résultat médical ici.
class AppointmentScreen extends StatelessWidget {
  const AppointmentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = FullaStore.instance;
    return Scaffold(
      body: SpaceBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) {
              final p = store.current;
              return Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
                  child: Row(children: [
                    IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
                    const Text('Planète Rendez-vous', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFFFFB3D4))),
                  ]),
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: p == null ? const SizedBox() : _content(p),
                      ),
                    ),
                  ),
                ),
              ]);
            },
          ),
        ),
      ),
    );
  }

  Widget _content(PatientRecord p) {
    final answered = p.answers != null;
    final seenByAgent = p.sentToDoctor;
    final rdv = p.appointment;
    return Column(children: [
      // carte du code
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFA0CC), Color(0xFFE2457F), Color(0xFF9C5BE0)]),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withOpacity(0.6), width: 2),
          boxShadow: const [BoxShadow(color: Color(0x88FF5FA2), blurRadius: 34, offset: Offset(0, 16)), BoxShadow(color: Color(0xFF8A2F6A), offset: Offset(0, 6))],
        ),
        child: Column(children: [
          Text(p.firstName.isEmpty ? 'Ton code Fulla' : 'Ton code Fulla, ${p.firstName}',
              style: const TextStyle(color: Colors.white, fontSize: 15)),
          const SizedBox(height: 6),
          Text(p.uid, style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w900, letterSpacing: 4)),
          const SizedBox(height: 6),
          const Text('Montre-le à l’agente de santé : il relie tes réponses au médecin.',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 13)),
        ]),
      ),
      const SizedBox(height: 18),
      ClayCard(
        padding: const EdgeInsets.all(20),
        radius: 30,
        shadow: Colors.black,
        child: Column(children: [
          _step('Mes réponses envoyées', answered, answered ? 'reçues par le médecin' : 'va dans la Planète Soin'),
          _step('Rencontre avec l’agente', seenByAgent, seenByAgent ? 'c’est fait' : 'à la caravane rose'),
          _step('Mon rendez-vous', rdv != null, rdv == null ? 'le médecin va t’envoyer une date' : 'voir ci-dessous', last: true),
        ]),
      ),
      if (rdv != null) ...[
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color(0xFFFFE6F1)]),
            border: Border.all(color: NsColors.pink, width: 3),
            boxShadow: const [BoxShadow(color: Color(0x66E2457F), blurRadius: 30, offset: Offset(0, 14))],
          ),
          child: Column(children: [
            const Text('📅', style: TextStyle(fontSize: 44)),
            const Text('Ton rendez-vous', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: NsColors.ink)),
            const SizedBox(height: 8),
            Text('${rdv.date} à ${rdv.hour}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: NsColors.pink)),
            const Text('Hôpital régional', style: TextStyle(color: NsColors.sub)),
            const SizedBox(height: 6),
            Text('Transport : ${rdv.transport}', style: const TextStyle(color: NsColors.ink)),
            const SizedBox(height: 10),
            const Text('Le médecin t’expliquera tout de vive voix. 🌸', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: NsColors.sub)),
          ]),
        ),
      ],
    ]);
  }

  Widget _step(String title, bool done, String sub, {bool last = false}) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Column(children: [
        Heart3D(size: 32, color: done ? NsColors.pink : const Color(0xFFF2CADD), fill: 1),
        if (!last)
          Container(
            width: 5,
            height: 26,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              gradient: LinearGradient(colors: done ? [lighten(NsColors.pink, 0.3), NsColors.pink] : const [Color(0xFFF8DCE9), Color(0xFFF2CADD)]),
            ),
          ),
      ]),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: done ? NsColors.ink : NsColors.sub)),
          Text(sub, style: const TextStyle(fontSize: 13, color: NsColors.sub)),
        ]),
      ),
    ]);
  }
}
