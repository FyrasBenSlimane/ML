import 'package:flutter/material.dart';

import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/day_header.dart';
import 'package:neuroscan/widgets/flat.dart';

import 'mass_glyph.dart';
import 'pinky_explain.dart';
import 'richa_reader.dart';
import 'ryma_i18n.dart';
import 'ryma_model.dart';
import 'ryma_session.dart';
import 'ryma_state.dart';

/// RYMA'S PART — doctor panel « Pinky Promise · biopsie ou suivi ? » (flat 2D style of the doctor space).
/// Age, shape, margin → fair traffic light, estimated risk (doctor only), safety dial, exact SHAP,
/// counterfactual, 3 similar real cases, agreement with the radiologist's BI-RADS. The doctor decides.
class PinkyDoctorPanel extends StatefulWidget {
  const PinkyDoctorPanel({super.key, required this.wide});
  final bool wide;

  @override
  State<PinkyDoctorPanel> createState() => _PinkyDoctorPanelState();
}

const _green = Color(0xFF2F966E), _orange = Color(0xFFDE8028), _red = Color(0xFFD9407A);
const _zoneColor = {PinkyZone.green: _green, PinkyZone.orange: _orange, PinkyZone.red: _red};
const _zoneKey = {PinkyZone.green: 'zGreen', PinkyZone.orange: 'zOrange', PinkyZone.red: 'zRed'};
const _alphas = [0.02, 0.05, 0.10, 0.15];

String _pct(double x) => '${(100 * x).round()} %';

class _PinkyDoctorPanelState extends State<PinkyDoctorPanel> {
  int _age = 55;
  bool _ageUnknown = false;
  int? _shape = 4, _margin = 4, _density, _birads;
  int? _demo;
  bool _revealed = false;
  int _dial = 0;

  void _loadDemo(int i) {
    final c = PinkyModel.demoCases[i];
    final (birads, _) = PinkyModel.demoTruth[i];
    setState(() {
      _demo = i;
      _revealed = false;
      _ageUnknown = c.age == null;
      _age = c.age ?? _age;
      _shape = c.shape;
      _margin = c.margin;
      _birads = birads;
    });
  }

  void _edit(VoidCallback f) => setState(() {
        f();
        _demo = null; // a hand-edited case is no longer a real test case
      });

