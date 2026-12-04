import 'dart:math';

import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import 'package:neuroscan/session.dart';
import 'package:neuroscan/parts/emna/fulla_model.dart';
import 'package:neuroscan/parts/emna/caravane_chat.dart';
import 'package:neuroscan/parts/emna/xai.dart';
import 'package:neuroscan/store.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/cell.dart';
import 'package:neuroscan/widgets/fx3d.dart';

/// Planète Labo : outil de l'agente de santé, hors ligne.
/// Onglet 1 « Apprendre » : laboratoire de la cellule (curseurs → la cellule change → avis de l'IA).
/// Onglet 2 « Analyser une patiente » : l'agente SAISIT les 5 mesures → tri à deux seuils (vrai modèle, sur le téléphone).
/// Onglet 3 « Caravane · avec Emna » : la même analyse en conversation vocale avec l'avatar.
class LabScreen extends StatefulWidget {
  const LabScreen({super.key, this.startOnAnalyse = false, this.agentSession = false, this.learnOnly = false, this.initial, this.prepare = false, this.forUid, this.onSampleSaved});
  /// true (médecin) : le labo sert à PRÉPARER le prélèvement d'une patiente → la lame part sur la table lumineuse.
  final bool prepare;
  /// patiente choisie au départ (ex. depuis un cas de la Caravane)
  final String? forUid;
  final ValueChanged<String>? onSampleSaved;
  /// valeurs de départ (ex. les 5 mesures d'une lame de patiente)
  final List<double>? initial;
  final bool startOnAnalyse;
  /// true : seulement le laboratoire de la cellule (3D), sans en-tête ni onglets — intégré chez le médecin.
  final bool learnOnly;
  /// true quand l'agente est connectée : bouton « Changer de session ».
  final bool agentSession;

  @override
  State<LabScreen> createState() => _LabScreenState();
}

class _LabScreenState extends State<LabScreen> with SingleTickerProviderStateMixin {
  late int _tab = widget.startOnAnalyse ? 1 : (widget.agentSession ? 2 : 0);
  /// Les 5 mesures du vrai modèle (départ : une patiente bénigne du jeu de test).
  late final List<double> _v = List.of(widget.initial ?? FullaModel.examples['benin']!);
  late String? _forUid = widget.forUid;
  String _side = 'G';
  String _ex = 'malin';
  bool _wasSus = false;
  late final AnimationController _wobble = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();

  int _lastMoved = 0;
  int _micros = 0; // durée du dernier calcul sur le téléphone

  // Analyse : saisie des 5 mesures par l'agente
  int _step = 0; // 0 saisie, 2 résultat, 3 médecin prévenu
  final List<TextEditingController> _mc = List.generate(5, (_) => TextEditingController());
  List<double>? _input;
  String? _inputError;
  final _uidCtrl = TextEditingController();
  PatientRecord? _patient;
  String? _uidError;

  @override
  void dispose() {
    _wobble.dispose();
    for (final c in _mc) {
      c.dispose();
    }
    _uidCtrl.dispose();
    super.dispose();
  }

  /// Calcul chronométré (pour montrer que c'est instantané sur le téléphone).
  double _predictTimed(List<double> v) {
    final sw = Stopwatch()..start();
    final p = FullaModel.predict(v);
    _micros = sw.elapsedMicroseconds;
    return p;
  }

  static const _stages = ['Le noyau grossit', 'Le contour devient irrégulier', 'La texture devient granuleuse', 'Les noyaux varient en taille', 'Des creux apparaissent'];

  double _n(int i, double v) => ((v - FullaModel.minV[i]) / (FullaModel.maxV[i] - FullaModel.minV[i])).clamp(0.0, 1.0);

  /// Paramètres du dessin de la cellule à partir des vraies mesures.
  (double, double, double) _cellOf(List<double> v) => (_n(0, v[0]) * 0.8 + _n(3, v[3]) * 0.2, _n(2, v[2]) * 0.7 + _n(1, v[1]) * 0.3, _n(4, v[4]));

