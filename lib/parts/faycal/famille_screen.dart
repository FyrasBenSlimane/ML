import 'package:flutter/material.dart';

import 'package:neuroscan/store.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/fx3d.dart';

/// PARTIE FAYÇAL — Planète Racines (côté patiente, 3D).
/// La patiente touche les parentes au 1er degré (mère, sœurs, filles) qui ont eu un cancer du sein.
/// La réponse est enregistrée dans sa fiche → le modèle « double lecture » de Fayçal la reprend (nrelbc : 0, 1, 2 ou plus).
const kParentesKey = 'Parentes au 1er degré atteintes';

class FamilleScreen extends StatefulWidget {
  const FamilleScreen({super.key});

  @override
  State<FamilleScreen> createState() => _FamilleScreenState();
}

class _FamilleScreenState extends State<FamilleScreen> {
  static const _rel = [('mere', 'Ma mère'), ('soeur1', 'Une sœur'), ('soeur2', 'Une autre sœur'), ('fille', 'Ma fille')];
  final Set<String> _sick = {};
  bool _saved = false;

  String get _label => switch (_sick.length) { 0 => 'aucune', 1 => 'une', _ => 'deux ou plus' };

  void _save() {
    final st = FullaStore.instance;
    final uid = st.currentUid;
    if (uid == null) return;
    final old = st.current?.answers ?? const <(String, String)>[];
    st.saveAnswers(uid, [...old.where((a) => a.$1 != kParentesKey), (kParentesKey, _label)]);
    celebrate(context);
    setState(() => _saved = true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Aurora(
        base: const [Color(0xFFF4ECFF), Color(0xFFFFEEF5)],
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
              child: Row(children: [
                IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded, color: NsColors.ink)),
                Image.asset('assets/images/planet_jardin.png', width: 52),
                const SizedBox(width: 10),
                const Text('Planète Racines', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: NsColors.ink)),
              ]),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: ClayCard(
                      radius: 30,
                      padding: const EdgeInsets.all(22),
                      child: Column(children: [
                        const Text('Ma famille', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: NsColors.ink)),
                        const SizedBox(height: 6),
                        const Text('Touche les femmes de ta famille proche qui ont eu un cancer du sein.\nSi tu ne sais pas, laisse vide : ce n’est pas grave.',
                            textAlign: TextAlign.center, style: TextStyle(color: NsColors.sub, height: 1.4)),
                        const SizedBox(height: 18),
                        Wrap(spacing: 14, runSpacing: 14, alignment: WrapAlignment.center, children: [
                          for (final (id, name) in _rel)
                            GestureDetector(
                              onTap: () => setState(() {
                                _sick.contains(id) ? _sick.remove(id) : _sick.add(id);
                                _saved = false;
                              }),
                              child: MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 250),
                                  width: 112,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(24),
                                    color: _sick.contains(id) ? const Color(0xFFFFE0EC) : Colors.white,
                                    border: Border.all(color: _sick.contains(id) ? NsColors.pink : const Color(0xFFEADCEF), width: 2),
                                    boxShadow: [BoxShadow(color: NsColors.pink.withOpacity(_sick.contains(id) ? 0.3 : 0.08), blurRadius: 14, offset: const Offset(0, 6))],
                                  ),
                                  child: Column(children: [
                                    Icon(Icons.face_3_rounded, size: 44, color: _sick.contains(id) ? NsColors.pink : const Color(0xFFC9B6D6)),
                                    const SizedBox(height: 6),
                                    Text(name, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
                                  ]),
                                ),
                              ),
                            ),
                        ]),
                        const SizedBox(height: 18),
                        Text('Parentes touchées : $_label', style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
                        const SizedBox(height: 14),
                        Pill3D(
                          height: 52,
                          color: const Color(0xFFA06EF0),
                          onTap: _save,
                          child: Text(_saved ? 'Envoyé au médecin ✓' : 'Envoyer au médecin'),
                        ),
                        const SizedBox(height: 10),
                        const Text('Seul ton médecin voit cette réponse.', style: TextStyle(fontSize: 12, color: NsColors.sub)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