  @override
  Widget build(BuildContext context) {
    final c = PinkyCase(age: _ageUnknown ? null : _age, shape: _shape, margin: _margin);
    final p = PinkyModel.predict(c);
    final green = PinkyModel.dialThreshold(_alphas[_dial], c.age);
    final zone = PinkyModel.zone(p, age: c.age, greenBelow: green);
    final pad = widget.wide ? 32.0 : 16.0;
    final inputs = _inputs(context);
    final results = _results(context, c, p, green, zone);
    return SingleChildScrollView(
      padding: EdgeInsets.all(pad),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('docTitle'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: NsColors.ink)),
        const SizedBox(height: 4),
        Text(context.tr('docSub'), style: const TextStyle(color: NsColors.sub)),
        const SizedBox(height: 18),
        widget.wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 5, child: inputs),
                const SizedBox(width: 20),
                Expanded(flex: 6, child: results),
              ])
            : Column(children: [inputs, const SizedBox(height: 16), results]),
        const SizedBox(height: 16),
        _modelCard(context),
      ]),
    );
  }

  // ---------------------------------------------------------------- inputs
  Widget _inputs(BuildContext context) {
    Widget label(String k, [String? extra]) => Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 8),
          child: Text.rich(TextSpan(children: [
            TextSpan(text: context.tr(k), style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
            if (extra != null) TextSpan(text: '  $extra', style: const TextStyle(fontSize: 12, color: NsColors.sub)),
          ])),
        );
    return Card2D(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('demoCases'), style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, children: [
          for (var i = 0; i < PinkyModel.demoCases.length; i++)
            Chip2D(label: 'P-${(i + 1).toString().padLeft(2, '0')}', selected: _demo == i, height: 32, color: kPrune, onTap: () => _loadDemo(i)),
        ]),
        label('age', _ageUnknown ? context.tr('unknown') : '$_age ${context.tr('years')}'),
        Row(children: [
          Expanded(
            child: Slider(
              value: _age.toDouble(),
              min: 18,
              max: 96,
              divisions: 78,
              activeColor: NsColors.pink,
              label: '$_age',
              onChanged: _ageUnknown ? null : (v) => _edit(() => _age = v.round()),
            ),
          ),
          Chip2D(label: context.tr('unknown'), selected: _ageUnknown, height: 32, onTap: () => _edit(() => _ageUnknown = !_ageUnknown)),
        ]),
        label('shape'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in [1, 2, 3, 4, null])
            _GlyphChip(
              glyph: MassGlyph(shape: s, margin: s == null ? null : 1, size: 34),
              text: s == null ? context.tr('unknown') : context.tr('shape$s'),
              selected: _shape == s,
              onTap: () => _edit(() => _shape = s),
            ),
        ]),
        label('margin'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in [1, 2, 3, 4, 5, null])
            _GlyphChip(
              glyph: MassGlyph(shape: m == null ? null : 1, margin: m, size: 34),
              text: m == null ? context.tr('unknown') : context.tr('margin$m'),
              selected: _margin == m,
              onTap: () => _edit(() => _margin = m),
            ),
        ]),
        label('density', context.tr('densityNote')),
        Wrap(spacing: 6, children: [
          for (final d in [1, 2, 3, 4])
            Chip2D(label: context.tr('density$d'), selected: _density == d, height: 32, color: NsColors.sub,
                onTap: () => setState(() => _density = _density == d ? null : d)),
        ]),
        label('birads'),
        Wrap(spacing: 6, children: [
          for (final b in [null, 2, 3, 4, 5])
            Chip2D(label: b == null ? '—' : '$b', selected: _birads == b, height: 32, color: kPrune, onTap: () => _edit(() => _birads = b)),
        ]),
      ]),
    );
  }

  // ---------------------------------------------------------------- results
  Widget _results(BuildContext context, PinkyCase c, double p, double green, PinkyZone zone) {
    final zc = _zoneColor[zone]!;
    return Column(children: [
      Card2D(
        border: zc,
        color: Color.lerp(Colors.white, zc, 0.05)!,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr('verdict'), style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
          const SizedBox(height: 10),
          Row(children: [
            for (final z in PinkyZone.values)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: Dot2D(color: z == zone ? _zoneColor[z]! : _zoneColor[z]!.withValues(alpha: 0.18), size: 26),
              ),
            const SizedBox(width: 8),
            Expanded(child: Text(context.tr(_zoneKey[zone]!), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: zc))),
          ]),
          const SizedBox(height: 14),
          Text('${context.tr('risk')} : ${_pct(p)}', style: const TextStyle(fontWeight: FontWeight.w700, color: NsColors.ink)),
          const SizedBox(height: 8),
          _RiskBar(p: p, green: green, red: PinkyModel.tHigh),
          const SizedBox(height: 4),
          Wrap(spacing: 14, children: [
            Text('▏${context.tr('greenLine')} ${_pct(green)}', style: const TextStyle(fontSize: 12, color: _green)),
            Text('▏${context.tr('redLine')} ${_pct(PinkyModel.tHigh)}', style: const TextStyle(fontSize: 12, color: _red)),
          ]),
          const SizedBox(height: 14),
          Text(context.tr('dial'), style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, children: [
            for (var i = 0; i < _alphas.length; i++)
              Chip2D(label: '${(_alphas[i] * 100).round()} %', selected: _dial == i, height: 32, color: _green, onTap: () => setState(() => _dial = i)),
          ]),
          Text(context.tr('dialHint'), style: const TextStyle(fontSize: 12, color: NsColors.sub)),
        ]),
      ),
      const SizedBox(height: 14),
      PinkyExplanation(c: c),
      const SizedBox(height: 14),
      _agreementCard(context, zone),
    ]);
  }

  Widget _agreementCard(BuildContext context, PinkyZone zone) {
    final truth = _demo == null ? null : PinkyModel.demoTruth[_demo!].$2;
    return Card2D(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('agreement'), style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
        const SizedBox(height: 8),
        if (_birads == null)
          Text(context.tr('noBirads'), style: const TextStyle(color: NsColors.sub))
        else ...[
          Text('${context.tr(_birads! >= 4 ? 'radBiopsy' : 'radFollow')} (BI-RADS $_birads) · Pinky Promise : ${context.tr(_zoneKey[zone]!)}',
              style: const TextStyle(color: NsColors.ink)),
          const SizedBox(height: 6),
          Builder(builder: (context) {
            final agree = (_birads! >= 4) == (zone != PinkyZone.green);
            return Text(agree ? '✔ ${context.tr('agree')}' : '⚑ ${context.tr('disagree')}',
                style: TextStyle(fontWeight: FontWeight.w800, color: agree ? _green : _orange));
          }),
          if (_birads == 4)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('🌫️ ${context.tr('greyZone')}', style: const TextStyle(fontSize: 12.5, color: NsColors.sub)),
            ),
        ],
        if (truth != null) ...[
          const Divider(color: kLine, height: 24),
          Row(children: [
            Text(context.tr('truth'), style: const TextStyle(fontWeight: FontWeight.w700, color: NsColors.ink)),
            const Spacer(),
            _revealed
                ? Text(context.tr(truth ? 'malignant' : 'benign'),
                    style: TextStyle(fontWeight: FontWeight.w900, color: truth ? _red : _green))
                : Button2D(height: 36, outlined: true, color: kPrune, onTap: () => setState(() => _revealed = true), child: Text(context.tr('reveal'))),
          ]),
        ],
      ]),
    );
  }

  Widget _modelCard(BuildContext context) {
    final m = PinkyModel.metrics;
    String f3(String k) => (m[k] ?? 0).toStringAsFixed(3);
    return Card2D(
      color: const Color(0xFFFBF7FA),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('modelCard'), style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
        const SizedBox(height: 6),
        Text(
            'UCI Mammographic Mass · 10 → 5 → 1 (Taguchi L9) · AUC test ${f3('auc_test')} · '
            '${(m['cancers_in_green_test'] ?? 0).round()}/${(m['n_cancers_test'] ?? 0).round()} · '
            '${(m['spared_per_100_test'] ?? 0).round()}/100 · CV AUC ${f3('auc_cv_network')} '
            '(LR ${f3('auc_cv_logistic')}, BI-RADS ${f3('auc_cv_radiologists')})',
            style: const TextStyle(fontSize: 12.5, color: NsColors.sub, height: 1.4)),
        const SizedBox(height: 6),
        Text('🩺 ${context.tr('decides')}', style: const TextStyle(fontWeight: FontWeight.w700, color: NsColors.ink)),
      ]),
    );
  }
}

