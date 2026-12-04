import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:neuroscan/parts/faycal/faycal_model.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/flat.dart';

/// PARTIE FAYÇAL — « Double lecture ciblée » (espace médecin, style 2D).
/// Objectif : au moment de la mammographie de dépistage, repérer les femmes les plus à risque d'avoir
/// un cancer dans l'année (dont l'hérédité : 0, 1, 2+ parentes atteintes) pour que leurs images soient
/// relues par un 2e radiologue et qu'elles soient rappelées en priorité.
///  1) Arbre familial vivant : toucher une parente atteinte → le risque se recalcule.
///  2) Négatoscope : les mammographies du jour sont rangées (lecture simple / double lecture).
///  5) Pourquoi ? : SHAP exact de chaque conseil.
const _blue = Color(0xFF3C82D2);
const _pink = Color(0xFFE2457F);
const _green = Color(0xFF2F966E);
const _orange = Color(0xFFDE8028);

class DoubleLecturePanel extends StatefulWidget {
  const DoubleLecturePanel({super.key, required this.wide});
  final bool wide;

  @override
  State<DoubleLecturePanel> createState() => _DoubleLecturePanelState();
}

class _DoubleLecturePanelState extends State<DoubleLecturePanel> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pad = widget.wide ? 32.0 : 16.0;
    return SingleChildScrollView(
      padding: EdgeInsets.all(pad),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          const Padding(
            padding: EdgeInsets.only(right: 12),
            child: Text('Double lecture ciblée', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: NsColors.ink)),
          ),
          Chip2D(label: 'Arbre familial', selected: _tab == 0, color: _blue, onTap: () => setState(() => _tab = 0)),
          Chip2D(label: 'Négatoscope du jour', selected: _tab == 1, color: _blue, onTap: () => setState(() => _tab = 1)),
        ]),
        const SizedBox(height: 4),
        const Text('Cancer dans l’année après la mammographie · hérédité · relecture par un 2e radiologue',
            style: TextStyle(color: NsColors.sub)),
        if (!FaycalModel.trained)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFFFF4E0), borderRadius: BorderRadius.circular(10)),
            child: const Text('Modèle en attente d’entraînement (fichier BCSC « risk.txt ») : les chiffres apparaîtront après l’export du notebook.',
                style: TextStyle(color: Color(0xFF8A5300))),
          ),
        const SizedBox(height: 18),
        _tab == 0 ? _FamilyTab(wide: widget.wide) : _LightboxTab(wide: widget.wide),
      ]),
    );
  }
}

// ======================================================================= 1 · arbre familial

class _FamilyTab extends StatefulWidget {
  const _FamilyTab({required this.wide});
  final bool wide;

  @override
  State<_FamilyTab> createState() => _FamilyTabState();
}