  (String, String, Color) _triageText(double p) => switch (FullaModel.triage(p)) {
        Triage.benin => ('Bénin · suivi normal', 'l’IA est sûre : pas besoin d’attendre le médecin', const Color(0xFF2F966E)),
        Triage.doute => ('Doute → avis du médecin', 'l’IA passe la main : le médecin regarde ce cas', const Color(0xFFDE8028)),
        Triage.prioritaire => ('Priorité haute', 'rendez-vous rapide à l’hôpital', const Color(0xFFD9407A)),
      };

  void _findPatient(String code) {
    final p = FullaStore.instance.byUid(code);
    setState(() {
      _patient = p;
      _uidError = code.trim().isEmpty || p != null ? null : 'Code inconnu : vérifie avec la patiente.';
    });
  }

  void _changed() {
    final sus = FullaModel.predict(_v) >= FullaModel.tHigh;
    if (sus && !_wasSus) HapticFeedback.mediumImpact();
    _wasSus = sus;
  }

  /// Lit les 5 champs de saisie et lance le calcul.
  void _compute() {
    if (_uidCtrl.text.trim().isNotEmpty && _patient == null) {
      setState(() => _uidError = 'Code inconnu : vérifie avec la patiente.');
      return;
    }
    final vals = <double>[];
    for (var i = 0; i < 5; i++) {
      final v = double.tryParse(_mc[i].text.trim().replaceAll(',', '.'));
      if (v == null) {
        setState(() => _inputError = 'Remplis la mesure « ${FullaModel.labels[i]} ».');
        return;
      }
      vals.add(v);
    }
    setState(() {
      _input = vals;
      _inputError = null;
      _step = 2;
    });
    HapticFeedback.mediumImpact();
  }