/// A selectable chip showing the little mass drawing and its name.
class _GlyphChip extends StatelessWidget {
  const _GlyphChip({required this.glyph, required this.text, required this.selected, required this.onTap});
  final Widget glyph;
  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      label: text,
      excludeSemantics: true,
      child: Material(
        color: selected ? const Color(0xFFFFEEF5) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: selected ? NsColors.pink : kLine, width: selected ? 2 : 1)),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 10, 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              glyph,
              const SizedBox(width: 6),
              Text(text, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: selected ? NsColors.pink : NsColors.ink)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Risk bar with the green line (her age group) and the red line.
class _RiskBar extends StatelessWidget {
  const _RiskBar({required this.p, required this.green, required this.red});
  final double p, green, red;

  @override
  Widget build(BuildContext context) => SizedBox(height: 22, width: double.infinity, child: CustomPaint(painter: _RiskPainter(p, green, red)));
}

class _RiskPainter extends CustomPainter {
  _RiskPainter(this.p, this.green, this.red);
  final double p, green, red;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final track = RRect.fromRectAndRadius(Rect.fromLTWH(0, y - 6, size.width, 12), const Radius.circular(6));
    canvas.drawRRect(track, Paint()..color = const Color(0xFFF1E6EC));
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(0, y - 6, size.width * p, 12), const Radius.circular(6)),
        Paint()..color = p < green ? _green : (p > red ? _red : _orange));
    for (final (t, c) in [(green, _green), (red, _red)]) {
      canvas.drawRect(Rect.fromLTWH(size.width * t - 1, 0, 2, size.height), Paint()..color = c);
    }
    canvas.drawCircle(Offset(size.width * p, y), 7, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(size.width * p, y), 7,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = kPrune);
  }

  @override
  bool shouldRepaint(covariant _RiskPainter old) => old.p != p || old.green != green || old.red != red;
}

