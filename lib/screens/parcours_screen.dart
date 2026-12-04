import 'package:flutter/material.dart';

import 'package:neuroscan/store.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/fx3d.dart';

/// Planète Parcours (jardin) : les étapes de la patiente deviennent un jardin.
/// Chaque étape franchie fait pousser une fleur. Aucun résultat médical n'est montré.
class ParcoursScreen extends StatelessWidget {
  const ParcoursScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Aurora(
        base: const [Color(0xFFF6EEFF), Color(0xFFFFEAF3)],
        blobs: const [Color(0xFFD9C8FF), Color(0xFFFFC9DE), Color(0xFFCFF0DA), Color(0xFFFFE3EE)],
        child: SafeArea(
          child: ListenableBuilder(
            listenable: FullaStore.instance,
            builder: (context, _) {
              final p = FullaStore.instance.current;
              final steps = <(String, String, bool)>[
                ('Mon formulaire', 'Emna a reçu tes réponses', p?.answers != null),
                ('Mon examen', 'les résultats sont chez le médecin', p?.score != null),
                ('Mon rendez-vous', p?.appointment == null ? 'en attente de la date' : 'le ${p!.appointment!.date} à ${p.appointment!.hour}', p?.appointment != null),
                ('Mon plan de soin', 'préparé avec ton médecin', p?.carePlan != null),
              ];
              final done = steps.where((s) => s.$3).length;
              return Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
                  child: Row(children: [
                    IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded, color: NsColors.ink)),
                    Image.asset('assets/images/planet_jardin.png', width: 52),
                    const SizedBox(width: 10),
                    const Text('Planète Parcours', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: NsColors.ink)),
                  ]),
                ),
                Text('$done étape${done > 1 ? 's' : ''} sur ${steps.length} · ton jardin pousse 🌱', style: const TextStyle(fontSize: 16, color: NsColors.sub)),
                const SizedBox(height: 12),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 620),
                        child: Column(children: [
                          for (var i = 0; i < steps.length; i++) ...[
                            Reveal(delay: 120 * i, child: _step(i, steps[i])),
                            if (i < steps.length - 1)
                              Container(
                                width: 6,
                                height: 30,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(3),
                                  color: steps[i].$3 ? const Color(0xFF7CC98F) : const Color(0xFFE5D8EC),
                                ),
                              ),
                          ],
                        ]),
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

  Widget _step(int i, (String, String, bool) s) {
    const cols = [Color(0xFFEC508C), Color(0xFFA06EF0), Color(0xFFFF8F6B), Color(0xFF6E8FD8)];
    return ClayCard(
      radius: 28,
      padding: const EdgeInsets.all(16),
      child: Row(children: [
        // fleur épanouie si l'étape est faite, petite pousse sinon
        SizedBox(
          width: 70,
          height: 70,
          child: Center(
            child: AnimatedScale(
              duration: const Duration(milliseconds: 500),
              scale: s.$3 ? 1 : 0.55,
              child: s.$3 ? Flower3D(size: 62, color: cols[i]) : const Icon(Icons.spa_rounded, size: 54, color: Color(0xFF9FCFAE)),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.$1, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: NsColors.ink)),
            Text(s.$2, style: const TextStyle(color: NsColors.sub)),
          ]),
        ),
        Icon(s.$3 ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: s.$3 ? const Color(0xFF2F966E) : const Color(0xFFCDB9DA), size: 28),
      ]),
    );
  }
}
