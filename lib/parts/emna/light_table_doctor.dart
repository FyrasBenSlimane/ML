import 'package:flutter/material.dart';

import 'package:neuroscan/parts/emna/demo_slides.dart';
import 'package:neuroscan/parts/emna/fulla_model.dart';
import 'package:neuroscan/store.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/cell.dart';
import 'package:neuroscan/widgets/flat.dart';
import 'package:neuroscan/widgets/fx3d.dart' show Reveal;
import 'package:neuroscan/parts/emna/lab_screen.dart';

/// PARTIE EMNA — « La table lumineuse » (espace médecin, style 2D).
/// * Les prélèvements arrivent comme des lames de verre sur une table qui s'éclaire.
/// * Le médecin les fait glisser dans 3 bacs : biopsie évitée, biopsie nécessaire, à discuter.
///   Pendant qu'il tient une lame, l'IA (vrai modèle, 5 mesures) montre en halo le bac qu'elle aurait choisi.
class DoctorLightTable extends StatefulWidget {
  const DoctorLightTable({super.key, required this.wide, this.initialUid});
  /// patiente à montrer d'abord (ex. celle dont on vient de préparer la lame)
  final String? initialUid;
  final bool wide;

  @override
  State<DoctorLightTable> createState() => _DoctorLightTableState();
}

/// Ordre des bacs = ordre de l'énumération Triage (benin, doute, prioritaire).
const _bins = [
  ('Biopsie évitée', 'tumeur bénigne, suivi simple', Color(0xFF2F966E)),
  ('À discuter', 'cas limite, avis collégial', Color(0xFFDE8028)),
  ('Biopsie nécessaire', 'suspect, prise en charge rapide', Color(0xFFD9407A)),
];

class _Slide {
  const _Slide(this.id, this.values, this.label, {this.uid});
  final String id; // code de la lame, ex. FUL-2HMF-1
  final List<double> values;
  final String label; // ex. « sein gauche · 03/12/2026 » ou « exemple »
  final String? uid; // patiente (null = lame d'exemple)
}

class _DoctorLightTableState extends State<DoctorLightTable> with SingleTickerProviderStateMixin {
  /// tri des lames d'exemple (les vraies lames gardent leur tri dans la fiche de la patiente)
  final Map<String, int> _demoPlaced = {};
  String? _dragging;
  /// patiente choisie (null = lames d'exemple du jeu de test)
  late String? _patient = widget.initialUid;
  late bool _picked = widget.initialUid != null;
  late final AnimationController _light = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..forward();

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  List<PatientRecord> get _withSlides => [for (final p in FullaStore.instance.patients) if (p.samples.isNotEmpty) p];

  /// Les lames de la patiente choisie, ou les lames d'exemple (vraies lames du jeu de test WDBC).
  List<_Slide> get _slides {
    final p = _patient == null ? null : FullaStore.instance.byUid(_patient!);
    if (p != null) return [for (final x in p.samples) _Slide(x.code, x.measures, '${x.sideLabel} · ${x.date}', uid: p.uid)];
    return [for (final s in kDemoSlides) _Slide(s.$1, s.$2, 'exemple')];
  }

  /// tri actuel : depuis la fiche (vraies lames) ou la mémoire locale (exemples)
  Map<String, int> get _placed {
    final p = _patient == null ? null : FullaStore.instance.byUid(_patient!);
    if (p == null) return _demoPlaced;
    return {for (final x in p.samples) if (x.bin != null) x.code: x.bin!};
  }

  void _clear() {
    final p = _patient == null ? null : FullaStore.instance.byUid(_patient!);
    if (p == null) {
      setState(_demoPlaced.clear);
    } else {
      for (final x in p.samples) {
        FullaStore.instance.setSampleBin(p.uid, x.code, null);
      }
    }
  }

