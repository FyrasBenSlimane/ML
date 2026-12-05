import 'package:flutter/material.dart';

import '../store.dart';
import '../theme.dart';
import '../widgets/fx3d.dart';
import 'package:neuroscan/parts/emna/questionnaire_screen.dart';
import 'package:neuroscan/parts/fatma/care_plan_view.dart';
import 'package:neuroscan/parts/fatma/fatma_chat.dart';
import 'package:neuroscan/widgets/day_header.dart';

/// Planète Soin (violette) — session patiente.
/// Onglet 1 « Mes questions » : discussion avec l'avatar Fatma (partie de Fatma)
/// Onglet 2 « Mon plan de soin » (partie de Fatma) : message doux, jamais de score.
class SoinScreen extends StatefulWidget {
  const SoinScreen({super.key});

  @override
  State<SoinScreen> createState() => _SoinScreenState();
}

class _SoinScreenState extends State<SoinScreen> {
  final _store = FullaStore.instance;
  late int _tab;

  @override
  void initState() {
    super.initState();
    final plan = _store.current?.carePlan;
    _tab = plan != null && !plan.seenByPatient ? 1 : 0;
    if (_tab == 1) {
      _markSeen();
      WidgetsBinding.instance.addPostFrameCallback((_) => Future.delayed(const Duration(milliseconds: 500), () {
            if (mounted) celebrate(context);
          }));
    }
  }

  void _markSeen() {
    final uid = _store.currentUid;
    if (uid != null) WidgetsBinding.instance.addPostFrameCallback((_) => _store.markCarePlanSeen(uid));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Aurora(
        base: const [Color(0xFFFDEEFA), Color(0xFFE8DCFF)],
        blobs: const [Color(0xFFD9C4FF), Color(0xFFFFC2DC), Color(0xFFC9B6FF), Color(0xFFFFE0EE)],
        child: SafeArea(
          child: ListenableBuilder(
            listenable: _store,
            builder: (context, _) {
              final p = _store.current;
              return Column(children: [
                // en-tête jour / nuit (même que l'espace médecin)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: DayHeader(who: p?.firstName ?? '', height: 130, radius: 24, scene: DayScene.soin),
                ),
                Align(alignment: Alignment.centerLeft, child: _header(p)),
                Expanded(
                  child: p == null
                      ? const SizedBox()
                      : AnimatedSwitcher(
                          duration: const Duration(milliseconds: 380),
                          child: _tab == 0
                              // « Mes questions » : discussion avec Fatma (hauteur pleine)
                              ? Center(
                                  key: const ValueKey(0),
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 1100),
                                    child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: FatmaChat(
                                        patient: p,
                                        onOpenPlan: () {
                                          setState(() => _tab = 1);
                                          _markSeen();
                                        },
                                        onOpenForm: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuestionnaireScreen())),
                                      ),
                                    ),
                                  ),
                                )
                              : SingleChildScrollView(
                                  key: const ValueKey(1),
                                  padding: const EdgeInsets.all(20),
                                  child: Center(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(maxWidth: 1060),
                                      child: CarePlanView(patient: p, onAskFatma: () => setState(() => _tab = 0)),
                                    ),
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

  Widget _header(PatientRecord? p) {
    final unseen = p?.carePlan != null && !p!.carePlan!.seenByPatient;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 10, 16, 0),
      child: Wrap(alignment: WrapAlignment.start, crossAxisAlignment: WrapCrossAlignment.center, spacing: 18, runSpacing: 10, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded, color: NsColors.ink)),
          Image.asset('assets/images/planet_lilas.png', width: 64),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Planète Soin', style: brandTitle(size: 28, shadows: const [Shadow(color: Colors.white, offset: Offset(0, 2))])),
            Row(children: [
              const Orb(color: Color(0xFFA06EF0), size: 14),
              const SizedBox(width: 6),
              Text('Mon code : ${p?.uid ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFFA06EF0))),
            ]),
          ]),
        ]),
        // onglets : rainure + pastille en relief
        Container(
          padding: const EdgeInsets.all(5),
          decoration: insetDecoration(color: const Color(0xFFEEE0FA)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _tabBtn('Mes questions', 0, false),
            _tabBtn('Mon plan de soin', 1, unseen),
          ]),
        ),
      ]),
    );
  }

  Widget _tabBtn(String label, int i, bool badge) {
    final on = _tab == i;
    return GestureDetector(
      onTap: () {
        setState(() => _tab = i);
        if (i == 1) _markSeen();
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
          decoration: on
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color(0xFFFFEEF6)]),
                  boxShadow: const [BoxShadow(color: Color(0x40E2457F), blurRadius: 12, offset: Offset(0, 5))],
                )
              : null,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: TextStyle(fontWeight: FontWeight.w800, color: on ? NsColors.pink : NsColors.sub)),
            if (badge) ...[const SizedBox(width: 8), const Orb(color: NsColors.pink, size: 20, child: Text('1'))],
          ]),
        ),
      ),
    );
  }

}
