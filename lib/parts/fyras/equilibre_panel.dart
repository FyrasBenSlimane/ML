import 'package:flutter/material.dart';

import 'package:neuroscan/parts/fyras/equilibre_live.dart';
import 'package:neuroscan/parts/fyras/equilibre_screen.dart';
import 'package:neuroscan/parts/fyras/fyras_model.dart';
import 'package:neuroscan/store.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/flat.dart';
import 'package:neuroscan/widgets/fx3d.dart' show Reveal;

/// PARTIE FYRAS — « Fulla Équilibre » (espace médecin, style 2D).
/// Parcours propre : prise de sang de la caravane → saisie des 4 valeurs → score du réseau →
/// « à surveiller » / « habituel » → objectifs (glycémie, insuline) → inscription au programme → contrôle à 3 mois.
/// Ne décide d'aucune mammographie et ne remplace jamais le dépistage.
const _mint = NsColors.ok;
const _demoUid = 'FUL-DEMO';
/// femme de démonstration du notebook (profil médian « à surveiller »)
const _demo = {'BMI': 31.6, 'Glucose': 100.0, 'Insulin': 9.7, 'Resistin': 29.6};
/// profil dans l'habituel (pour tester l'autre branche du parcours)
const _calme = {'BMI': 24.0, 'Glucose': 85.0, 'Insulin': 4.0, 'Resistin': 8.0};

class EquilibrePanel extends StatefulWidget {
  const EquilibrePanel({super.key, required this.wide, this.live = false});
  final bool wide;
  /// ouvre directement la console vocale « Équilibre Live »
  final bool live;

  @override
  State<EquilibrePanel> createState() => _EquilibrePanelState();
}

class _EquilibrePanelState extends State<EquilibrePanel> {
  final _store = FullaStore.instance;
  final _ctrl = {for (final f in FyrasModel.features) f: TextEditingController()};
  String _uid = _demoUid;
  Map<String, double>? _values; // valeurs mesurées
  Map<String, double> _lever = {}; // valeurs « et si… » des curseurs d'objectif
  bool _programme = true;
  bool _saved = false;
  late bool _live = widget.live;