class _FamilyTabState extends State<_FamilyTab> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  final Set<String> _sick = {};
  final Map<String, int> _p = {'agegrp': 4, 'menopaus': 1, 'density': 3, 'bmi': 1, 'agefirst': 0, 'brstproc': 0, 'lastmamm': 0, 'hrt': 0};

  static const _rel = [('mere', 'Mère', Offset(0.5, 0.12)), ('soeur1', 'Sœur', Offset(0.14, 0.5)), ('soeur2', 'Sœur', Offset(0.86, 0.5)), ('fille', 'Fille', Offset(0.5, 0.86))];
  static const _pat = Offset(0.5, 0.5);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Map<String, int> get _profile => {..._p, 'nrelbc': math.min(2, _sick.length)};

  @override
  Widget build(BuildContext context) {
    final prof = _profile;
    final p = FaycalModel.predict(prof);
    final tree = Card2D(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Touchez les parentes au 1er degré atteintes d’un cancer du sein', style: TextStyle(fontWeight: FontWeight.w700, color: NsColors.ink)),
        const SizedBox(height: 8),
        SizedBox(
          height: 360,
          child: LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth, h = box.maxHeight;
            Offset at(Offset o) => Offset(o.dx * w, o.dy * h);
            return AnimatedBuilder(
              animation: _pulse,
              builder: (context, _) => Stack(children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _TreeLines(
                      pat: at(_pat),
                      nodes: [for (final r in _rel) (at(r.$3), _sick.contains(r.$1))],
                      t: _pulse.value,
                    ),
                  ),
                ),
                for (final r in _rel)
                  _node(at(r.$3), r.$2, _sick.contains(r.$1), () => setState(() => _sick.contains(r.$1) ? _sick.remove(r.$1) : _sick.add(r.$1))),
                _node(at(_pat), 'Patiente', false, null, big: true),
              ]),
            );
          }),
        ),
        const Divider(height: 26, color: kLine),
        const Text('Profil de la patiente (dossier de mammographie)', style: TextStyle(fontWeight: FontWeight.w700, color: NsColors.ink)),
        const SizedBox(height: 10),
        Wrap(spacing: 14, runSpacing: 10, children: [
          for (final f in FaycalModel.features)
            if (f != 'nrelbc') _select(f),
        ]),
      ]),
    );
    final right = Column(children: [_riskCard(p, prof), const SizedBox(height: 16), _ShapCard(profile: prof)]);
    return widget.wide
        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 6, child: tree), const SizedBox(width: 20), Expanded(flex: 5, child: right)])
        : Column(children: [tree, const SizedBox(height: 16), right]);
  }

  Widget _node(Offset c, String label, bool sick, VoidCallback? onTap, {bool big = false}) {
    final r = big ? 46.0 : 36.0;
    final ring = big ? const Color(0xFF8A5BC9) : (sick ? _pink : kLine);
    return Positioned(
      left: c.dx - 70,
      top: c.dy - r,
      width: 140,
      child: GestureDetector(
        onTap: onTap,
        child: MouseRegion(
          cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
          child: Column(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: r * 2,
              height: r * 2,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: big ? const Color(0xFFEFE6FA) : (sick ? const Color(0xFFFFD3E4) : Colors.white),
                border: Border.all(color: ring, width: sick || big ? 4 : 2),
              ),
              child: Icon(Icons.person_rounded, size: r * 1.2, color: big ? const Color(0xFF8A5BC9) : (sick ? _pink : const Color(0xFFC9B6D6))),
            ),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
            if (!big) Text(sick ? 'atteinte' : 'toucher si atteinte', style: TextStyle(fontSize: 11, color: sick ? _pink : NsColors.sub)),
          ]),
        ),
      ),
    );
  }

  Widget _select(String f) {
    final opts = FaycalModel.codeLabels[f]!;
    return SizedBox(
      width: 200,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(FaycalModel.labels[f]!, style: const TextStyle(fontSize: 12, color: NsColors.sub)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(border: Border.all(color: kLine), borderRadius: BorderRadius.circular(8)),
          child: DropdownButton<int>(
            value: _p[f],
            isExpanded: true,
            underline: const SizedBox(),
            items: [for (final e in opts.entries) DropdownMenuItem(value: e.key, child: Text(e.value, style: const TextStyle(fontSize: 14)))],
            onChanged: (v) => setState(() {
              _p[f] = v!;
              if (f == 'menopaus' && v == 0) _p['hrt'] = 0;
            }),
          ),
        ),
      ]),
    );
  }

  Widget _riskCard(double p, Map<String, int> prof) {
    final dbl = FaycalModel.doubleReading(p);
    final col = dbl ? _pink : (p >= FaycalModel.prevalence ? _orange : _green);
    final maxV = math.max(FaycalModel.tDouble * 2.2, p * 1.15);
    return Card2D(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Risque de cancer dans l’année', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: NsColors.ink)),
        const Text('modèle de Fayçal · BCSC Risk Estimation', style: TextStyle(fontSize: 12, color: NsColors.sub)),
        const SizedBox(height: 10),
        TweenAnimationBuilder<double>(
          tween: Tween(end: p),
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${(v * 100).toStringAsFixed(2).replaceAll('.', ',')} %', style: TextStyle(fontSize: 44, fontWeight: FontWeight.w800, color: col)),
            Text('× ${(v / FaycalModel.prevalence).toStringAsFixed(1).replaceAll('.', ',')} la moyenne', style: const TextStyle(color: NsColors.sub)),
            const SizedBox(height: 14),
            LayoutBuilder(builder: (context, box) {
              final w = box.maxWidth;
              double x(double q) => w * (q / maxV).clamp(0.0, 1.0);
              return SizedBox(
                height: 44,
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned(left: 0, right: 0, top: 0, child: Container(height: 14, decoration: BoxDecoration(color: const Color(0xFFF1E8F4), borderRadius: BorderRadius.circular(7)))),
                  Positioned(left: 0, top: 0, child: Container(width: x(v), height: 14, decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(7)))),
                  Positioned(left: x(FaycalModel.prevalence) - 1, top: -4, child: Container(width: 2, height: 22, color: NsColors.ink)),
                  Positioned(left: x(FaycalModel.prevalence) - 30, top: 22, child: const Text('moyenne', style: TextStyle(fontSize: 11, color: NsColors.sub))),
                  Positioned(left: x(FaycalModel.tDouble) - 1, top: -4, child: Container(width: 2, height: 22, color: _pink)),
                  Positioned(left: x(FaycalModel.tDouble) - 40, top: 22, child: const Text('seuil double lecture', style: TextStyle(fontSize: 11, color: _pink))),
                ]),
              );
            }),
          ]),
        ),
        const SizedBox(height: 6),
        Text('Parentes au 1er degré atteintes : ${FaycalModel.codeLabels['nrelbc']![prof['nrelbc']]}', style: const TextStyle(fontWeight: FontWeight.w700, color: NsColors.ink)),
        const SizedBox(height: 12),
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: dbl ? const Color(0xFFFFE4EF) : const Color(0xFFE2F4EC),
            border: Border.all(color: dbl ? _pink : _green),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(dbl ? 'Double lecture recommandée · rappel prioritaire' : 'Lecture simple',
              style: TextStyle(fontWeight: FontWeight.w800, color: dbl ? _pink : _green)),
        ),
      ]),
    );
  }
}

