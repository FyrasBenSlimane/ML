import 'dart:math';

import 'package:flutter/material.dart';

import 'package:neuroscan/parts/fatma/fatma_model.dart';
import 'package:neuroscan/store.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/flat.dart';
import 'package:neuroscan/widgets/fx3d.dart' show Reveal, darken;

/// PARTIE FATMA — onglet « Plan de soin » de l'espace médecin (style 2D).
/// Aide à la décision : risque élevé / faible → le médecin choisit le parcours
/// et envoie une notification douce à la patiente (sans score).
class CarePlanPanel extends StatefulWidget {
  const CarePlanPanel({super.key, required this.wide});
  final bool wide;

  @override
  State<CarePlanPanel> createState() => _CarePlanPanelState();
}

const _demoUid = 'FUL-7K3P';
const _steps = ['Chirurgie', 'Chimiothérapie', 'Radiothérapie', 'Hormonothérapie'];
const _rose = Color(0xFFD9407A);
const _green = Color(0xFF2F966E);
const _orange = Color(0xFFDE8028);
const _lilac = Color(0xFFA06EF0);

class _CarePlanPanelState extends State<CarePlanPanel> {
  final _store = FullaStore.instance;
  String _uid = _demoUid;
  // fiche clinique (saisie par le médecin)
  int _age = 52, _nodes = 0, _grade = 2;
  double _size = 24;
  bool _rh = true, _her2 = false;
  final List<String> _chosen = [];
  bool _sent = false;

  double _thr = FatmaModel.threshold;

  // ------------------------------------------------ vrai modèle (réseau entraîné sur METABRIC, Taguchi L9)
  List<double> get _x => [_age.toDouble(), _size, _nodes.toDouble(), _grade.toDouble(), _rh ? 1.0 : 0.0, _her2 ? 1.0 : 0.0];
  double get _risk => FatmaModel.predict(_x);
  Map<String, double> get _shap => FatmaModel.shap(_x);

  void _pick(String uid) => setState(() {
        _uid = uid;
        _chosen.clear();
        _sent = _store.byUid(uid)?.carePlan != null;
      });

