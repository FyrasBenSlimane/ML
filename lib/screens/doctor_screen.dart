import 'package:flutter/material.dart';

import '../session.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/cell.dart';
import '../widgets/flat.dart';
import '../widgets/fx3d.dart' show Reveal, darken;
import 'package:neuroscan/parts/fatma/care_plan_panel.dart';
import 'package:neuroscan/parts/faycal/double_lecture_panel.dart';
import 'package:neuroscan/parts/emna/doctor_caravane.dart';
import 'package:neuroscan/widgets/day_header.dart';
import 'package:neuroscan/parts/emna/risk_model.dart';
import 'package:neuroscan/parts/emna/xai.dart';
import 'package:neuroscan/parts/emna/fulla_model.dart';
import 'package:neuroscan/parts/ryma/doctor_panel.dart';
import 'package:neuroscan/parts/fyras/equilibre_panel.dart';
import 'package:neuroscan/parts/najd/tri_panel.dart';

/// Un cas envoyé par la caravane (données de démonstration).
class _Case {
  const _Case(this.id, this.age, this.village, this.symptom, this.level, this.score, this.features, this.note, this.answers, this.cell, {this.real = false, this.measures});
  /// les 5 mesures WDBC de la ponction, saisies par le médecin (pour l'IA et l'XAI)
  final List<double>? measures;
  final bool real; // true : vraie patiente reliée par son code (UID)
  final String id, village, symptom, features, note;
  final int age, level; // level : 2 haute, 1 à revoir, 0 suivi normal
  final double score;
  final List<(String, String)> answers;
  final (double, double, double) cell;
}


/// Convertit une patiente du store (reliée par UID) en cas pour le médecin.
_Case _fromRecord(PatientRecord p) {
  final sc = p.score;
  final level = sc == null ? 1 : (sc >= 0.8 ? 2 : (sc >= 0.5 ? 1 : 0));
  final boule = p.answers?.firstWhere((a) => a.$1 == 'Boule ressentie', orElse: () => ('', '')).$2 ?? '';
  return _Case(
    p.uid, 0, p.village.isEmpty ? 'village non précisé' : p.village,
    boule == 'Oui' ? 'boule ressentie' : 'questionnaire reçu',
    level, sc ?? 0,
    sc == null ? 'En attente des résultats de la ponction (5 mesures à saisir)' : 'Analyse calculée par l’IA sur l’appareil',
    p.firstName.isEmpty ? 'patiente reliée par son code Fulla.' : '${p.firstName} · patiente reliée par son code Fulla.',
    p.answers ?? const [],
    sc == null ? (0.3, 0.3, 0.2) : (0.15 + 0.75 * sc, 0.1 + 0.7 * sc, 0.75 * sc),
    real: true,
    measures: (p.measures != null && p.measures!.length == 5 && p.measures!.any((v) => v != 0)) ? p.measures : null,
  );
}

const _levels = [
  ('Suivi normal', NsColors.ok, Color(0xFFE2F4EC)),
  ('À revoir', Color(0xFFB8620E), Color(0xFFFDEFD9)),
  ('Priorité haute', NsColors.alert, Color(0xFFFFE4EF)),
];


/// Espace médecin : sa propre charte (prune + rose), pas de planètes.
class DoctorScreen extends StatefulWidget {
  const DoctorScreen({super.key});

  @override
  State<DoctorScreen> createState() => _DoctorScreenState();
}

class _DoctorScreenState extends State<DoctorScreen> {
  int _picked = 0;
  final _store = FullaStore.instance;

  /// Uniquement les vraies patientes (reliées par leur code) qui ont envoyé leurs réponses.
  List<_Case> get _cases => [
        for (final p in _store.patients.reversed)
          if (p.answers != null) _fromRecord(p),
      ];