class _TreeLines extends CustomPainter {
  _TreeLines({required this.pat, required this.nodes, required this.t});
  final Offset pat;
  final List<(Offset, bool)> nodes;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (o, sick) in nodes) {
      canvas.drawLine(o, pat, Paint()
        ..color = sick ? _pink : kLine
        ..strokeWidth = sick ? 6 : 3
        ..strokeCap = StrokeCap.round);
      if (sick) {
        // impulsion lumineuse qui va de la parente vers la patiente
        final q = Offset.lerp(o, pat, t)!;
        canvas.drawCircle(q, 9, Paint()
          ..color = _pink.withOpacity(0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
        canvas.drawCircle(q, 5, Paint()..color = _pink);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TreeLines old) => true;
}

// ======================================================================= 5 · pourquoi (SHAP)

class _ShapCard extends StatelessWidget {
  const _ShapCard({required this.profile, this.title = 'Pourquoi ? · ce qui pèse (SHAP)'});
  final Map<String, int> profile;
  final String title;

  static final _cache = <String, (double, Map<String, double>)>{};

  @override
  Widget build(BuildContext context) {
    final key = FaycalModel.features.map((f) => profile[f]).join(',');
    final (base, phi) = _cache.putIfAbsent(key, () => FaycalModel.shap(profile));
    final p = FaycalModel.predict(profile);
    final items = phi.entries.toList()..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    final maxAbs = items.isEmpty ? 1.0 : items.map((e) => e.value.abs()).fold(0.0, (a, b) => a > b ? a : b).clamp(1e-5, 1.0);
    return Card2D(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: NsColors.ink)),
        Text('départ ${(base * 100).toStringAsFixed(2).replaceAll('.', ',')} % (femme moyenne) → ${(p * 100).toStringAsFixed(2).replaceAll('.', ',')} %',
            style: const TextStyle(fontSize: 12, color: NsColors.sub)),
        const SizedBox(height: 12),
        if (!FaycalModel.trained)
          const Text('Disponible après l’entraînement du modèle.', style: TextStyle(color: NsColors.sub))
        else
          for (final e in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                SizedBox(
                  width: 150,
                  child: Text('${FaycalModel.labels[e.key]} · ${FaycalModel.codeLabels[e.key]![profile[e.key]] ?? ''}',
                      style: const TextStyle(fontSize: 12, color: NsColors.sub), overflow: TextOverflow.ellipsis),
                ),
                Expanded(
                  child: LayoutBuilder(builder: (context, box) {
                    final half = box.maxWidth / 2;
                    final len = half * e.value.abs() / maxAbs;
                    return SizedBox(
                      height: 12,
                      child: Stack(children: [
                        Positioned(left: half - 0.5, top: 0, bottom: 0, child: Container(width: 1, color: kLine)),
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 300),
                          left: e.value >= 0 ? half : half - len,
                          top: 1,
                          bottom: 1,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            width: len,
                            decoration: BoxDecoration(color: e.value >= 0 ? _pink : _green, borderRadius: BorderRadius.circular(5)),
                          ),
                        ),
                      ]),
                    );
                  }),
                ),
                SizedBox(
                  width: 58,
                  child: Text('${e.value >= 0 ? '+' : '−'}${(e.value.abs() * 100).toStringAsFixed(2).replaceAll('.', ',')}',
                      textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: NsColors.ink)),
                ),
              ]),
            ),
        const SizedBox(height: 6),
        const Text('points de %. Rose = augmente le risque, vert = le diminue. Aide à la décision : le radiologue décide.',
            style: TextStyle(fontSize: 11, color: NsColors.sub)),
      ]),
    );
  }
}