  void _send() {
    final real = _store.byUid(_uid) != null;
    if (real) _store.sendCarePlan(_uid, CarePlan(List.of(_chosen), _risk, _thr));
    setState(() => _sent = true);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: _green,
      content: Text(real ? 'Notification envoyée à $_uid · aucun résultat médical' : 'Exemple : notification simulée (crée une patiente pour la recevoir)'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final patients = _store.patients.where((p) => p.answers != null).toList();
        final cards1 = Reveal(delay: 80, child: _ficheCard());
        final cards2 = Column(children: [Reveal(delay: 180, child: _thresholdCard()), const SizedBox(height: 18), Reveal(delay: 280, child: _whyCard())]);
        return SingleChildScrollView(
          padding: EdgeInsets.all(widget.wide ? 32 : 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Plan de soin', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: NsColors.ink)),
            const Text('Aide à la décision · le médecin décide', style: TextStyle(fontSize: 14, color: NsColors.sub)),
            const SizedBox(height: 14),
            Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              const Text('Patiente :', style: TextStyle(fontWeight: FontWeight.w700, color: NsColors.sub)),
              for (final p in patients) Chip2D(label: p.label, selected: _uid == p.uid, onTap: () => _pick(p.uid)),
              Chip2D(label: 'Exemple $_demoUid', selected: _uid == _demoUid, onTap: () => _pick(_demoUid), color: _lilac),
            ]),
            const SizedBox(height: 18),
            if (widget.wide)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 520, child: cards1),
                const SizedBox(width: 20),
                Expanded(child: cards2),
              ])
            else ...[cards1, const SizedBox(height: 18), cards2],
            const SizedBox(height: 18),
            Reveal(delay: 380, child: _decisionCard()),
          ]),
        );
      },
    );
  }

  // ------------------------------------------------ fiche + jauge cœur
  Widget _ficheCard() {
    final r = _risk;
    final near = (r - _thr).abs() < 0.06;
    final (label, col, soft) = near
        ? ('Cas limite · à discuter en RCP', _orange, const Color(0xFFFDECD6))
        : (r >= _thr ? ('Risque élevé', _rose, const Color(0xFFFFE2EE)) : ('Risque faible', _green, const Color(0xFFDEF4EA)));
    final heartCol = Color.lerp(const Color(0xFF46C496), const Color(0xFFE83C64), ((r - 0.25) / 0.45).clamp(0.0, 1.0))!;
    return Card2D(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Patiente $_uid', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: NsColors.ink)),
        const Text('reliée à la session de dépistage', style: TextStyle(fontSize: 13, color: NsColors.sub)),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(children: [
              _row('Âge', _stepper('$_age ans', () => setState(() => _age = max(18, _age - 1)), () => setState(() => _age = min(95, _age + 1)))),
              _row('Taille', Row(children: [
                Expanded(
                  child: SliderTheme(
                    data: slider2D(context, NsColors.pink),
                    child: Slider(min: 5, max: 60, value: _size, onChanged: (v) => setState(() => _size = v)),
                  ),
                ),
                Text('${_size.round()} mm', style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
              ])),
              _row('Ganglions', _stepper('$_nodes atteint${_nodes > 1 ? 's' : ''}', () => setState(() => _nodes = max(0, _nodes - 1)), () => setState(() => _nodes = min(10, _nodes + 1)))),
              _row('Grade', Wrap(spacing: 6, children: [
                for (final g in [1, 2, 3]) Chip2D(label: '$g', height: 36, selected: _grade == g, onTap: () => setState(() => _grade = g)),
              ])),
              _row('RH', Wrap(spacing: 6, children: [
                Chip2D(label: 'positif', height: 36, selected: _rh, onTap: () => setState(() => _rh = true)),
                Chip2D(label: 'négatif', height: 36, selected: !_rh, onTap: () => setState(() => _rh = false)),
              ])),
              _row('HER2', Wrap(spacing: 6, children: [
                Chip2D(label: 'positif', height: 36, selected: _her2, onTap: () => setState(() => _her2 = true)),
                Chip2D(label: 'négatif', height: 36, selected: !_her2, onTap: () => setState(() => _her2 = false)),
              ])),
            ]),
          ),
          const SizedBox(width: 10),
          Column(children: [
            const SizedBox(height: 20),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: r),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => Heart2D(
                size: 150,
                fill: 0.08 + 0.84 * v,
                color: heartCol,
                child: Text(v.toStringAsFixed(2).replaceAll('.', ','),
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: v < 0.5 ? NsColors.ink : Colors.white,
                        shadows: [Shadow(color: v < 0.5 ? Colors.white : darken(heartCol, 0.4), offset: const Offset(0, 1.5))])),
              ),
            ),
            const Text('risque de décès\npar cancer à 5 ans', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: NsColors.sub)),
          ]),
        ]),
        const SizedBox(height: 14),
        Card2D(
          radius: 12,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          color: soft,
          border: soft,
          child: Row(children: [
            Dot2D(color: col, size: 26),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: col))),
          ]),
        ),
      ]),
    );
  }

  Widget _row(String k, Widget v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          SizedBox(width: 92, child: Text(k, style: const TextStyle(color: NsColors.sub))),
          Expanded(child: v),
        ]),
      );

  Widget _stepper(String value, VoidCallback minus, VoidCallback plus) => Row(children: [
        GestureDetector(onTap: minus, child: const Dot2D(color: Color(0xFFF1A8C8), size: 30, child: Icon(Icons.remove_rounded))),
        const SizedBox(width: 10),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
        const SizedBox(width: 10),
        GestureDetector(onTap: plus, child: const Dot2D(color: NsColors.pink, size: 30, child: Icon(Icons.add_rounded))),
      ]);

  // ------------------------------------------------ seuil (vrais chiffres du jeu de test METABRIC)
  Widget _thresholdCard() {
    final (sens, spec) = FatmaModel.atThreshold(_thr);
    return Card2D(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Curseur du seuil', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: NsColors.ink)),
        Text('vrais résultats du test METABRIC (${FatmaModel.nTest} patientes), ramenés sur 100',
            style: const TextStyle(fontSize: 12, color: NsColors.sub)),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
            child: SliderTheme(
              data: slider2D(context, NsColors.pink),
              child: Slider(min: 0.1, max: 0.9, value: _thr.clamp(0.1, 0.9), onChanged: (v) => setState(() => _thr = v)),
            ),
          ),
          Text('seuil ${_thr.toStringAsFixed(2).replaceAll('.', ',')}', style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.pink)),
        ]),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => setState(() => _thr = FatmaModel.threshold),
            child: Text('seuil conseillé ${FatmaModel.threshold.toStringAsFixed(2).replaceAll('.', ',')} · ne rate presque aucun risque élevé'),
          ),
        ),
        Wrap(spacing: 30, runSpacing: 10, children: [
          _counter((100 * (1 - sens)).round(), 'sur 100 risques élevés : ratées', _rose),
          _counter((100 * spec).round(), 'sur 100 faibles risques : chimio évitable', _green),
        ]),
        const SizedBox(height: 8),
        Text('Réseau 6 → ${FatmaModel.hidden} → 1 · Taguchi L9 · AUC test ${FatmaModel.auc.toStringAsFixed(2).replaceAll('.', ',')} '
            '(régression logistique ${FatmaModel.aucLr.toStringAsFixed(2).replaceAll('.', ',')})',
            style: const TextStyle(fontSize: 11, color: NsColors.sub)),
      ]),
    );
  }

  Widget _counter(int n, String label, Color c) => Row(mainAxisSize: MainAxisSize.min, children: [
        Dot2D(color: c, size: 26),
        const SizedBox(width: 10),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: n.toDouble()),
          duration: const Duration(milliseconds: 400),
          builder: (_, v, __) => Text('${v.round()}', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: c)),
        ),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(color: NsColors.sub)),
      ]);

  // ------------------------------------------------ ce qui a pesé (XAI : valeurs de Shapley exactes)
  Widget _whyCard() {
    final sh = _shap.entries.toList()..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    final maxAbs = sh.map((e) => e.value.abs()).fold<double>(0.01, (a, b) => a > b ? a : b);
    return Card2D(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Et si… ?  Ce qui a pesé', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: NsColors.ink)),
        const Text('SHAP · rose = augmente le risque, vert = le diminue · change la fiche : les barres bougent', style: TextStyle(fontSize: 12, color: NsColors.sub)),
        const SizedBox(height: 10),
        for (final e in sh)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              SizedBox(width: 100, child: Text(FatmaModel.labels[e.key]!, style: const TextStyle(color: NsColors.sub, fontSize: 13))),
              Expanded(
                child: LayoutBuilder(builder: (context, box) {
                  final half = box.maxWidth / 2;
                  final len = half * e.value.abs() / maxAbs;
                  return SizedBox(
                    height: 12,
                    child: Stack(children: [
                      Positioned(left: half - 0.5, top: 0, bottom: 0, child: Container(width: 1, color: kLine)),
                      Positioned(
                        left: e.value >= 0 ? half : half - len,
                        top: 1,
                        bottom: 1,
                        child: Container(width: len, decoration: BoxDecoration(color: e.value >= 0 ? _rose : _green, borderRadius: BorderRadius.circular(4))),
                      ),
                    ]),
                  );
                }),
              ),
              SizedBox(
                width: 56,
                child: Text('${e.value >= 0 ? '+' : '−'}${(100 * e.value.abs()).toStringAsFixed(1)}',
                    textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: NsColors.ink)),
              ),
            ]),
          ),
        const SizedBox(height: 6),
        const Text('en points de %. Aide à la décision : la décision reste au médecin (et à la RCP).', style: TextStyle(fontSize: 11, color: NsColors.sub)),
      ]),
    );
  }

  // ------------------------------------------------ décision + message
  Widget _decisionCard() {
    final preview = Card2D(
      color: const Color(0xFFFFF6FA),
      border: const Color(0xFFF6CFE0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Aperçu · ce que la patiente reçoit', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: NsColors.pink)),
        const SizedBox(height: 10),
        const Row(children: [
          Flower2D(size: 50),
          SizedBox(width: 14),
          Expanded(
            child: Text('Ton médecin a préparé ton plan de soin. Il t’attend pour en parler.',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: NsColors.ink)),
          ),
        ]),
        const SizedBox(height: 10),
        const Text('Sans score · sans mot « risque » · explication de vive voix au rendez-vous', style: TextStyle(fontSize: 12, color: NsColors.sub)),
      ]),
    );
    final questions = _store.byUid(_uid)?.questions ?? const <String>[];
    final left = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Décision du médecin', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: NsColors.ink)),
      const SizedBox(height: 12),
      Wrap(spacing: 10, runSpacing: 4, children: [
        for (final s in _steps)
          Chip2D(
            label: s,
            selected: _chosen.contains(s),
            onTap: () => setState(() {
              if (_chosen.contains(s)) {
                _chosen.remove(s);
              } else {
                _chosen.add(s);
              }
              _sent = false;
            }),
          ),
      ]),
      const SizedBox(height: 16),
      if (_chosen.isEmpty)
        const Text('Touche les étapes dans l’ordre du parcours.', style: TextStyle(color: NsColors.sub))
      else
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (var i = 0; i < _chosen.length; i++) ...[
            if (i > 0) Container(width: 34, height: 4, color: kLine),
            Column(mainAxisSize: MainAxisSize.min, children: [
              TweenAnimationBuilder<double>(
                key: ValueKey(_chosen[i]),
                tween: Tween(begin: 0.3, end: 1),
                duration: const Duration(milliseconds: 450),
                curve: Curves.elasticOut,
                builder: (_, v, __) => Transform.scale(scale: v, child: Heart2D(size: 40, child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)))),
              ),
              Text(_chosen[i], style: const TextStyle(fontSize: 12, color: NsColors.ink)),
            ]),
          ],
        ]),
      const SizedBox(height: 18),
      Button2D(
        width: 340,
        color: _sent ? _green : NsColors.pink,
        onTap: _chosen.isEmpty || _sent ? null : _send,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(_sent ? Icons.check_rounded : Icons.send_rounded),
          const SizedBox(width: 8),
          Text(_sent ? 'Envoyé à $_uid' : 'Envoyer à la patiente', style: const TextStyle(fontSize: 16)),
        ]),
      ),
      if (questions.isNotEmpty) ...[
        const SizedBox(height: 18),
        const Text('Questions de la patiente', style: TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
        const SizedBox(height: 6),
        for (final qq in questions)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: [
              const Dot2D(color: _lilac, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text('« $qq »', style: const TextStyle(color: NsColors.ink, fontStyle: FontStyle.italic))),
            ]),
          ),
      ],
    ]);
    return Card2D(
      child: widget.wide
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: left),
              const SizedBox(width: 24),
              SizedBox(width: 420, child: preview),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [left, const SizedBox(height: 16), preview]),
    );
  }
}