  @override
  void initState() {
    super.initState();
    _fill(_demo);
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _compute() : null); // profil visible tout de suite
  }

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(Map<String, double> v) {
    for (final f in FyrasModel.features) {
      _ctrl[f]!.text = v[f]?.toString() ?? '';
    }
  }

  void _pick(String uid) {
    setState(() {
      _uid = uid;
      _saved = false;
    });
    _load(uid == _demoUid ? _demo : const {}); // vraie patiente : nouvelle prise de sang, champs vides
  }

  /// Remplit les 4 champs (scénario de test) et calcule tout de suite.
  void _load(Map<String, double> v) {
    _fill(v);
    _compute();
  }

  /// Démo : recule les bilans de cette patiente de 3 mois (le contrôle saisi ensuite montre l'évolution).
  void _plus3Months() {
    final p = _store.byUid(_uid);
    if (p == null) return;
    String back(String d) => DateTime.parse(d).subtract(const Duration(days: 91)).toIso8601String().substring(0, 10);
    _store.saveBilans(p.uid, [for (final b in Bilan.listFrom(p.bilans)) Bilan(date: back(b.date), values: b.values, score: b.score, programme: b.programme).toAnswer()]);
    setState(() => _saved = false);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Démo : ses bilans ont 3 mois de plus · saisis le contrôle (« Contrôle : progrès »)')));
  }

  double? _num(String f) => double.tryParse(_ctrl[f]!.text.trim().replaceAll(',', '.'));

  /// Message sous un champ : vide (rien), hors bornes (erreur) ; null = valeur correcte.
  String? _fieldError(String f) {
    final t = _ctrl[f]!.text.trim();
    if (t.isEmpty) return null;
    final x = _num(f);
    final (lo, hi) = FyrasModel.ranges[f]!;
    if (x == null) return 'un nombre';
    if (x < lo || x > hi) return 'entre ${lo.toStringAsFixed(0)} et ${hi.toStringAsFixed(0)}';
    return null;
  }

  /// Calcul en direct : dès que les 4 valeurs sont valides, le profil s'affiche (pas de bouton à presser).
  void _compute() {
    final raw = {for (final f in FyrasModel.features) f: _num(f)};
    if (FyrasModel.invalid(raw) != null) {
      setState(() => _values = null);
      return;
    }
    final v = raw.map((k, x) => MapEntry(k, x!));
    if (_values != null && FyrasModel.features.every((f) => _values![f] == v[f])) return;
    final watchNow = FyrasModel.aSurveiller(FyrasModel.predict(v));
    setState(() {
      // la case « programme » ne suit le profil que s'il change de niveau (sinon on garde le choix du médecin)
      if (_values == null || FyrasModel.aSurveiller(FyrasModel.predict(_values!)) != watchNow) _programme = watchNow;
      _values = v;
      _lever = {for (final f in FyrasModel.levers.keys) f: v[f]!};
      _saved = false;
    });
  }

  void _save() {
    final v = _values!;
    final p = _store.byUid(_uid);
    if (p != null) {
      final today = DateTime.now().toIso8601String().substring(0, 10);
      final b = Bilan(date: today, values: v, score: FyrasModel.predict(v), programme: _programme);
      _store.saveBilans(p.uid, b.addTo(p.bilans));
    }
    setState(() => _saved = true);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: _mint,
      content: Text(p != null ? 'Bilan enregistré pour $_uid · elle le voit sur la Planète Menthe, sans score' : 'Exemple : enregistrement simulé (choisis une vraie patiente)'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (_live) return EquilibreLive(onExit: () => setState(() => _live = false));
    final pad = widget.wide ? 32.0 : 16.0;
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final p = _store.byUid(_uid);
        final entry = Reveal(delay: 80, child: _entryCard());
        final result = _values == null
            ? const Card2D(child: Text('Le profil apparaît ici dès que les 4 valeurs sont valides.', style: TextStyle(color: NsColors.sub)))
            : _resultCard(p, _values!);
        return SingleChildScrollView(
          padding: EdgeInsets.all(pad),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('Fulla Équilibre', style: brandTitle(size: 28))),
              Chip2D(label: '✦ Équilibre Live (voix)', selected: true, color: kPrune, onTap: () => setState(() => _live = true)),
            ]),
            const Text('Bilan sanguin de la caravane · prévention · le médecin décide · ne remplace pas la mammographie',
                style: TextStyle(fontSize: 14, color: NsColors.sub)),
            const SizedBox(height: 14),
            Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              const Text('Patiente :', style: TextStyle(fontWeight: FontWeight.w700, color: NsColors.sub)),
              for (final x in _store.patients) Chip2D(label: x.label, selected: _uid == x.uid, color: _mint, onTap: () => _pick(x.uid)),
              Chip2D(label: 'Exemple $_demoUid', selected: _uid == _demoUid, color: NsColors.violet, onTap: () => _pick(_demoUid)),
            ]),
            const SizedBox(height: 18),
            if (widget.wide)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 420, child: entry),
                const SizedBox(width: 20),
                Expanded(child: result),
              ])
            else ...[entry, const SizedBox(height: 18), result],
            if (_values != null) ...[const SizedBox(height: 18), Reveal(delay: 280, child: _previewCard(_values!))],
            if (p != null) ...[const SizedBox(height: 18), Reveal(delay: 380, child: _followCard(p))],
            const SizedBox(height: 16),
            Text(
              'Réseau ${FyrasModel.features.length} marqueurs → couche cachée sigmoïde → 1 sortie · AUC ${FyrasModel.auc.toStringAsFixed(2)} '
              '(régression logistique ${FyrasModel.aucLr.toStringAsFixed(2)}) · ${(FyrasModel.flip * 100).toStringAsFixed(0)} % des femmes changent '
              'de niveau avec le seul bruit du labo · Breast Cancer Coimbra (116 femmes).',
              style: const TextStyle(fontSize: 12, color: NsColors.sub),
            ),
          ]),
        );
      },
    );
  }

  // ------------------------------------------------ 1 · saisie
  Widget _entryCard() {
    final last = Bilan.listFrom(_store.byUid(_uid)?.bilans).lastOrNull;
    // scénarios de test en un clic : les deux branches du parcours, un contrôle à 3 mois, une faute de frappe
    final scenarios = <(String, Map<String, double>)>[
      ('À surveiller', _demo),
      ('Habituel', _calme),
      if (last != null) ('Contrôle : progrès', {...last.values, 'Glucose': (last.values['Glucose']! * 0.85).roundToDouble(), 'Insulin': double.parse((last.values['Insulin']! * 0.7).toStringAsFixed(1))}),
      if (last != null) ('Contrôle : stable', last.values),
    ];
    return Card2D(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('1 · Prise de sang', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: NsColors.ink)),
          const Text('valeurs du laboratoire, à jeun', style: TextStyle(fontSize: 13, color: NsColors.sub)),
          if (last != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Dernier bilan : ${last.date} · glycémie ${last.values['Glucose']!.toStringAsFixed(0)} · insuline ${last.values['Insulin']}',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _mint)),
            ),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            const Text('Essayer :', style: TextStyle(fontSize: 12.5, color: NsColors.sub)),
            for (final (label, v) in scenarios) Chip2D(label: label, selected: false, color: _mint, onTap: () => _load(v)),
            // démo : le bilan du jour devient celui d'il y a 3 mois, pour saisir tout de suite le contrôle
            if (last != null && last.date == DateTime.now().toIso8601String().substring(0, 10))
              Chip2D(label: '⏩ +3 mois (démo)', selected: false, color: NsColors.violet, onTap: _plus3Months),
            Chip2D(label: 'Faute de frappe', selected: false, color: NsColors.alert, onTap: () => _load({..._demo, 'Glucose': 1000})),
            Chip2D(label: 'Vider', selected: false, color: NsColors.sub, onTap: () => _load(const {})),
          ]),
          const SizedBox(height: 14),
          Wrap(spacing: 12, runSpacing: 12, children: [
            for (final f in FyrasModel.features)
              SizedBox(
                width: 170,
                child: TextField(
                  controller: _ctrl[f],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => _compute(),
                  decoration: InputDecoration(
                    labelText: FyrasModel.labels[f],
                    suffixText: FyrasModel.units[f],
                    errorText: _fieldError(f),
                    helperText: _fieldError(f) == null ? '${FyrasModel.ranges[f]!.$1.toStringAsFixed(0)}–${FyrasModel.ranges[f]!.$2.toStringAsFixed(0)}' : null,
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 6),
          Text(_values == null ? 'Calcul automatique dès que les 4 valeurs sont valides.' : '✓ Profil calculé',
              style: TextStyle(fontSize: 12, color: _values == null ? NsColors.sub : _mint, fontWeight: FontWeight.w700)),
        ]),
      );
  }

  // ------------------------------------------------ 2 · profil + curseurs d'objectif
  Widget _resultCard(PatientRecord? p, Map<String, double> v) {
    final measured = FyrasModel.predict(v);
    final sim = {...v, ..._lever};
    final s = FyrasModel.predict(sim);
    final watch = FyrasModel.aSurveiller(s);
    final moved = _lever.entries.any((e) => e.value != v[e.key]);
    final poids = FyrasModel.poids(v).entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final prev = Bilan.listFrom(p?.bilans).where((b) => b.date != today).lastOrNull; // pas le bilan qu'on vient d'enregistrer
    return Card2D(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Text('2 · Profil métabolique', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: NsColors.ink))),
          watch ? const StatusChip.alert('À surveiller', icon: Icons.visibility_rounded) : const StatusChip.ok('Habituel', icon: Icons.check_rounded),
        ]),
        const SizedBox(height: 12),
        _scoreBar(s),
        Text(moved ? 'mesuré ${measured.toStringAsFixed(2)} → avec les objectifs ${s.toStringAsFixed(2)}' : 'score ${s.toStringAsFixed(2)}',
            style: const TextStyle(fontSize: 12, color: NsColors.sub)),
        const SizedBox(height: 14),
        const Text('Ce qui pèse le plus pour elle', style: TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
        for (final e in poids.take(2))
          Text('• ${FyrasModel.labels[e.key]} ${v[e.key]} ${FyrasModel.units[e.key]} '
              '(${e.value >= 0 ? '+' : ''}${e.value.toStringAsFixed(2)} sur le score)'),
        if (FyrasModel.aSurveiller(measured)) ...[
          const SizedBox(height: 14),
          const Text('Et si… ? Glisse un objectif', style: TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
          const Text('Un seul levier suffit. L’IMC n’est pas proposé : dans ces données il va dans le mauvais sens.',
              style: TextStyle(fontSize: 12, color: NsColors.sub)),
          for (final MapEntry(key: f, value: floor) in FyrasModel.levers.entries)
            if (v[f]! > floor)
              Row(children: [
                SizedBox(width: 90, child: Text(FyrasModel.labels[f]!, style: const TextStyle(fontWeight: FontWeight.w700))),
                Expanded(
                  child: Slider(
                    min: floor,
                    max: v[f]!,
                    value: _lever[f]!.clamp(floor, v[f]!),
                    activeColor: _mint,
                    onChanged: (x) => setState(() => _lever[f] = x),
                  ),
                ),
                SizedBox(width: 92, child: Text('${_lever[f]!.toStringAsFixed(f == 'Insulin' ? 1 : 0)} ${FyrasModel.units[f]}')),
              ]),
          Wrap(spacing: 8, children: [
            for (final e in FyrasModel.objectifs(v).entries)
              TextButton(
                onPressed: () => setState(() => _lever = {for (final f in FyrasModel.levers.keys) f: v[f]!}..[e.key] = e.value),
                child: Text('${FyrasModel.labels[e.key]} → ${e.value.toStringAsFixed(1)}'),
              ),
          ]),
        ],
        if (prev != null) ...[
          const SizedBox(height: 12),
          Text('Depuis le bilan du ${prev.date} : ${_evoLabel(FyrasModel.evolution(prev.score, measured))}',
              style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
        ],
        const SizedBox(height: 8),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _programme,
          activeColor: _mint,
          onChanged: (x) => setState(() => _programme = x ?? false),
          title: const Text('Inscrire au programme Fulla Équilibre (contrôle à 3 mois)'),
        ),
        Button2D(
          color: _mint,
          onTap: _saved ? null : _save,
          child: Text(_saved ? 'Bilan enregistré ✓' : 'Valider et enregistrer le bilan'),
        ),
      ]),
    );
  }

  /// Barre 0–1 avec le seuil marqué (même dessin que la carte de risque de Fayçal).
  Widget _scoreBar(double s) => TweenAnimationBuilder<double>(
        tween: Tween(end: s),
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth;
          final t = FyrasModel.threshold;
          return SizedBox(
            height: 40,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(left: 0, right: 0, top: 0, child: Container(height: 14, decoration: BoxDecoration(color: const Color(0xFFF1E8F4), borderRadius: BorderRadius.circular(7)))),
              Positioned(left: 0, top: 0, child: Container(width: w * v.clamp(0.0, 1.0), height: 14, decoration: BoxDecoration(color: FyrasModel.aSurveiller(v) ? NsColors.alert : _mint, borderRadius: BorderRadius.circular(7)))),
              Positioned(left: w * t - 1, top: -4, child: Container(width: 2, height: 22, color: NsColors.ink)),
              Positioned(left: w * t - 14, top: 20, child: const Text('seuil', style: TextStyle(fontSize: 11, color: NsColors.sub))),
            ]),
          );
        }),
      );

  // ------------------------------------------------ aperçu côté patiente
  Widget _previewCard(Map<String, double> v) {
    final obj = _programme ? FyrasModel.objectifs(v) : const <String, double>{};
    return Card2D(
      color: const Color(0xFFF2FBF6),
      border: const Color(0xFFCFEBDD),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Aperçu · ce que la patiente reçoit', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _mint)),
        const SizedBox(height: 6),
        Text(EquilibreScreen.message(_programme), style: const TextStyle(color: NsColors.ink, height: 1.4)),
        for (final e in obj.entries)
          Text('• ${FyrasModel.labels[e.key]} : viser ${e.value.toStringAsFixed(0)} ${FyrasModel.units[e.key]}', style: const TextStyle(color: NsColors.ink)),
        const SizedBox(height: 6),
        const Text('Sans score · sans le mot « risque » · Planète Menthe', style: TextStyle(fontSize: 12, color: NsColors.sub)),
      ]),
    );
  }

  // ------------------------------------------------ 3 · suivi : changement réel ou bruit du labo ?
  Widget _followCard(PatientRecord p) {
    final list = Bilan.listFrom(p.bilans);
    if (list.isEmpty) return const EmptyState(icon: Icons.history_rounded, title: 'Pas encore de bilan pour cette patiente');
    return Card2D(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('3 · Suivi', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: NsColors.ink)),
        Text('bande grise = bruit du labo (± ${FyrasModel.mdc.toStringAsFixed(2)}) : un point dedans n’est pas un vrai changement',
            style: const TextStyle(fontSize: 12, color: NsColors.sub)),
        const SizedBox(height: 10),
        Row(children: [
          SizedBox(width: 96, child: Text(list.first.date, style: const TextStyle(fontWeight: FontWeight.w700))),
          Expanded(child: _track(null, list.first.score)),
          SizedBox(width: 120, child: Text(list.first.programme ? '  1er bilan · programme' : '  1er bilan', style: const TextStyle(fontSize: 12, color: NsColors.sub))),
        ]),
        for (var i = 1; i < list.length; i++)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: [
              SizedBox(width: 96, child: Text(list[i].date, style: const TextStyle(fontWeight: FontWeight.w700))),
              Expanded(child: _track(list[i - 1].score, list[i].score)),
              SizedBox(width: 120, child: Text('  ${_evoLabel(FyrasModel.evolution(list[i - 1].score, list[i].score))}', style: const TextStyle(fontSize: 12, color: NsColors.sub))),
            ]),
          ),
      ]),
    );
  }

  /// Ligne 0–1 : bande ± MDC autour du bilan précédent, point creux = avant, point plein = après.
  Widget _track(double? avant, double apres) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        double x(double q) => w * q.clamp(0.0, 1.0);
        final col = avant == null
            ? NsColors.sub
            : switch (FyrasModel.evolution(avant, apres)) { Evolution.amelioration => _mint, Evolution.degradation => NsColors.alert, Evolution.stable => NsColors.doubt };
        return SizedBox(
          height: 22,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(left: 0, right: 0, top: 10, child: Container(height: 2, color: kLine)),
            if (avant != null)
              Positioned(left: x(avant - FyrasModel.mdc), top: 4, child: Container(width: x(avant + FyrasModel.mdc) - x(avant - FyrasModel.mdc), height: 14, decoration: BoxDecoration(color: const Color(0x22000000), borderRadius: BorderRadius.circular(7)))),
            Positioned(left: x(FyrasModel.threshold) - 1, top: 2, child: Container(width: 2, height: 18, color: NsColors.ink)),
            if (avant != null)
              Positioned(left: x(avant) - 6, top: 5, child: Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: NsColors.sub, width: 2)))),
            Positioned(left: x(apres) - 7, top: 4, child: Dot2D(color: col, size: 14)),
          ]),
        );
      });

  static String _evoLabel(Evolution e) => switch (e) {
        Evolution.amelioration => 'amélioration réelle',
        Evolution.stable => 'stable (bruit du labo)',
        Evolution.degradation => 'à revoir',
      };
}
