import 'package:flutter/material.dart';

import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/flat.dart';

import 'mass_glyph.dart';
import 'ryma_i18n.dart';
import 'ryma_model.dart';

/// RYMA'S PART — Pinky Promise explains one case (doctor side, flat 2D style): exact SHAP, the single changes that
/// would flip the colour (counterfactuals), and the 3 closest real cases. Shared by the doctor panel and Richa's
/// reading room, so both always show the same explanation for the same words.
class PinkyExplanation extends StatelessWidget {
  const PinkyExplanation({super.key, required this.c, this.wide = false});
  final PinkyCase c;

  /// SHAP on the left, what-if + similar cases on the right.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final why = _why(context);
    final rest = Column(children: [_whatIf(context), const SizedBox(height: 14), _similar(context)]);
    return wide
        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: why),
            const SizedBox(width: 16),
            Expanded(child: rest),
          ])
        : Column(children: [why, const SizedBox(height: 14), rest]);
  }

  Widget _why(BuildContext context) {
    final (base, phi) = PinkyModel.shap(c);
    return Card2D(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('why'), style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
        Text('${context.tr('whyHint')} : ${_pct(base)}', style: const TextStyle(fontSize: 12.5, color: NsColors.sub)),
        const SizedBox(height: 10),
        for (var f = 0; f < 3; f++)
          _ShapRow(label: '${context.tr(_feat[f])} · ${pinkyValue(context, f, [c.age, c.shape, c.margin][f])}', phi: phi[f]),
        const Divider(color: kLine),
        Text('= ${_pct(PinkyModel.predict(c))}', style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
      ]),
    );
  }

  Widget _whatIf(BuildContext context) {
    final cfs = PinkyModel.counterfactuals(c);
    return Card2D(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('whatIf'), style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
        const SizedBox(height: 8),
        if (cfs.isEmpty) Text(context.tr('noChange'), style: const TextStyle(color: NsColors.sub)),
        for (final ch in cfs)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Dot2D(color: _zoneColor[ch.zone]!, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                    '${context.tr(_feat[ch.feature])} : ${pinkyValue(context, ch.feature, ch.from)} → '
                    '${pinkyValue(context, ch.feature, ch.to)}  ⇒  ${context.tr(_zoneKey[ch.zone]!)}',
                    style: const TextStyle(color: NsColors.ink)),
              ),
            ]),
          ),
      ]),
    );
  }

  Widget _similar(BuildContext context) {
    final protos = PinkyModel.prototypes(c);
    return Card2D(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('similar'), style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
        const SizedBox(height: 10),
        Row(children: [
          for (final q in protos)
            Expanded(
              child: Container(
                margin: const EdgeInsetsDirectional.only(end: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: kLine)),
                child: Column(children: [
                  MassGlyph(shape: q.shape, margin: q.margin, size: 44),
                  const SizedBox(height: 6),
                  Text('${q.age} ${context.tr('years')}', style: const TextStyle(fontWeight: FontWeight.w700, color: NsColors.ink)),
                  Text(context.tr(q.malignant ? 'malignant' : 'benign'),
                      style: TextStyle(fontWeight: FontWeight.w800, color: q.malignant ? _red : _green)),
                ]),
              ),
            ),
        ]),
      ]),
    );
  }
}

/// A feature value in words: 0 = age, 1 = shape, 2 = margin.
String pinkyValue(BuildContext context, int feature, int? v) => switch (feature) {
      0 => v == null ? context.tr('unknown') : '$v ${context.tr('years')}',
      1 => v == null ? context.tr('unknown') : context.tr('shape$v'),
      _ => v == null ? context.tr('unknown') : context.tr('margin$v'),
    };

const _green = Color(0xFF2F966E), _orange = Color(0xFFDE8028), _red = Color(0xFFD9407A), _blue = Color(0xFF5B7FD6);
const _zoneColor = {PinkyZone.green: _green, PinkyZone.orange: _orange, PinkyZone.red: _red};
const _zoneKey = {PinkyZone.green: 'zGreen', PinkyZone.orange: 'zOrange', PinkyZone.red: 'zRed'};
const _feat = ['featAge', 'featShape', 'featMargin'];

String _pct(double x) => '${(100 * x).round()} %';

/// One SHAP reason as a diverging bar (left = towards benign, right = towards cancer).
class _ShapRow extends StatelessWidget {
  const _ShapRow({required this.label, required this.phi});
  final String label;
  final double phi;

  @override
  Widget build(BuildContext context) {
    final pts = (phi * 100).round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        SizedBox(width: 170, child: Text(label, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: NsColors.ink))),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            final half = box.maxWidth / 2;
            final w = (phi.abs() / 0.25).clamp(0.0, 1.0) * half;
            return SizedBox(
              height: 16,
              child: Stack(children: [
                Positioned(left: half - 0.5, top: 0, bottom: 0, child: Container(width: 1, color: kLine)),
                Positioned(
                  left: phi >= 0 ? half : half - w,
                  top: 3,
                  bottom: 3,
                  width: w,
                  child: DecoratedBox(decoration: BoxDecoration(color: phi >= 0 ? _red : _blue, borderRadius: BorderRadius.circular(4))),
                ),
              ]),
            );
          }),
        ),
        SizedBox(
          width: 56,
          child: Text('${pts >= 0 ? '+' : ''}$pts pts', textAlign: TextAlign.end,
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: phi >= 0 ? _red : _blue)),
        ),
      ]),
    );
  }
}