  /// Ouvre le labo 3D avec les vraies valeurs de la lame.
  void _openLab(_Slide s) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text('Lame ${s.id} · ${s.label}'), backgroundColor: Colors.white, foregroundColor: NsColors.ink, elevation: 0),
        body: LabScreen(learnOnly: true, initial: s.values),
      ),
    ));
  }

  int _ai(_Slide s) => FullaModel.triage(FullaModel.predict(s.values)).index;

  void _drop(_Slide s, int bin) {
    final ai = _ai(s);
    setState(() {
      if (s.uid == null) {
        _demoPlaced[s.id] = bin;
      } else {
        FullaStore.instance.setSampleBin(s.uid!, s.id, bin); // enregistré dans la fiche (base XAMPP)
      }
      _dragging = null;
    });
    if (bin != ai) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: const Color(0xFFDE8028),
        content: Text('${s.id} : vous avez choisi « ${_bins[bin].$1} », l’IA proposait « ${_bins[ai].$1} ».'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: FullaStore.instance,
      builder: (context, _) {
        // première ouverture : on choisit la 1re patiente qui a des lames
        if (!_picked && _withSlides.isNotEmpty) {
          _patient = _withSlides.first.uid;
          _picked = true;
        }
        final slides = _slides;
        final onTable = slides.where((s) => !_placed.containsKey(s.id)).toList();
        final agree = _placed.entries.where((e) {
          final s = slides.where((x) => x.id == e.key);
          return s.isNotEmpty && _ai(s.first) == e.value;
        }).length;
        final dragAi = _dragging == null ? null : _ai(slides.firstWhere((s) => s.id == _dragging, orElse: () => slides.first));

        return SingleChildScrollView(
          padding: EdgeInsets.all(widget.wide ? 32 : 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('La table lumineuse', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: NsColors.ink)),
                  Text('Les lames de chaque patiente · glissez-les dans un bac · le halo montre le choix de l’IA · partie d’Emna', style: TextStyle(fontSize: 14, color: NsColors.sub)),
                ]),
              ),
              Text('${_placed.length}/${slides.length} triées · $agree accords avec l’IA', style: const TextStyle(fontWeight: FontWeight.w700, color: NsColors.sub)),
              const SizedBox(width: 12),
              Button2D(outlined: true, height: 40, onTap: _placed.isEmpty ? null : _clear, child: const Text('Recommencer')),
            ]),
            const SizedBox(height: 14),
            // choix de la patiente : ses lames à elle
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              const Text('Lames de :', style: TextStyle(fontWeight: FontWeight.w700, color: NsColors.ink)),
              for (final p in _withSlides)
                Chip2D(
                  label: '${p.label} · ${p.samples.length} lame${p.samples.length > 1 ? 's' : ''}',
                  selected: _patient == p.uid,
                  onTap: () => setState(() {
                    _patient = p.uid;
                    _picked = true;
                  }),
                ),
              Chip2D(
                label: 'Exemples (jeu de test)',
                selected: _patient == null,
                color: const Color(0xFF8A5BC9),
                onTap: () => setState(() {
                  _patient = null;
                  _picked = true;
                }),
              ),
            ]),
            if (_withSlides.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('Aucune patiente n’a encore de lame : ajoutez-en depuis sa fiche (« Cas reçus »).', style: TextStyle(fontSize: 12, color: NsColors.sub)),
              ),
            const SizedBox(height: 18),
            // la table qui s'éclaire
            AnimatedBuilder(
              animation: _light,
              builder: (_, child) => Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: kLine),
                  gradient: RadialGradient(
                    radius: 1.2,
                    colors: [
                      Color.lerp(const Color(0xFFE9E4EE), const Color(0xFFFFFDF4), Curves.easeOut.transform(_light.value))!,
                      Color.lerp(const Color(0xFFDCD4E4), const Color(0xFFF4EEFB), Curves.easeOut.transform(_light.value))!,
                    ],
                  ),
                ),
                child: child,
              ),
              child: onTable.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 30),
                      child: Text('Toutes les lames sont triées', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: NsColors.ink)),
                    )
                  : Wrap(alignment: WrapAlignment.center, spacing: 20, runSpacing: 20, children: [
                      for (var i = 0; i < onTable.length; i++) Reveal(delay: 150 + 120 * i, child: _draggable(onTable[i])),
                    ]),
            ),
            const SizedBox(height: 20),
            LayoutBuilder(builder: (context, box) {
              final bins = [for (var i = 0; i < 3; i++) _bin(i, dragAi == i, slides)];
              return box.maxWidth > 760
                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (var i = 0; i < 3; i++) ...[if (i > 0) const SizedBox(width: 16), Expanded(child: bins[i])],
                    ])
                  : Column(children: [for (final b in bins) Padding(padding: const EdgeInsets.only(bottom: 12), child: b)]);
            }),
          ]),
        );
      },
    );
  }

  /// Une lame de verre (2D) avec la cellule dessinée à partir des 5 mesures.
  Widget _glass(_Slide s, {bool lifted = false}) {
    final v = s.values;
    double n(int i) => ((v[i] - FullaModel.minV[i]) / (FullaModel.maxV[i] - FullaModel.minV[i])).clamp(0.0, 1.0);
    return Container(
      width: 220,
      height: 110,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(lifted ? 1 : 0.85),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: lifted ? NsColors.pink : const Color(0xFFCFC6DC), width: lifted ? 2 : 1),
      ),
      padding: const EdgeInsets.all(8),
      child: Row(children: [
        Container(
          width: 52,
          decoration: BoxDecoration(color: const Color(0xFFFCE7F0), borderRadius: BorderRadius.circular(6)),
          alignment: Alignment.center,
          child: RotatedBox(
            quarterTurns: 3,
            child: Text(s.id, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: NsColors.pink)),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Center(
            child: SizedBox(
              width: 90,
              height: 90,
              child: ClipOval(child: CustomPaint(painter: CellPainter(s: n(0) * 0.8 + n(3) * 0.2, x: n(2) * 0.7 + n(1) * 0.3, c: n(4)))),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _draggable(_Slide s) => Draggable<String>(
        data: s.id,
        onDragStarted: () => setState(() => _dragging = s.id),
        onDragEnd: (_) => setState(() => _dragging = null),
        feedback: Material(color: Colors.transparent, child: _glass(s, lifted: true)),
        childWhenDragging: Opacity(opacity: 0.25, child: _glass(s)),
        child: MouseRegion(
          cursor: SystemMouseCursors.grab,
          child: GestureDetector(
            onTap: () => _openLab(s),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _glass(s),
              const SizedBox(height: 4),
              Text(s.label, style: const TextStyle(fontSize: 11, color: NsColors.sub)),
              const Text('toucher : voir la cellule', style: TextStyle(fontSize: 10, color: NsColors.pink)),
            ]),
          ),
        ),
      );

  Widget _bin(int i, bool halo, List<_Slide> slides) {
    final (title, sub, c) = _bins[i];
    final inside = _placed.entries.where((e) => e.value == i).map((e) => e.key).toList();
    return DragTarget<String>(
      onAcceptWithDetails: (d) {
        final s = slides.where((x) => x.id == d.data);
        if (s.isNotEmpty) _drop(s.first, i);
      },
      builder: (context, cand, _) {
        final hover = cand.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: halo ? c.withOpacity(0.10) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: halo || hover ? c : kLine, width: halo ? 3 : (hover ? 2 : 1)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Dot2D(color: c, size: 14),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: c))),
              if (inside.isNotEmpty) Dot2D(color: c, size: 30, child: Text('${inside.length}')),
            ]),
            Text(sub, style: const TextStyle(fontSize: 12, color: NsColors.sub)),
            const SizedBox(height: 10),
            Container(
              height: 64,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(color: const Color(0xFFF7F3F6), borderRadius: BorderRadius.circular(10)),
              child: inside.isEmpty
                  ? Center(
                      child: Text(halo ? 'l’IA la mettrait ici' : 'déposez une lame ici',
                          style: TextStyle(color: halo ? c : NsColors.sub, fontWeight: halo ? FontWeight.w800 : FontWeight.w400)),
                    )
                  : SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: [
                        for (final id in inside)
                          Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.withOpacity(0.5))),
                            child: Text(id, style: TextStyle(fontWeight: FontWeight.w700, color: c)),
                          ),
                      ]),
                    ),
            ),
          ]),
        );
      },
    );
  }
}