/// Log out of the doctor space (Fulla: the team's session switch; sandbox: back to the landing).
class PinkyLogoutButton extends StatelessWidget {
  const PinkyLogoutButton({super.key, this.compact = false});

  /// Icon only (phones).
  final bool compact;

  @override
  Widget build(BuildContext context) => compact
      ? IconButton(
          tooltip: context.tr('logout'),
          onPressed: () => RymaHost.logout(context),
          icon: const Icon(Icons.logout_rounded, color: kPrune),
        )
      : TextButton.icon(
        style: TextButton.styleFrom(foregroundColor: kPrune),
        onPressed: () => RymaHost.logout(context),
        icon: const Icon(Icons.logout_rounded, size: 20),
        label: Text(context.tr('logout')),
      );
}

/// Ryma's tab in Fulla's doctor space (doctor_screen.dart menu « Pinky Promise »): Richa's reading room button,
/// the language pills and the panel. [logout] adds a log-out button (the sandbox page; Fulla has its own).
class PinkyDoctorSpace extends StatelessWidget {
  const PinkyDoctorSpace({super.key, required this.wide, this.logout = false});
  final bool wide;
  final bool logout;

  @override
  Widget build(BuildContext context) {
    return RymaLocalized(
      builder: (context) => Column(children: [
        // Richa's reading room (mammograms sent by patients) + language pills
        Padding(
          padding: const EdgeInsetsDirectional.only(top: 10, start: 16, end: 16),
          child: Row(children: [
            Flexible(
                child: ListenableBuilder(
                  listenable: PinkyPromiseStore.instance,
                  builder: (context, _) {
                    final waiting = PinkyPromiseStore.instance.mammograms.where((m) => m.decision == null).length;
                    return FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: kPrune),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RichaReaderPage())),
                      icon: const Text('🧚'),
                      label: Text('${context.tr('readingRoom')}${waiting > 0 ? ' · $waiting' : ''}', overflow: TextOverflow.ellipsis),
                    );
                  },
                )),
                const Spacer(),
                const LangSwitcher(dark: true),
                if (logout) ...[const SizedBox(width: 8), const PinkyLogoutButton()],
              ]),
            ),
            Expanded(child: PinkyDoctorPanel(wide: wide)),
          ]),
    );
  }
}

/// Sandbox page: Ryma's doctor tab under the doctor space's day header, with a log-out button.
class PinkyDoctorPage extends StatelessWidget {
  const PinkyDoctorPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kPage,
      body: RymaLocalized(
        builder: (context) => LayoutBuilder(
          builder: (context, box) => Column(children: [
            DayHeader(
              who: 'Docteur',
              height: 120,
              scene: DayScene.hopital,
              leading: IconButton(
                tooltip: context.tr('back'),
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_rounded, color: NsColors.ink),
              ),
            ),
            Expanded(child: PinkyDoctorSpace(wide: box.maxWidth > 900, logout: true)),
          ]),
        ),
      ),
    );
  }
}
