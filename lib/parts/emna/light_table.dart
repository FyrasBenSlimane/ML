import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import 'package:neuroscan/parts/emna/demo_slides.dart';
import 'package:neuroscan/parts/emna/fulla_model.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/cell.dart';
import 'package:neuroscan/widgets/fx3d.dart';

/// PARTIE EMNA — « Table lumineuse du tri » (Planète Labo, session agente).
/// L'agente glisse chaque lame dans un des 3 bacs. Pendant qu'elle tient la lame,
/// un halo montre le bac choisi par l'IA (vrai modèle, 5 mesures, deux seuils).
/// Toucher une lame = la ranger automatiquement là où l'IA la met.
class LightTable extends StatefulWidget {
  const LightTable({super.key});

  @override
  State<LightTable> createState() => _LightTableState();
}

const _bins = [
  ('Bénin · suivi normal', 'l’IA est sûre', Color(0xFF2F966E), Color(0xFFDEF4EA)),
  ('Doute · avis du médecin', 'l’IA passe la main', Color(0xFFDE8028), Color(0xFFFDECD6)),
  ('Priorité haute', 'rendez-vous rapide', Color(0xFFD9407A), Color(0xFFFFE2EE)),
];

class _LightTableState extends State<LightTable> {
  /// lame → bac choisi (null = encore sur la table)
  final Map<String, int> _placed = {};
  String? _dragging;

  double _score(List<double> v) => FullaModel.predict(v);
  int _aiBin(List<double> v) => FullaModel.triage(_score(v)).index;

  (String, List<double>, int) _slide(String id) => kDemoSlides.firstWhere((s) => s.$1 == id);