  bool _isDone(_Case c) => c.real ? _store.byUid(c.id)?.appointment != null : _done.contains(c.id);
  int _menu = 6; // on ouvre sur la Caravane (cas reçus)
  final Set<String> _done = {};
  /// Les 3 prochains jours ouvrés (à partir de demain) : jamais une date passée.
  static final List<String> _dates = () {
    const j = ['Lun.', 'Mar.', 'Mer.', 'Jeu.', 'Ven.', 'Sam.', 'Dim.'];
    const m = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
    final out = <String>[];
    for (var d = DateTime.now().add(const Duration(days: 1)); out.length < 3; d = d.add(const Duration(days: 1))) {
      if (d.weekday <= 5) out.add('${j[d.weekday - 1]} ${d.day} ${m[d.month - 1]}');
    }
    return out;
  }();
  String _date = _dates.first;
  String _hour = '09:00';
  String _transport = 'Caravane rose';
  bool _banner = false;

  void _confirm() {
    if (_cases.isEmpty) return;
    final c = _cases[_picked.clamp(0, _cases.length - 1)];
    setState(() {
      if (c.real) {
        _store.setAppointment(c.id, Appointment(_date, _hour, _transport));
      } else {
        _done.add(c.id);
      }
      _banner = true;
    });
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _banner = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kPage,
      body: ListenableBuilder(listenable: _store, builder: (context, _) => LayoutBuilder(builder: (context, box) {
        if (_picked >= _cases.length) _picked = 0;
        final wide = box.maxWidth > 1000;
        if (wide) {
          return Row(children: [
            _sidebar(),
            Expanded(
              child: Container(
                color: kPage,
                child: Column(children: [
                  const DayHeader(who: 'Docteur', height: 150, scene: DayScene.hopital), // en-tête jour / nuit, sur toutes les pages
                  Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 250), child: _page(true))),
                ]),
              ),
            ),
          ]);
        }
        return Column(children: [
          _topBar(),
          const DayHeader(who: 'Docteur', height: 120, scene: DayScene.hopital),
          Expanded(child: Container(color: kPage, child: _page(false))),
        ]);
      })),
    );
  }

  // ------------------------------------------------------------ navigation
  static const _menuItems = [
    (Icons.dashboard_rounded, 'Tableau de bord'),
    (Icons.inbox_rounded, 'Cas reçus'),
    (Icons.event_rounded, 'Rendez-vous'),
    (Icons.spa_rounded, 'Plan de soin'),
    (Icons.compare_rounded, 'Double lecture'),
    (Icons.light_mode_rounded, 'Table lumineuse'),
    (Icons.local_shipping_rounded, 'Caravane'),
    (Icons.favorite_rounded, 'Pinky Promise'),
    (Icons.bloodtype_rounded, 'Fulla Équilibre'),
    (Icons.science_rounded, 'Tri cytologie'),
  ];
  static const _menuColors = [Color(0xFF9678DC), Color(0xFFF096BE), Color(0xFF6EC8AA), NsColors.pink, Color(0xFF3C82D2), Color(0xFFFFC94D), Color(0xFFFFB46E), Color(0xFFEC5F9F), NsColors.ok, Color(0xFF4C7BD8)];

  /// Contenu selon l'onglet : chaque partie a son propre module.
  Widget _page(bool wide) => switch (_menu) {
        3 => CarePlanPanel(key: const ValueKey('fatma'), wide: wide),   // partie de Fatma
        4 => DoubleLecturePanel(key: const ValueKey('faycal'), wide: wide), // partie de Fayçal (double lecture ciblée + hérédité)
        5 || 6 => DoctorCaravane(key: const ValueKey('caravane'), wide: wide), // partie d'Emna (lames lumineuses + labo)
        7 => PinkyDoctorSpace(key: const ValueKey('ryma'), wide: wide), // partie de Ryma (Pinky Promise + salle de lecture de Richa)
        8 => EquilibrePanel(key: const ValueKey('fyras'), wide: wide), // partie de Fyras (bilan sanguin + prévention)
        9 => TriPanel(key: const ValueKey('najd'), wide: wide), // partie de Najd (tri cytologie)
        _ => KeyedSubtree(key: const ValueKey('emna'), child: _content(wide: wide)), // partie d'Emna (cas reçus, rendez-vous)
      };

  Widget _sidebar() {
    return Container(
      width: 260,
      decoration: const BoxDecoration(
        color: kPrune,
      ),
      padding: const EdgeInsets.fromLTRB(18, 28, 18, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Image.asset('assets/images/logo.png', width: 44),
          const SizedBox(width: 10),
          const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Fulla', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Color(0xFFFFB3D4))),
            Text('espace médecin', style: TextStyle(fontSize: 12, color: Color(0xFFD9C4E4))),
          ]),
        ]),
        const SizedBox(height: 34),
        for (var i = 0; i < _menuItems.length; i++)
          if (i != 0 && i != 1 && i != 5) // tableau de bord retiré · cas reçus et table lumineuse rangés dans « Caravane »
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: GestureDetector(
              onTap: () => setState(() => _menu = i),
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    color: _menu == i ? const Color(0xFF5A3470) : null,
                  ),
                  child: Row(children: [
                    Dot2D(color: _menuColors[i], size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(_menuItems[i].$2,
                          style: TextStyle(color: _menu == i ? Colors.white : const Color(0xFFD9C4E4), fontWeight: _menu == i ? FontWeight.w800 : FontWeight.w600)),
                    ),
                    if (i == 3 || i == 4 || i == 6)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: NsColors.pink,
                        ),
                        child: const Text('NEW', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white)),
                      ),
                  ]),
                ),
              ),
            ),
          ),
        const Spacer(),
        Card2D(
          padding: const EdgeInsets.all(14),
          radius: 12,
          color: const Color(0xFF4E2A60),
          border: const Color(0xFF4E2A60),
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Caravane rose', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            SizedBox(height: 4),
            Text('Village du Lac · 25/11\n12 patientes vues', style: TextStyle(color: Color(0xFFD9C4E4), fontSize: 12)),
          ]),
        ),
        const SizedBox(height: 12),
        Button2D(
          width: double.infinity,
          height: 48,
          color: const Color(0xFFBE4682),
          onTap: () => switchSession(context),
          child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.swap_horiz_rounded, size: 20),
            SizedBox(width: 6),
            Text('Changer de session'),
          ]),
        ),
      ]),
    );
  }

  Widget _topBar() {
    return Container(
      decoration: const BoxDecoration(color: kPrune),
      padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 10, 8, 10),
      // petits téléphones : boutons plus serrés (les 6 boutons et le logo tiennent dès 320 px)
      child: IconButtonTheme(
        data: IconButtonThemeData(style: IconButton.styleFrom(visualDensity: MediaQuery.sizeOf(context).width < 400 ? VisualDensity.compact : null)),
        child: Row(children: [
        Image.asset('assets/images/logo.png', width: 36),
        const SizedBox(width: 8),
        // « Fulla » en grand, « médecin » dessous : tient à côté des 6 boutons, même sur un petit téléphone
        const Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Fulla', maxLines: 1, style: TextStyle(fontSize: 20, height: 1.1, fontWeight: FontWeight.w900, color: Color(0xFFFFB3D4))),
            Text('médecin', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: Color(0xFFD9C4E4))),
          ]),
        ),
        IconButton(
          tooltip: 'Plan de soin',
          onPressed: () => setState(() => _menu = _menu == 3 ? 6 : 3),
          icon: Icon(_menu == 3 ? Icons.inbox_rounded : Icons.spa_rounded, color: const Color(0xFFFFB3D4)),
        ),
        IconButton(
          tooltip: 'Rendez-vous',
          onPressed: () => setState(() => _menu = _menu == 2 ? 6 : 2),
          icon: const Icon(Icons.event_rounded, color: Color(0xFFFFB3D4)),
        ),
        IconButton(
          tooltip: 'Double lecture (Fayçal)',
          onPressed: () => setState(() => _menu = _menu == 4 ? 6 : 4),
          icon: const Icon(Icons.biotech_rounded, color: Color(0xFFFFB3D4)),
        ),
        IconButton(
          tooltip: 'Pinky Promise (Ryma)',
          onPressed: () => setState(() => _menu = _menu == 7 ? 6 : 7),
          icon: const Icon(Icons.favorite_rounded, color: Color(0xFFFFB3D4)),
        ),
        // Fyras et Najd réunis dans un seul bouton : la barre tient sur un petit téléphone
        PopupMenuButton<int>(
          tooltip: 'Autres outils',
          icon: Icon(_menu == 8 ? Icons.bloodtype_rounded : _menu == 9 ? Icons.science_rounded : Icons.apps_rounded, color: const Color(0xFFFFB3D4)),
          onSelected: (i) => setState(() => _menu = i),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 8, child: ListTile(leading: Icon(Icons.bloodtype_rounded, color: NsColors.ok), title: Text('Fulla Équilibre'), subtitle: Text('bilan sanguin · Fyras'))),
            PopupMenuItem(value: 9, child: ListTile(leading: Icon(Icons.science_rounded, color: Color(0xFF4C7BD8)), title: Text('Tri cytologie'), subtitle: Text('lames · Najd'))),
          ],
        ),
        IconButton(
          tooltip: 'Changer de session',
          onPressed: () => switchSession(context),
          icon: const Icon(Icons.swap_horiz_rounded, color: Color(0xFFFFB3D4)),
        ),
      ])),
    );
  }

  // ------------------------------------------------------------ contenu
  Widget _content({required bool wide}) {
    final high = _cases.where((c) => c.level == 2).length;
    final empty = _cases.isEmpty;
    final list = empty
        ? Card2D(
            child: const Column(children: [
              Icon(Icons.inbox_rounded, size: 40, color: NsColors.sub),
              SizedBox(height: 8),
              Text('Aucun cas reçu pour l’instant', style: TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
              SizedBox(height: 4),
              Text('Les patientes apparaissent ici dès qu’elles envoient leur formulaire.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: NsColors.sub)),
            ]),
          )
        : _caseList();
    final detail = empty ? const SizedBox() : _detail();
    return Stack(children: [
      SingleChildScrollView(
        padding: EdgeInsets.all(wide ? 32 : 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Bonjour Docteur', style: brandTitle(size: 28)),
                Text('Voici les cas envoyés par la caravane.', style: TextStyle(fontSize: 14, color: NsColors.sub)),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                color: const Color(0xFFDEF4EA),
              ),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Dot2D(color: NsColors.ok, size: 18),
                SizedBox(width: 6),
                Text('Synchronisé', style: TextStyle(color: NsColors.ok, fontWeight: FontWeight.w700)),
              ]),
            ),
          ]),
          const SizedBox(height: 20),
          Wrap(spacing: 14, runSpacing: 14, children: [
            Reveal(delay: 60, child: _counter('Cas reçus', '${_cases.length}', Icons.inbox_rounded, NsColors.pink)),
            Reveal(delay: 130, child: _counter('Priorité haute', '$high', Icons.priority_high_rounded, NsColors.alert)),
            Reveal(delay: 200, child: _counter('Rendez-vous fixés', '${_cases.where(_isDone).length}', Icons.event_available_rounded, NsColors.ok)),
            Reveal(delay: 270, child: _counter('Villages', '${_cases.map((c) => c.village).toSet().length}', Icons.location_on_rounded, NsColors.violet)),
          ]),
          const SizedBox(height: 22),
          if (wide)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 340, child: Reveal(delay: 250, child: list)),
              const SizedBox(width: 20),
              Expanded(child: Reveal(delay: 380, child: detail)),
            ])
          else ...[
            Reveal(delay: 250, child: list),
            const SizedBox(height: 16),
            Reveal(delay: 380, child: detail),
          ],
        ]),
      ),
      // bandeau vert
      AnimatedPositioned(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutBack,
        top: _banner ? 16 : -90,
        left: 0,
        right: 0,
        child: Center(
          child: Button2D(
            color: NsColors.ok,
            onTap: () {},
            child: Text(_cases.isEmpty ? 'Rendez-vous envoyé' : 'Rendez-vous envoyé à ${_cases[_picked.clamp(0, _cases.length - 1)].id} · SMS sans résultat médical'),
          ),
        ),
      ),
    ]);
  }

  Widget _counter(String label, String value, IconData icon, Color color) {
    final w = MediaQuery.sizeOf(context).width;
    return Container(
      // téléphone : deux cartes par ligne, sur toute la largeur
      width: w > 1000 ? 230 : ((w - 32 - 14) / 2).clamp(140.0, 230.0),
      padding: const EdgeInsets.all(16),
      decoration: _box(),
      child: Row(children: [
        Dot2D(color: color, size: 44, child: Icon(icon)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: double.parse(value)),
            duration: const Duration(milliseconds: 600),
            builder: (_, v, __) => Text('${v.round()}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: NsColors.ink)),
          ),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: NsColors.sub)),
        ])),
      ]),
    );
  }

  /// Carte plate 2D.
  BoxDecoration _box() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kLine),
      );

  Widget _caseList() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Cas à traiter', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: NsColors.ink)),
      const SizedBox(height: 10),
      for (var i = 0; i < _cases.length; i++) _caseRow(i),
    ]);
  }

  Widget _caseRow(int i) {
    final c = _cases[i];
    final on = i == _picked;
    final (lvl, col, soft) = _levels[c.level];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => setState(() => _picked = i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: on ? const Color(0xFFFFF0F6) : Colors.white,
            border: Border.all(color: on ? NsColors.alert : kLine, width: on ? 1.5 : 1),
          ),
          child: Row(children: [
            Dot2D(color: col, size: 40, child: c.real ? const Icon(Icons.qr_code_2_rounded) : Text(c.id.substring(2))),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.real ? '${c.id} · nouveau' : '${c.id} · ${c.age} ans', style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
                Text('${c.village} · ${c.symptom}', style: const TextStyle(fontSize: 12, color: NsColors.sub), overflow: TextOverflow.ellipsis),
              ]),
            ),
            if (_isDone(c))
              const Icon(Icons.check_circle_rounded, color: NsColors.ok)
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(12)),
                child: Text(lvl, style: TextStyle(fontSize: 11, color: col, fontWeight: FontWeight.w700)),
              ),
          ]),
        ),
      ),
    );
  }

  /// Carte 2D « Pourquoi l'IA dit ça ? » pour le tri de la ponction (modèle WDBC).
  Widget _xaiCard(List<double> x) {
    final p = FullaModel.predict(x);
    final sh = FullaXai.shapM1(x);
    final order = List.generate(FullaModel.k, (i) => i)..sort((a, b) => sh.phi[b].abs().compareTo(sh.phi[a].abs()));
    final maxAbs = sh.phi.map((v) => v.abs()).fold(0.0, (a, b) => a > b ? a : b).clamp(0.01, 1.0);
    final t = FullaModel.triage(p);
    final cf = t == Triage.benin ? FullaXai.counterfactualM1(x, toBenign: false) : FullaXai.counterfactualM1(x, toBenign: true);
    final protos = FullaXai.prototypesM1(x);
    String fmt(double v) => v.toStringAsFixed(v < 2 ? 3 : 1).replaceAll('.', ',');
    return SizedBox(
      width: 320,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFEADCEF))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Pourquoi l’IA dit ça ? (XAI)', style: TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
          const SizedBox(height: 4),
          Text('point de départ ${(sh.base * 100).toStringAsFixed(0)} % (lame moyenne) → ${(p * 100).toStringAsFixed(1)} % pour cette lame',
              style: const TextStyle(fontSize: 11.5, color: NsColors.sub)),
          const SizedBox(height: 10),
          const Text('1 · SHAP : ce que chaque mesure ajoute ou retire', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: NsColors.ink)),
          const SizedBox(height: 6),
          for (final j in order)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(children: [
                SizedBox(width: 120, child: Text(FullaModel.labels[j], style: const TextStyle(fontSize: 11.5, color: NsColors.sub))),
                Expanded(
                  child: LayoutBuilder(builder: (context, box) {
                    final half = box.maxWidth / 2;
                    final len = half * (sh.phi[j].abs() / maxAbs);
                    return SizedBox(
                      height: 10,
                      child: Stack(children: [
                        Positioned(left: half - 0.5, top: 0, bottom: 0, child: Container(width: 1, color: const Color(0xFFD9CCE0))),
                        Positioned(
                          left: sh.phi[j] >= 0 ? half : half - len,
                          top: 1,
                          bottom: 1,
                          child: Container(
                            width: len,
                            decoration: BoxDecoration(color: sh.phi[j] >= 0 ? NsColors.pink : NsColors.ok, borderRadius: BorderRadius.circular(4)),
                          ),
                        ),
                      ]),
                    );
                  }),
                ),
                SizedBox(
                  width: 50,
                  child: Text('${sh.phi[j] >= 0 ? '+' : '−'}${(sh.phi[j].abs() * 100).toStringAsFixed(1)}',
                      textAlign: TextAlign.right, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: NsColors.ink)),
                ),
              ]),
            ),
          const SizedBox(height: 10),
          const Text('2 · Contrefactuel', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: NsColors.ink)),
          const SizedBox(height: 4),
          Text(
            cf == null
                ? 'Aucune mesure seule ne suffit à changer la décision : elle est robuste.'
                : 'La décision changerait si « ${FullaModel.labels[cf.feature]} » passait de ${fmt(cf.from)} à ${fmt(cf.to)} '
                    '(${t == Triage.benin ? 'vers « suspect »' : 'vers « bénin »'}).',
            style: const TextStyle(fontSize: 11.5, color: NsColors.ink, height: 1.35),
          ),
          const SizedBox(height: 10),
          const Text('3 · Prototypes : les 3 lames connues les plus proches', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: NsColors.ink)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final pr in protos)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: pr.malignant ? const Color(0xFFFFE4EF) : const Color(0xFFE2F4EC),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text('${pr.malignant ? 'maligne' : 'bénigne'} · distance ${pr.distance.toStringAsFixed(2)}',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: pr.malignant ? const Color(0xFFB0175A) : NsColors.ok)),
              ),
          ]),
          const SizedBox(height: 8),
          const Text('SHAP exact (5 mesures, fond = 100 lames du train). Aide à la décision : le médecin décide.',
              style: TextStyle(fontSize: 10.5, color: NsColors.sub, height: 1.3)),
        ]),
      ),
    );
  }

  /// Carte 2D : probabilité, niveau, et poids de chaque réponse pour cette patiente.
  Widget _riskCard(_Case c) {
    final codes = FullaRiskModel.parse(c.answers.firstWhere((a) => a.$1 == 'Variables BCSC').$2);
    final p = FullaRiskModel.predict(codes);
    final t = FullaRiskModel.tier(p);
    final col = switch (t) {
      RiskTier.habituel => NsColors.ok,
      RiskTier.augmente => NsColors.doubt,
      RiskTier.eleve => NsColors.alert,
    };
    final contrib = FullaXai.shapM2(codes).entries.toList()..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    final young = (codes['age_group_5_years'] ?? 99) <= 5; // < 50 ans : modèle moins fiable (AUC ≈ 0,60)
    final maxAbs = contrib.isEmpty ? 1.0 : contrib.map((e) => e.value.abs()).reduce((a, b) => a > b ? a : b).clamp(0.005, 1.0);
    return SizedBox(
      width: 300,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFEADCEF))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Profil de risque (modèle BCSC)', style: TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${(p * 100).toStringAsFixed(1)} %', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: col)),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text('× ${FullaRiskModel.rr(p).toStringAsFixed(1)} la moyenne', style: const TextStyle(fontSize: 13, color: NsColors.sub)),
            ),
          ]),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: col.withOpacity(0.12), borderRadius: BorderRadius.circular(20)),
            child: Text(FullaRiskModel.tierLabel(t), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: col)),
          ),
          const SizedBox(height: 12),
          const Text('Ce qui pèse pour cette patiente (SHAP)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: NsColors.ink)),
          const SizedBox(height: 6),
          for (final e in contrib)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(children: [
                SizedBox(width: 118, child: Text(FullaRiskModel.labels[e.key] ?? e.key, style: const TextStyle(fontSize: 11.5, color: NsColors.sub))),
                // barre centrée : à droite = augmente le risque, à gauche = le diminue
                Expanded(
                  child: LayoutBuilder(builder: (context, box) {
                    final half = box.maxWidth / 2;
                    final len = half * (e.value.abs() / maxAbs);
                    return SizedBox(
                      height: 10,
                      child: Stack(children: [
                        Positioned(left: half - 0.5, top: 0, bottom: 0, child: Container(width: 1, color: const Color(0xFFD9CCE0))),
                        Positioned(
                          left: e.value >= 0 ? half : half - len,
                          top: 1,
                          bottom: 1,
                          child: Container(
                            width: len,
                            decoration: BoxDecoration(
                              color: e.value >= 0 ? NsColors.pink : NsColors.ok,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ]),
                    );
                  }),
                ),
                SizedBox(
                  width: 52,
                  child: Text('${e.value >= 0 ? '+' : '−'}${(e.value.abs() * 100).toStringAsFixed(1)}',
                      textAlign: TextAlign.right, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: NsColors.ink)),
                ),
              ]),
            ),
          const SizedBox(height: 6),
          if (young)
            Container(
              margin: const EdgeInsets.only(top: 4, bottom: 6),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: const Color(0xFFFFF4E0), borderRadius: BorderRadius.circular(10)),
              child: const Text('⚠ Moins de 50 ans : le modèle est moins fiable dans ce groupe (AUC ≈ 0,60). Appuyez-vous surtout sur le score d’Eisinger.',
                  style: TextStyle(fontSize: 11, color: Color(0xFF8A5300), height: 1.3)),
            ),
          Text('points de %. Réseau entraîné sur ${(FullaRiskModel.nTrain / 1000).round()} 000 femmes (BCSC) · AUC test ${FullaRiskModel.aucTest.toStringAsFixed(2)}. '
              'Association avec un antécédent de cancer, pas un risque futur : la décision reste au médecin.',
              style: const TextStyle(fontSize: 10.5, color: NsColors.sub, height: 1.3)),
        ]),
      ),
    );
  }

  /// La patiente a oublié son code secret : après confirmation, il est effacé ; elle en choisit un nouveau
  /// à sa prochaine connexion (avec son numéro de téléphone).
  Future<void> _resetPin(String uid) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remettre le code à zéro ?'),
        content: Text('Le code secret de la patiente $uid sera effacé. Vérifiez d’abord que c’est bien elle (numéro de téléphone). '
            'À sa prochaine connexion, elle choisira un nouveau code.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Remettre à zéro')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final err = await _store.resetPin(uid);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: err == null ? NsColors.ok : NsColors.alert,
      content: Text(err ?? 'C’est fait : elle choisira un nouveau code à sa prochaine connexion.'),
    ));
  }

  Widget _detail() {
    final c = _cases[_picked];
    final (lvl, col, soft) = _levels[c.level];
    final done = _isDone(c);
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: _box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(c.real ? 'Patiente ${c.id}' : 'Patiente ${c.id} · ${c.age} ans', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: NsColors.ink)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(14)),
            child: Text(lvl, style: TextStyle(color: col, fontWeight: FontWeight.w800)),
          ),
        ]),
        Text(c.village, style: const TextStyle(color: NsColors.sub)),
        if (c.real)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _resetPin(c.id),
              icon: const Icon(Icons.key_rounded, size: 18, color: NsColors.sub),
              label: const Text('Code secret oublié ? Le remettre à zéro', style: TextStyle(color: NsColors.sub, fontSize: 12.5)),
            ),
          ),
        const SizedBox(height: 18),
        Wrap(spacing: 24, runSpacing: 18, children: [
          // réponses de la patiente
          SizedBox(
            width: 280,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Réponses de la patiente', style: TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
              const SizedBox(height: 8),
              for (final (q, a) in c.answers)
                if (q != 'Variables BCSC' && q != 'Profil de risque (BCSC)') // codage technique / montré dans la carte risque
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: Text(q, style: const TextStyle(fontSize: 13, color: NsColors.sub))),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(a,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: q.startsWith('Score d’Eisinger') && !a.startsWith('0') && !a.startsWith('1 ') && !a.startsWith('2 ') ? NsColors.alert : NsColors.ink)),
                      ),
                    ]),
                  ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFF7F0FB), borderRadius: BorderRadius.circular(14)),
                child: Text('Note : ${c.note}', style: const TextStyle(fontSize: 13, color: NsColors.ink)),
              ),
            ]),
          ),
          // profil de risque (modèle BCSC entraîné) — partie d'Emna
          if (c.answers.any((a) => a.$1 == 'Variables BCSC')) _riskCard(c),
          // XAI du tri de la ponction (SHAP, contrefactuel, prototypes) — partie d'Emna
          if (c.measures != null) _xaiCard(c.measures!),
          // cellule + score IA
          SizedBox(
            width: 260,
            child: Column(children: [
              Microscope(s: c.cell.$1, x: c.cell.$2, c: c.cell.$3, size: 170, flat: true),
              const SizedBox(height: 10),
              Text(c.features, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: NsColors.sub)),
              const SizedBox(height: 10),
              Row(children: [
                const Text('Score IA', style: TextStyle(fontWeight: FontWeight.w700, color: NsColors.ink)),
                const Spacer(),
                Text(c.real && _store.byUid(c.id)?.score == null ? '—' : c.score.toStringAsFixed(2).replaceAll('.', ','), style: TextStyle(fontWeight: FontWeight.w800, color: col)),
              ]),
              const SizedBox(height: 6),
              Bar2D(value: c.score, color: col, height: 14),
            ]),
          ),
        ]),
        const Divider(height: 34),
        const Text('Décision', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: NsColors.ink)),
        const SizedBox(height: 10),
        _choices('Date', _dates, _date, (v) => setState(() => _date = v)),
        _choices('Heure', ['09:00', '11:00', '14:30'], _hour, (v) => setState(() => _hour = v)),
        _choices('Transport', ['Caravane rose', 'Taxi collectif', 'Par ses moyens'], _transport, (v) => setState(() => _transport = v)),
        const SizedBox(height: 14),
        // aperçu SMS
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: const Color(0xFFFFF6FA),
            border: Border.all(color: const Color(0xFFF6CFE0)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              Icon(Icons.sms_rounded, size: 18, color: NsColors.pink),
              SizedBox(width: 6),
              Text('SMS envoyé à la patiente', style: TextStyle(fontWeight: FontWeight.w700, color: NsColors.pink)),
            ]),
            const SizedBox(height: 6),
            Text('Bonjour, vous avez rendez-vous le $_date à $_hour à l’hôpital régional. Transport : $_transport. Fulla 🌸',
                style: const TextStyle(color: NsColors.ink)),
            const SizedBox(height: 4),
            const Text('Aucun résultat médical dans le message.', style: TextStyle(fontSize: 11, color: NsColors.sub, fontStyle: FontStyle.italic)),
          ]),
        ),
        const SizedBox(height: 14),
        Button2D(
          width: double.infinity,
          color: done ? NsColors.ok : NsColors.pink,
          onTap: done ? null : _confirm,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(done ? Icons.check_rounded : Icons.send_rounded),
            const SizedBox(width: 8),
            Text(done ? 'Rendez-vous confirmé' : 'Confirmer le rendez-vous', style: const TextStyle(fontSize: 16)),
          ]),
        ),
      ]),
    );
  }

  Widget _choices(String label, List<String> options, String value, ValueChanged<String> on) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        SizedBox(width: 90, child: Text(label, style: const TextStyle(color: NsColors.sub))),
        Expanded(
          child: Wrap(spacing: 8, runSpacing: 6, children: [
            for (final o in options)
              Chip2D(label: o, height: 40, selected: value == o, onTap: () => on(o)),
          ]),
        ),
      ]),
    );
  }
}