  void _fillExample(String key) {
    _ex = key;
    final v = FullaModel.examples[key]!;
    for (var i = 0; i < 5; i++) {
      _mc[i].text = v[i].toString().replaceAll('.', ',');
    }
    setState(() => _inputError = null);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.learnOnly) {
      return Aurora(base: const [Color(0xFFFCECFA), Color(0xFFE8DCFF)], child: _learn());
    }
    return Scaffold(
      body: Aurora(
        base: const [Color(0xFFFCECFA), Color(0xFFE8DCFF)],
        child: SafeArea(
          child: Column(children: [
            _header(),
            _tabs(),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                child: KeyedSubtree(
                  key: ValueKey(_tab),
                  child: switch (_tab) {
                    0 => _learn(),
                    1 => _analyse(),
                    _ => Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1150),
                          child: const Padding(padding: EdgeInsets.all(16), child: CaravaneChat()),
                        ),
                      ),
                  },
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(children: [
        if (!widget.agentSession)
          IconButton(
            tooltip: 'Retour',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded, color: NsColors.ink),
          ),
        Image.asset('assets/images/logo.png', width: 44),
        const SizedBox(width: 10),
        const Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Planète Labo', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: NsColors.ink)),
            Text('Fulla · outil de l’agente de santé · hors ligne', style: TextStyle(fontSize: 13, color: NsColors.sub)),
          ]),
        ),
        if (widget.agentSession)
          TextButton.icon(
            onPressed: () => switchSession(context),
            icon: const Icon(Icons.swap_horiz_rounded, color: NsColors.pink),
            label: const Text('Changer de session', style: TextStyle(color: NsColors.pink)),
          ),
      ]),
    );
  }

  Widget _tabs() {
    Widget tab(String label, int i) {
      final on = _tab == i;
      return GestureDetector(
        onTap: () => setState(() => _tab = i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: on ? [lighten(NsColors.pink, 0.28), darken(NsColors.pink, 0.06)] : const [Colors.white, Color(0xFFFBEAF3)],
            ),
            border: Border.all(color: on ? darken(NsColors.pink, 0.2) : Colors.white, width: 2),
            boxShadow: [
              BoxShadow(color: (on ? NsColors.pink : const Color(0xFF78285F)).withOpacity(on ? 0.45 : 0.14), blurRadius: 14, offset: const Offset(0, 7)),
              if (on) BoxShadow(color: darken(NsColors.pink, 0.3), offset: const Offset(0, 4)),
            ],
          ),
          child: Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: on ? Colors.white : NsColors.ink)),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 8, children: [
        tab('Laboratoire de la cellule', 0),
        tab('Analyser une patiente', 1),
        tab('🎙️ Caravane · avec Emna', 2),
      ]),
    );
  }

  // ------------------------------------------------------------ Apprendre (laboratoire de la cellule)
  Widget _learn() {
    final p = _predictTimed(_v);
    final (title, _, col) = _triageText(p);
    final (cs, cx, cc) = _cellOf(_v);
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth > 900;
      final scopeSize = wide ? min(box.maxHeight * 0.78, 520.0) : min(box.maxWidth * 0.86, 380.0);
      final scope = Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('vue au microscope (illustration)', style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: NsColors.sub)),
        const SizedBox(height: 8),
        AnimatedBuilder(
          animation: _wobble,
          builder: (_, __) => Microscope(s: cs, x: cx, c: cc, score: p, t: _wobble.value * 2 * pi, size: scopeSize),
        ),
        const SizedBox(height: 14),
        Container(
          width: scopeSize * 0.85,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          decoration: BoxDecoration(color: const Color(0xFF3B1E4A), borderRadius: BorderRadius.circular(30)),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Text('${_lastMoved + 1} · ${_stages[_lastMoved]}',
                key: ValueKey(_lastMoved), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ),
      ]);
      final sliders = _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < FullaModel.k; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              SizedBox(
                width: 150,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(FullaModel.labels[i], style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _lastMoved == i ? NsColors.pink : NsColors.ink)),
                  Text(FullaModel.hints[i], style: const TextStyle(fontSize: 11, color: NsColors.sub)),
                ]),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(_v[i].toStringAsFixed(_v[i] < 2 ? 3 : 1).replaceAll('.', ','), style: const TextStyle(fontSize: 12, color: NsColors.sub, fontFeatures: [FontFeature.tabularFigures()])),
                  SliderTheme(
                    data: slider3D(context, NsColors.pink),
                    child: Slider(
                      value: _n(i, _v[i]),
                      onChanged: (t) => setState(() {
                        _v[i] = FullaModel.minV[i] + t * (FullaModel.maxV[i] - FullaModel.minV[i]);
                        _lastMoved = i;
                        _changed();
                      }),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final e in const [('benin', 'Exemple bénin'), ('doute', 'Exemple doute'), ('malin', 'Exemple malin')])
            Chip3D(label: e.$2, height: 34, selected: false, onTap: () => setState(() {
                  _v.setAll(0, FullaModel.examples[e.$1]!);
                  _changed();
                })),
        ]),
      ]));
      final avis = _avisCard(p, title, col, x: _v);
      final panel = ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (widget.prepare) ...[_prepareCard(p), const SizedBox(height: 16)],
          sliders,
          const SizedBox(height: 16),
          avis,
        ]),
      );
      // en-tête du laboratoire, comme sur la maquette
      final header = Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 6, children: [
        const Text.rich(TextSpan(children: [
          TextSpan(text: 'Fulla', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: NsColors.pink, letterSpacing: 0.5)),
          TextSpan(text: '  ·  Laboratoire de la cellule', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: NsColors.ink)),
        ])),
        Row(mainAxisSize: MainAxisSize.min, children: [
          const Orb(color: Color(0xFF2F966E), size: 10, shadow: false),
          const SizedBox(width: 6),
          Text(widget.learnOnly ? 'vrai modèle · espace médecin' : 'hors ligne · outil de formation (agente de santé)', style: TextStyle(fontSize: 12, color: NsColors.sub.withOpacity(0.9))),
        ]),
      ]);
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1240),
            child: ClayCard(
              lift: false,
              radius: 34,
              padding: const EdgeInsets.fromLTRB(28, 22, 28, 28),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                header,
                const SizedBox(height: 14),
                wide
                    ? Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.center, children: [scope, const SizedBox(width: 36), Flexible(child: panel)])
                    : Column(children: [scope, const SizedBox(height: 20), panel]),
              ]),
            ),
          ),
        ),
      );
    });
  }

  /// Médecin : préparer la lame d'UNE patiente (les 5 mesures réglées ici) → table lumineuse.
  Widget _prepareCard(double p) {
    final store = FullaStore.instance;
    final pats = [for (final r in store.patients.reversed) if (r.answers != null) r];
    if (_forUid != null && pats.every((r) => r.uid != _forUid)) _forUid = null;
    _forUid ??= pats.isEmpty ? null : pats.first.uid;
    final me = _forUid == null ? null : store.byUid(_forUid!);
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Préparer le prélèvement', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: NsColors.ink)),
      const Text('choisissez la patiente, réglez la cellule, puis créez sa lame', style: TextStyle(fontSize: 12, color: NsColors.sub)),
      const SizedBox(height: 10),
      if (pats.isEmpty)
        const Text('Aucune patiente n’a encore envoyé sa fiche.', style: TextStyle(color: NsColors.sub))
      else ...[
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final r in pats)
            Chip3D(
              label: r.firstName.isEmpty ? r.uid : '${r.firstName} · ${r.uid}',
              height: 34,
              selected: r.uid == _forUid,
              onTap: () => setState(() => _forUid = r.uid),
            ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          const Text('Côté : ', style: TextStyle(color: NsColors.sub, fontWeight: FontWeight.w600)),
          Chip3D(label: 'sein gauche', height: 34, selected: _side == 'G', onTap: () => setState(() => _side = 'G')),
          const SizedBox(width: 8),
          Chip3D(label: 'sein droit', height: 34, selected: _side == 'D', onTap: () => setState(() => _side = 'D')),
        ]),
        const SizedBox(height: 12),
        Pill3D(
          height: 48,
          onTap: () {
            final s = store.addSample(_forUid!, _side, List.of(_v), p, FullaModel.triage(p).name);
            if (s == null) return;
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lame ${s.code} créée · elle est sur la table lumineuse')));
            widget.onSampleSaved?.call(_forUid!);
          },
          child: Text('Créer la lame de ${me == null || me.firstName.isEmpty ? _forUid : me.firstName}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        ),
        if (me != null && me.samples.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('déjà ${me.samples.length} lame(s) : ${me.samples.map((x) => x.code).join(', ')}', style: const TextStyle(fontSize: 12, color: NsColors.sub)),
          ),
      ],
    ]));
  }

  /// Carte « Avis de l'IA » : barre bénin → suspect avec les deux seuils, score, verdict.
  Widget _avisCard(double p, String title, Color col, {List<double>? x}) {
    return ClayCard(
      borderColor: col,
      bottom: Color.lerp(Colors.white, col, 0.06)!,
      shadow: col,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Text('Avis de l’IA', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: NsColors.ink)),
          const Spacer(),
          Text('calcul sur le téléphone · ${(_micros / 1000).toStringAsFixed(2).replaceAll('.', ',')} ms',
              style: const TextStyle(fontSize: 11, color: NsColors.sub)),
        ]),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, b) {
          final w = b.maxWidth;
          return SizedBox(
            height: 34,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(left: 0, right: 0, top: 8, child: GlossBar(value: p, color: col, height: 16)),
              for (final t in [FullaModel.tLow, FullaModel.tHigh])
                Positioned(
                  left: (w * t).clamp(0.0, w - 2),
                  top: 0,
                  child: Container(width: 2, height: 32, color: NsColors.ink),
                ),
            ]),
          );
        }),
        const SizedBox(height: 2),
        Row(children: [
          const Text('bénin', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF2F966E))),
          const Spacer(),
          Text('seuils ${FullaModel.tLow.toStringAsFixed(2).replaceAll('.', ',')} et ${FullaModel.tHigh.toStringAsFixed(2).replaceAll('.', ',')}',
              style: const TextStyle(fontSize: 11, color: NsColors.sub)),
          const Spacer(),
          const Text('suspect', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFD9407A))),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: p),
            duration: const Duration(milliseconds: 300),
            builder: (_, v, __) => Text(v.toStringAsFixed(2).replaceAll('.', ','), style: TextStyle(fontSize: 46, fontWeight: FontWeight.w900, color: col, height: 1)),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: col.withOpacity(0.10),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: col.withOpacity(0.5), width: 1.5),
              ),
              child: Text(title, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, color: col)),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        // petite onde « son » : plus le score est haut, plus le signal est fort
        Row(children: [
          for (var k = 0; k < 9; k++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.only(right: 3),
              width: 4,
              height: 5 + 13 * (0.35 + 0.65 * p) * (0.5 + 0.5 * sin(k * 1.7 + p * 6).abs()),
              decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(2)),
            ),
          const SizedBox(width: 8),
          const Text('son', style: TextStyle(fontSize: 11, color: NsColors.sub)),
        ]),
        if (x != null) ...[const SizedBox(height: 12), _shapBars(x)],
      ]),
    );
  }

  /// XAI en direct : SHAP exact des 5 mesures (rose = pousse vers « suspect », vert = vers « bénin »).
  Widget _shapBars(List<double> x) {
    final sh = FullaXai.shapM1(x);
    final maxAbs = sh.phi.map((v) => v.abs()).fold(0.0, (a, b) => a > b ? a : b).clamp(0.01, 1.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: insetDecoration(color: const Color(0xFFFBF3FA), radius: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Pourquoi ? · SHAP', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: NsColors.ink)),
        const SizedBox(height: 6),
        for (var j = 0; j < FullaModel.k; j++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(children: [
              SizedBox(width: 128, child: Text(FullaModel.labels[j], style: const TextStyle(fontSize: 11.5, color: NsColors.sub))),
              Expanded(
                child: LayoutBuilder(builder: (context, box) {
                  final half = box.maxWidth / 2;
                  final len = half * (sh.phi[j].abs() / maxAbs);
                  final pos = sh.phi[j] >= 0;
                  return SizedBox(
                    height: 12,
                    child: Stack(children: [
                      Positioned(left: half - 0.5, top: 0, bottom: 0, child: Container(width: 1, color: const Color(0xFFE0D0E6))),
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 250),
                        left: pos ? half : half - len,
                        top: 1,
                        bottom: 1,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          width: len,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: pos ? const [Color(0xFFFF8FBE), Color(0xFFE2457F)] : const [Color(0xFF7FD6A8), Color(0xFF2F966E)]),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                    ]),
                  );
                }),
              ),
              SizedBox(
                width: 44,
                child: Text('${sh.phi[j] >= 0 ? '+' : '−'}${(sh.phi[j].abs() * 100).toStringAsFixed(0)}',
                    textAlign: TextAlign.right, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: NsColors.ink)),
              ),
            ]),
          ),
        Text('départ ${(sh.base * 100).toStringAsFixed(0)} % (lame moyenne) + contributions = ${(sh.total * 100).toStringAsFixed(0)} %',
            style: const TextStyle(fontSize: 10.5, color: NsColors.sub)),
      ]),
    );
  }

  Widget _card(Widget child) => ClayCard(padding: const EdgeInsets.all(18), child: child);

  // ------------------------------------------------------------ Analyser une patiente (saisie des mesures)
  Widget _analyse() {
    final known = FullaStore.instance.patients;
    final who = _patient == null ? 'Patiente sans code (exemple)' : 'Patiente ${_patient!.label}';
    final where = _patient == null
        ? 'tape le code de la patiente pour lui envoyer le résultat'
        : (_patient!.answers == null ? 'questionnaire pas encore rempli' : 'questionnaire reçu · ${_patient!.answers!.length} réponses');
    final form = _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('1 · Code de la patiente', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: NsColors.ink)),
      const SizedBox(height: 8),
      TextField(
        controller: _uidCtrl,
        enabled: _step == 0,
        textCapitalization: TextCapitalization.characters,
        onChanged: _findPatient,
        decoration: _deco('FUL-XXXX (montré dans sa Planète Rendez-vous)', Icons.qr_code_2_rounded).copyWith(errorText: _uidError),
      ),
      if (known.isNotEmpty && _step == 0) ...[
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final k in known)
            ActionChip(
              avatar: const Icon(Icons.person_rounded, size: 16, color: NsColors.pink),
              label: Text(k.label),
              onPressed: () {
                _uidCtrl.text = k.uid;
                _findPatient(k.uid);
              },
            ),
        ]),
      ],
      const SizedBox(height: 10),
      Text(who, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: NsColors.ink)),
      Text(where, style: const TextStyle(fontSize: 13, color: NsColors.sub)),
      const SizedBox(height: 18),
      const Text('2 · Saisie des 5 mesures de la ponction', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: NsColors.ink)),
      const Text('valeurs lues sur l’image du microscope (logiciel de mesure)', style: TextStyle(fontSize: 12, color: NsColors.sub)),
      const SizedBox(height: 10),
      for (var i = 0; i < FullaModel.k; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextField(
            controller: _mc[i],
            enabled: _step == 0,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: _deco(
              '${FullaModel.labels[i]} · ${FullaModel.hints[i]}',
              Icons.straighten_rounded,
            ).copyWith(
              helperText: 'entre ${_fmt(FullaModel.minV[i])} et ${_fmt(FullaModel.maxV[i])}',
            ),
          ),
        ),
      if (_step == 0) ...[
        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          const Text('Remplir avec une ponction réelle du test :', style: TextStyle(fontSize: 12, color: NsColors.sub)),
          for (final e in const [('benin', 'A'), ('doute', 'B'), ('malin', 'C')])
            Chip3D(label: 'Ponction ${e.$2}', height: 34, selected: false, color: const Color(0xFFA06EF0), onTap: () => _fillExample(e.$1)),
        ]),
        if (_inputError != null)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(_inputError!, style: const TextStyle(color: Color(0xFFD9407A), fontWeight: FontWeight.w700))),
        const SizedBox(height: 14),
        Pill3D(
          width: double.infinity,
          onTap: _compute,
          child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.bolt_rounded),
            SizedBox(width: 8),
            Text('Calculer sur le téléphone', style: TextStyle(fontSize: 16)),
          ]),
        ),
      ],
    ]));

    Widget? result;
    if (_step >= 2 && _input != null) {
      final p = _predictTimed(_input!);
      final (title, sub, col) = _triageText(p);
      final (es, exx, ec) = _cellOf(_input!);
      result = Column(children: [
        _card(Column(children: [
          Microscope(s: es, x: exx, c: ec, score: p, size: 200),
          const SizedBox(height: 10),
          Text(sub, textAlign: TextAlign.center, style: const TextStyle(color: NsColors.sub)),
        ])),
        const SizedBox(height: 14),
        _avisCard(p, title, col, x: _input),
        const SizedBox(height: 14),
        if (_step == 2)
          Pill3D(
            width: double.infinity,
            color: const Color(0xFF6A3C7E),
            onTap: () {
              HapticFeedback.lightImpact();
              if (_patient != null) {
                FullaStore.instance.saveScore(_patient!.uid, p, measures: List.of(_input!), triage: FullaModel.triage(p).name);
              }
              setState(() => _step = 3);
              celebrate(context);
            },
            child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.send_rounded),
              SizedBox(width: 8),
              Text('Envoyer au médecin référent', style: TextStyle(fontSize: 16)),
            ]),
          ),
        if (_step == 3)
          ClayCard(
            bottom: const Color(0xFFDEF4EA),
            shadow: const Color(0xFF2F966E),
            child: Text(
              _patient == null
                  ? 'Exemple : rien n’est envoyé (aucun code patiente).'
                  : 'Envoyé · le cas ${_patient!.uid} apparaît chez le médecin.\nLa patiente recevra un rendez-vous, sans résultat médical.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF2F966E), fontWeight: FontWeight.w700),
            ),
          ),
        TextButton(
          onPressed: () => setState(() {
            _step = 0;
            _input = null;
            _patient = null;
            _uidCtrl.clear();
            for (final c in _mc) {
              c.clear();
            }
          }),
          child: Text(_step == 3 ? 'Nouvelle patiente' : 'Modifier les mesures', style: const TextStyle(color: NsColors.pink)),
        ),
      ]);
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth > 980;
          if (wide && result != null) {
            return ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: form),
                const SizedBox(width: 20),
                Expanded(child: result!),
              ]),
            );
          }
          return ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(children: [form, if (result != null) ...[const SizedBox(height: 16), result!]]),
          );
        }),
      ),
    );
  }

  static String _fmt(double v) => v.toStringAsFixed(v < 2 ? 3 : 1).replaceAll('.', ',');

  InputDecoration _deco(String hint, IconData icon) => InputDecoration(
        labelText: hint,
        prefixIcon: Icon(icon, color: NsColors.pink),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFF3D2E3), width: 2)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: NsColors.pink, width: 2)),
      );
}
