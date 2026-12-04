import 'package:flutter/material.dart';

import 'package:neuroscan/parts/emna/fulla_model.dart';
import 'package:neuroscan/parts/emna/light_table_doctor.dart';
import 'package:neuroscan/parts/emna/lab_screen.dart';
import 'package:neuroscan/parts/emna/caravane_inbox.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/cell.dart';
import 'package:neuroscan/widgets/flat.dart';

/// PARTIE EMNA — page « Caravane » de l'espace médecin (style 2D, sans relief).
/// Trois onglets : cas reçus (tableau de bord + message), laboratoire (préparer la lame), lames lumineuses (trier dans les bacs).
class DoctorCaravane extends StatefulWidget {
  const DoctorCaravane({super.key, required this.wide});
  final bool wide;

  @override
  State<DoctorCaravane> createState() => _DoctorCaravaneState();
}

class _DoctorCaravaneState extends State<DoctorCaravane> {
  int _tab = 0;
  String? _labUid; // patiente choisie pour préparer une lame

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: EdgeInsets.fromLTRB(widget.wide ? 32 : 16, widget.wide ? 26 : 14, 16, 4),
        child: Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          const Padding(
            padding: EdgeInsets.only(right: 14),
            child: Text('Caravane', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: NsColors.ink)),
          ),
          Chip2D(label: 'Cas reçus', selected: _tab == 0, onTap: () => setState(() => _tab = 0)),
          Chip2D(label: 'Laboratoire · préparer', selected: _tab == 1, color: const Color(0xFF8A5BC9), onTap: () => setState(() => _tab = 1)),
          Chip2D(label: 'Lames lumineuses', selected: _tab == 2, color: const Color(0xFFDE8028), onTap: () => setState(() => _tab = 2)),
        ]),
      ),
      Expanded(
        child: switch (_tab) {
          0 => CaravaneInbox(key: const ValueKey('inbox'), wide: widget.wide, onOpenLab: (uid) => setState(() {
                _labUid = uid;
                _tab = 1;
              })),
          // labo 3D : le médecin règle la cellule et crée la lame de la patiente
          1 => LabScreen(key: ValueKey('lab3d-$_labUid'), learnOnly: true, prepare: true, forUid: _labUid, onSampleSaved: (uid) => setState(() {
                _labUid = uid;
                _tab = 2;
              })),
          // _labUid peut avoir changé dans le labo : la table ouvre sur la dernière patiente préparée
          _ => DoctorLightTable(key: ValueKey('table-$_labUid'), wide: widget.wide, initialUid: _labUid),
        },
      ),
    ]);
  }
}

/// (Non utilisé : remplacé par le labo 3D.) Laboratoire de la cellule, version médecin 2D : 5 curseurs = 5 variables WDBC du modèle.
class _DoctorCellLab extends StatefulWidget {
  const _DoctorCellLab({super.key, required this.wide});
  final bool wide;

  @override
  State<_DoctorCellLab> createState() => _DoctorCellLabState();
}

class _DoctorCellLabState extends State<_DoctorCellLab> {
  final List<double> _v = List.of(FullaModel.examples['doute']!);
  int _last = 0;

  static const _stages = ['Le noyau grossit', 'Le contour devient irrégulier', 'La texture devient granuleuse', 'Les noyaux varient en taille', 'Des creux apparaissent'];

  double _n(int i, double v) => ((v - FullaModel.minV[i]) / (FullaModel.maxV[i] - FullaModel.minV[i])).clamp(0.0, 1.0);
  static String _fmt(double v) => v.toStringAsFixed(v < 2 ? 3 : 1).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) {
    final p = FullaModel.predict(_v);
    final (title, col) = switch (FullaModel.triage(p)) {
      Triage.benin => ('Bénin · biopsie évitable', const Color(0xFF2F966E)),
      Triage.doute => ('Zone de doute · avis du médecin', const Color(0xFFDE8028)),
      Triage.prioritaire => ('Suspect · biopsie nécessaire', const Color(0xFFD9407A)),
    };
    final cell = Card2D(
      child: Column(children: [
        Microscope(s: _n(0, _v[0]) * 0.8 + _n(3, _v[3]) * 0.2, x: _n(2, _v[2]) * 0.7 + _n(1, _v[1]) * 0.3, c: _n(4, _v[4]), score: p, size: 230, flat: true),
        const SizedBox(height: 8),
        Text(_stages[_last], style: const TextStyle(color: NsColors.sub, fontWeight: FontWeight.w600)),
        const SizedBox(height: 16),
        Text(title, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: col)),
        const SizedBox(height: 8),
        Bar2D(value: p, color: col, height: 12),
        const SizedBox(height: 6),
        Text('probabilité de malignité ${(p * 100).toStringAsFixed(1)} % · seuils ${(FullaModel.tLow * 100).toStringAsFixed(1)} % et ${(FullaModel.tHigh * 100).round()} %',
            style: const TextStyle(fontSize: 12, color: NsColors.sub)),
        const SizedBox(height: 14),
        Wrap(spacing: 8, children: [
          for (final e in const [('benin', 'Ponction A'), ('doute', 'Ponction B'), ('malin', 'Ponction C')])
            Chip2D(
              label: e.$2,
              selected: false,
              color: const Color(0xFF8A5BC9),
              onTap: () => setState(() => _v.setAll(0, FullaModel.examples[e.$1]!)),
            ),
        ]),
      ]),
    );
    final sliders = Card2D(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Les 5 mesures du modèle (WDBC)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: NsColors.ink)),
        const Text('bougez un curseur : la cellule et l’avis de l’IA changent', style: TextStyle(fontSize: 12, color: NsColors.sub)),
        const SizedBox(height: 12),
        for (var i = 0; i < FullaModel.k; i++) ...[
          Row(children: [
            Expanded(child: Text('${FullaModel.labels[i]} · ${FullaModel.hints[i]}', style: const TextStyle(fontWeight: FontWeight.w700, color: NsColors.ink))),
            Text(_fmt(_v[i]), style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
          ]),
          SliderTheme(
            data: slider2D(context, const Color(0xFF8A5BC9)),
            child: Slider(
              value: _v[i].clamp(FullaModel.minV[i], FullaModel.maxV[i]),
              min: FullaModel.minV[i],
              max: FullaModel.maxV[i],
              onChanged: (x) => setState(() {
                _v[i] = x;
                _last = i;
              }),
            ),
          ),
        ],
      ]),
    );
    return SingleChildScrollView(
      padding: EdgeInsets.all(widget.wide ? 32 : 16),
      child: widget.wide
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: sliders), const SizedBox(width: 20), Expanded(child: cell)])
          : Column(children: [cell, const SizedBox(height: 16), sliders]),
    );
  }
}