// ======================================================================= 2 · négatoscope

class _LightboxTab extends StatefulWidget {
  const _LightboxTab({required this.wide});
  final bool wide;

  @override
  State<_LightboxTab> createState() => _LightboxTabState();
}

class _LightboxTabState extends State<_LightboxTab> with SingleTickerProviderStateMixin {
  late final AnimationController _glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);
  bool _sorted = false, _reveal = false;
  int? _sel;
  late final List<(Map<String, int>, bool)> _day = FaycalModel.demoDay;
  late final List<double> _p = [for (final d in _day) FaycalModel.predict(d.$1)];

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_day.isEmpty) {
      return const Card2D(child: Text('Les mammographies du jour (vrais profils du jeu de validation) apparaîtront après l’entraînement.', style: TextStyle(color: NsColors.sub)));
    }
    final nDbl = [for (var i = 0; i < _day.length; i++) if (FaycalModel.doubleReading(_p[i])) i].length;
    final cancers = _day.where((d) => d.$2).length;
    final caught = [for (var i = 0; i < _day.length; i++) if (_day[i].$2 && FaycalModel.doubleReading(_p[i])) i].length;
    final board = Card2D(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Button2D(
            color: _blue,
            height: 42,
            onTap: () => setState(() => _sorted = !_sorted),
            child: Text(_sorted ? 'Remettre sur le négatoscope' : 'Trier avec l’IA', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
          Button2D(
            color: const Color(0xFF8A5BC9),
            outlined: !_reveal,
            height: 42,
            onTap: () => setState(() => _reveal = !_reveal),
            child: Text(_reveal ? 'Cacher les vrais résultats' : 'Révéler le résultat à 1 an',
                style: TextStyle(color: _reveal ? Colors.white : const Color(0xFF8A5BC9), fontWeight: FontWeight.w700)),
          ),
          Text('${_day.length} mammographies · double lecture : $nDbl', style: const TextStyle(fontWeight: FontWeight.w700, color: NsColors.ink)),
          if (_reveal) Text(' · cancers à 1 an captés en double lecture : $caught / $cancers', style: const TextStyle(fontWeight: FontWeight.w700, color: _pink)),
        ]),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, box) => _films(box.maxWidth)),
      ]),
    );
    final side = _sel == null
        ? const Card2D(child: Text('Touchez un cliché pour voir pourquoi l’IA le classe ainsi.', style: TextStyle(color: NsColors.sub)))
        : _ShapCard(profile: _day[_sel!].$1, title: 'Cliché n° ${_sel! + 1} · pourquoi ? (SHAP)');
    return widget.wide
        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 7, child: board), const SizedBox(width: 20), Expanded(flex: 4, child: side)])
        : Column(children: [board, const SizedBox(height: 16), side]);
  }

  Widget _films(double w) {
    const fw = 92.0, fh = 150.0, gap = 12.0;
    final colW = (w - 16) / 2;
    final perRowAll = math.max(1, ((w - 24) / (fw + gap)).floor());
    final perRowCol = math.max(1, ((colW - 24) / (fw + gap)).floor());
    final idxDbl = [for (var i = 0; i < _day.length; i++) if (FaycalModel.doubleReading(_p[i])) i];
    final idxSim = [for (var i = 0; i < _day.length; i++) if (!FaycalModel.doubleReading(_p[i])) i];
    final rowsAll = (_day.length / perRowAll).ceil();
    final rowsCol = math.max((idxDbl.length / perRowCol).ceil(), (idxSim.length / perRowCol).ceil());
    final height = _sorted ? 40 + rowsCol * (fh + gap) + 12 : 30 + rowsAll * (fh + gap) + 12;

    Offset posOf(int i) {
      if (!_sorted) return Offset(12 + (i % perRowAll) * (fw + gap), 30 + (i ~/ perRowAll) * (fh + gap));
      final dbl = idxDbl.contains(i);
      final k = dbl ? idxDbl.indexOf(i) : idxSim.indexOf(i);
      return Offset((dbl ? colW + 16 : 0) + 12 + (k % perRowCol) * (fw + gap), 40 + (k ~/ perRowCol) * (fh + gap));
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      height: height,
      child: Stack(children: [
        // fond : négatoscope (non trié) ou deux colonnes (trié)
        if (!_sorted)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(color: const Color(0xFF1E1A2B), borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              child: const Text('Négatoscope · mammographies du jour', style: TextStyle(color: Color(0xFFE7DDF5), fontWeight: FontWeight.w700)),
            ),
          )
        else ...[
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: colW,
            child: Container(
              decoration: BoxDecoration(border: Border.all(color: kLine), borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.all(10),
              child: const Text('Lecture simple', style: TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: colW,
            child: Container(
              decoration: BoxDecoration(color: const Color(0xFFFFF3F8), border: Border.all(color: _pink), borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.all(10),
              child: const Text('Double lecture · 2e radiologue', style: TextStyle(fontWeight: FontWeight.w800, color: _pink)),
            ),
          ),
        ],
        for (var i = 0; i < _day.length; i++)
          AnimatedPositioned(
            duration: Duration(milliseconds: 600 + 60 * i),
            curve: Curves.easeInOutCubic,
            left: posOf(i).dx,
            top: posOf(i).dy,
            width: fw,
            height: fh,
            child: GestureDetector(
              onTap: () => setState(() => _sel = i),
              child: MouseRegion(cursor: SystemMouseCursors.click, child: _film(i, fw, fh)),
            ),
          ),
      ]),
    );
  }

  Widget _film(int i, double fw, double fh) {
    final dbl = FaycalModel.doubleReading(_p[i]);
    final truth = _day[i].$2;
    return AnimatedBuilder(
      animation: _glow,
      builder: (context, _) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: _sel == i ? _blue : (dbl ? Color.lerp(const Color(0xFFFFB3D0), _pink, _glow.value)! : Colors.transparent),
            width: _sel == i ? 3 : 2.5,
          ),
        ),
        child: Column(children: [
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
              child: CustomPaint(size: Size(fw, fh - 26), painter: _MammoPainter(seed: i * 7 + 3, density: _day[i].$1['density'] ?? 2)),
            ),
          ),
          Container(
            height: 22,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: dbl ? _pink : _green, borderRadius: const BorderRadius.vertical(bottom: Radius.circular(6))),
            child: Text('${(_p[i] * 100).toStringAsFixed(2).replaceAll('.', ',')} %', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
          if (_reveal)
            Container(
              margin: const EdgeInsets.only(top: 2),
              child: Text(truth ? 'cancer à 1 an' : 'pas de cancer', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: truth ? _pink : NsColors.sub)),
            ),
        ]),
      ),
    );
  }
}

/// Mammographie stylisée : plus la densité est élevée, plus le tissu est blanc et dense.
class _MammoPainter extends CustomPainter {
  _MammoPainter({required this.seed, required this.density});
  final int seed, density;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF14121C));
    final r = math.Random(seed);
    final path = Path()..moveTo(0, h * 0.04);
    for (var i = 0; i <= 24; i++) {
      final a = -math.pi / 2 + math.pi * i / 24;
      path.lineTo(w * (0.66 + 0.06 * r.nextDouble()) * math.cos(a), h * 0.5 + h * 0.46 * math.sin(a));
    }
    path
      ..lineTo(0, h * 0.96)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFF5E5A68));
    canvas.save();
    canvas.clipPath(path);
    final n = 20 + density * 22;
    for (var i = 0; i < n; i++) {
      final x = w * 0.55 * r.nextDouble(), y = h * (0.12 + 0.76 * r.nextDouble());
      final rr = 2.0 + 5 * r.nextDouble();
      canvas.drawCircle(Offset(x, y), rr, Paint()
        ..color = Colors.white.withOpacity(0.08 + 0.1 * density * r.nextDouble())
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MammoPainter old) => old.seed != seed || old.density != density;
}