  void _drop(String id, int bin) {
    final s = _slide(id);
    final ai = _aiBin(s.$2);
    setState(() {
      _placed[id] = bin;
      _dragging = null;
    });
    HapticFeedback.lightImpact();
    if (bin != ai) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: const Color(0xFFDE8028),
        content: Text('Tu as choisi « ${_bins[bin].$1} », l’IA proposait « ${_bins[ai].$1} ». Le médecin verra les deux avis.'),
      ));
    }
    if (_placed.length == kDemoSlides.length) celebrate(context);
  }

  @override
  Widget build(BuildContext context) {
    final onTable = kDemoSlides.where((s) => !_placed.containsKey(s.$1)).toList();
    final auto = _placed.entries.where((e) => e.value != 1).length;
    final missed = _placed.entries.where((e) => e.value == 0 && _slide(e.key).$3 == 1).length;
    final dragAi = _dragging == null ? null : _aiBin(_slide(_dragging!).$2);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(children: [
            // compteurs
            Wrap(spacing: 14, runSpacing: 10, alignment: WrapAlignment.center, children: [
              _counter('${_placed.isEmpty ? 0 : auto}/${_placed.length}', 'triées seules par l’IA', const Color(0xFF2F966E)),
              _counter('$missed', 'cancer dans le bac « bénin »', const Color(0xFFD9407A)),
              Pill3D(
                height: 44,
                color: const Color(0xFFA06EF0),
                onTap: _placed.isEmpty ? null : () => setState(_placed.clear),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.refresh_rounded, size: 18), SizedBox(width: 6), Text('Recommencer')]),
              ),
            ]),
            const SizedBox(height: 18),
            // la table lumineuse
            ClayCard(
              radius: 34,
              top: const Color(0xFFFFFCFF),
              bottom: const Color(0xFFF0E8FF),
              shadow: const Color(0xFF6E46BE),
              padding: const EdgeInsets.all(22),
              child: Stack(children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(colors: [Colors.white.withOpacity(0.9), Colors.white.withOpacity(0)]),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  child: onTable.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Text('Toutes les lames sont triées 🌸', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: NsColors.ink)),
                        )
                      : Wrap(alignment: WrapAlignment.center, spacing: 22, runSpacing: 22, children: [
                          for (final s in onTable) _draggableSlide(s),
                        ]),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            const Text('Glisse une lame dans un bac · le halo montre l’avis de l’IA · touche une lame pour la ranger automatiquement',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: NsColors.sub)),
            const SizedBox(height: 18),
            // les 3 bacs
            LayoutBuilder(builder: (context, box) {
              final wide = box.maxWidth > 760;
              final bins = [for (var i = 0; i < 3; i++) _bin(i, dragAi == i)];
              return wide
                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (var i = 0; i < 3; i++) ...[if (i > 0) const SizedBox(width: 16), Expanded(child: bins[i])],
                    ])
                  : Column(children: [for (final b in bins) Padding(padding: const EdgeInsets.only(bottom: 14), child: b)]);
            }),
          ]),
        ),
      ),
    );
  }

  Widget _counter(String value, String label, Color c) => ClayCard(
        radius: 24,
        lift: false,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        bottom: Color.lerp(Colors.white, c, 0.12)!,
        shadow: c,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Orb(color: c, size: 24),
          const SizedBox(width: 10),
          Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: c)),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(color: NsColors.sub)),
        ]),
      );

  Widget _slideCard((String, List<double>, int) s, {bool lifted = false, bool showScore = false}) {
    final v = s.$2;
    double n(int i) => ((v[i] - FullaModel.minV[i]) / (FullaModel.maxV[i] - FullaModel.minV[i])).clamp(0.0, 1.0);
    final p = _score(v);
    final ai = _aiBin(v);
    return Transform.scale(
      scale: lifted ? 1.06 : 1,
      child: SizedBox(
        width: 210,
        height: 112,
        child: Stack(clipBehavior: Clip.none, children: [
          ClayCard(
            radius: 16,
            lift: !lifted,
            padding: const EdgeInsets.all(10),
            bottom: const Color(0xFFECF0FC),
            shadow: const Color(0xFF3C2878),
            child: Row(children: [
              Container(
                width: 46,
                decoration: BoxDecoration(color: const Color(0xFFFFE6F1), borderRadius: BorderRadius.circular(8)),
                alignment: Alignment.center,
                child: RotatedBox(quarterTurns: 3, child: Text(s.$1, style: const TextStyle(fontWeight: FontWeight.w900, color: NsColors.pink))),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Center(
                  child: SizedBox(
                    width: 86,
                    height: 86,
                    child: ClipOval(
                      child: CustomPaint(painter: CellPainter(s: n(0) * 0.8 + n(3) * 0.2, x: n(2) * 0.7 + n(1) * 0.3, c: n(4))),
                    ),
                  ),
                ),
              ),
            ]),
          ),
          if (showScore)
            Positioned(
              right: -6,
              top: -16,
              child: Pill3D(
                height: 32,
                color: _bins[ai].$3,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                onTap: () {},
                child: Text('IA · ${p.toStringAsFixed(2).replaceAll('.', ',')}', style: const TextStyle(fontSize: 13)),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _draggableSlide((String, List<double>, int) s) {
    return Draggable<String>(
      data: s.$1,
      onDragStarted: () => setState(() => _dragging = s.$1),
      onDraggableCanceled: (_, __) => setState(() => _dragging = null),
      onDragEnd: (_) => setState(() => _dragging = null),
      feedback: Material(color: Colors.transparent, child: _slideCard(s, lifted: true, showScore: true)),
      childWhenDragging: Opacity(opacity: 0.25, child: _slideCard(s)),
      child: GestureDetector(
        onTap: () => _drop(s.$1, _aiBin(s.$2)),
        child: MouseRegion(cursor: SystemMouseCursors.grab, child: _slideCard(s)),
      ),
    );
  }

  Widget _bin(int i, bool aiHalo) {
    final (title, sub, c, soft) = _bins[i];
    final inside = _placed.entries.where((e) => e.value == i).map((e) => e.key).toList();
    return DragTarget<String>(
      onAcceptWithDetails: (d) => _drop(d.data, i),
      builder: (context, cand, _) {
        final hover = cand.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            boxShadow: aiHalo ? [BoxShadow(color: c.withOpacity(0.65), blurRadius: 30, spreadRadius: 4)] : null,
          ),
          transform: Matrix4.translationValues(0, hover ? -6 : 0, 0),
          child: ClayCard(
            radius: 30,
            lift: false,
            bottom: soft,
            shadow: c,
            borderColor: hover || aiHalo ? c : null,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Orb(color: c, size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: c)),
                    Text(sub, style: const TextStyle(fontSize: 12, color: NsColors.sub)),
                  ]),
                ),
                if (inside.isNotEmpty) Orb(color: c, size: 38, child: Text('${inside.length}')),
              ]),
              const SizedBox(height: 12),
              Container(
                height: 70,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: insetDecoration(color: Color.lerp(soft, Colors.white, 0.3)!, radius: 20),
                child: inside.isEmpty
                    ? Center(child: Text(aiHalo ? 'l’IA la mettrait ici' : 'dépose une lame ici', style: TextStyle(color: aiHalo ? c : NsColors.sub, fontWeight: aiHalo ? FontWeight.w800 : FontWeight.w400)))
                    : SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(children: [
                        for (final id in inside)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Chip(
                              label: Text(id, style: TextStyle(fontWeight: FontWeight.w800, color: c)),
                              backgroundColor: Colors.white,
                              side: BorderSide(color: c.withOpacity(0.4)),
                            ),
                          ),
                      ]),
                      ),
              ),
              if (i == 1 && inside.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('→ envoyée dans l’espace du médecin', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFDE8028))),
                ),
            ]),
          ),
        );
      },
    );
  }
}
