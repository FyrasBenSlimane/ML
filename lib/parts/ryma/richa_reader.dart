import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/flat.dart';

import 'doctor_panel.dart' show PinkyLogoutButton;
import 'pinky_explain.dart';
import 'richa.dart';
import 'richa_address.dart';
import 'richa_local.dart';
import 'ryma_i18n.dart';
import 'ryma_model.dart';
import 'ryma_social.dart';
import 'ryma_state.dart';

/// RYMA'S PART — doctor side « Salle de lecture de Richa » (flat 2D style of the doctor space).
/// A mammogram (sent by a patient, or a CBIS-DDSM test example) → Richa inside the app (richa_local.dart, web), or
/// her reading room ml/ryma/richa_server.py at an address the doctor typed, the cloud or this PC; with none, her
/// saved offline readings (see RichaApi.connect):
/// the finder points at the mass, Richa's eyes read its shape and margin, Grad-CAM shows where she looked.
/// The doctor can tap the right place and correct any word; Pinky Promise (the same Dart network as the panel)
/// turns the words into the traffic light; the doctor decides and the patient receives the decision gently.
class RichaApi {
  RichaApi._();

  /// Typed by the doctor in the reading room (e.g. the https://….trycloudflare.com link of start_richa_phone.bat).
  static String custom = '';

  /// Or at build time: --dart-define=RICHA_API=https://…
  static const _defined = String.fromEnvironment('RICHA_API');

  /// Richa inside the app (richa_local.dart): no address, she cannot be offline.
  static const inApp = 'in-app';

  /// Where Richa is tried, in order: the doctor's address, the build's, inside the app, the cloud, this PC.
  static List<String> get candidates => {
        for (final a in [custom, _defined, if (RichaLocal.supported) inApp, richaCloud, 'http://127.0.0.1:8766'])
          if (a.trim().isNotEmpty) a.trim().replaceAll(RegExp(r'/+$'), ''),
      }.toList();

  /// The address that answered last (null = offline).
  static String? base;

  /// Finds a reading room that answers. The cloud may be asleep: it wakes on the first call, hence the longer wait.
  static Future<String?> connect() async {
    for (final a in candidates) {
      if (a == inApp) {
        if (await RichaLocal.warmUp()) return base = a;
        continue;
      }
      try {
        final r = await http.get(Uri.parse('$a/health')).timeout(Duration(seconds: a == richaCloud ? 20 : 5));
        if (r.statusCode == 200 && r.body.contains('"ok"')) return base = a;
      } catch (_) {}
    }
    return base = null;
  }

  static Future<List<(String, Uint8List)>> samples() async {
    if (base == inApp) return [for (final (id, bytes, _) in await RichaOffline.load()) (id, bytes)];
    final r = await http.get(Uri.parse('$base/samples')).timeout(const Duration(seconds: 30));
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    return [for (final s in j['samples'] as List) (s['id'] as String, base64Decode(s['image'] as String))];
  }

  static Future<Map<String, dynamic>> read(Uint8List image, {Offset? point}) async {
    if (base == inApp) return RichaLocal.read(image, point: point);
    final r = await http
        .post(Uri.parse('$base/read'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'image': base64Encode(image), if (point != null) 'point': [point.dx, point.dy]}))
        .timeout(const Duration(seconds: 90));
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    if (r.statusCode != 200) throw Exception(j['error'] ?? 'error ${r.statusCode}');
    return j;
  }
}

/// Richa's true readings of the 6 test mammograms, saved inside the app by ml/ryma/make_richa_offline.py:
/// the reading room still works with no server at all (only these examples can be read then).
class RichaOffline {
  RichaOffline._();

  static List<(String, Uint8List, Map<String, dynamic>)>? _cache;

  static Future<List<(String, Uint8List, Map<String, dynamic>)>> load() async {
    if (_cache != null) return _cache!;
    final j = jsonDecode(await rootBundle.loadString('assets/ryma/richa_offline.json')) as Map<String, dynamic>;
    return _cache = [
      for (final s in j['samples'] as List)
        (s['id'] as String, base64Decode(s['image'] as String), (s['reading'] as Map).cast<String, dynamic>()),
    ];
  }
}

/// What the doctor is reading: a label, the picture, and the patient's mammogram if it came from one.
typedef _Source = ({String label, Uint8List bytes, PinkyMammogram? from});

const _green = Color(0xFF2F966E), _orange = Color(0xFFDE8028), _red = Color(0xFFD9407A);
const _zoneColor = {PinkyZone.green: _green, PinkyZone.orange: _orange, PinkyZone.red: _red};
const _zoneKey = {PinkyZone.green: 'zGreen', PinkyZone.orange: 'zOrange', PinkyZone.red: 'zRed'};

class RichaReaderPage extends StatefulWidget {
  const RichaReaderPage({super.key});

  @override
  State<RichaReaderPage> createState() => _RichaReaderPageState();
}

class _RichaReaderPageState extends State<RichaReaderPage> {
  bool? _online;
  List<(String, Uint8List)> _samples = [];
  List<(String, Uint8List, Map<String, dynamic>)> _offline = [];
  _Source? _src;
  Map<String, dynamic>? _res;
  Uint8List? _mammo, _crop;
  bool _busy = false;
  String? _error;
  int? _shapeFix, _marginFix;
  int _age = 55;
  bool _ageUnknown = true; // CBIS-DDSM has no age: Pinky Promise then uses its strictest green threshold

  @override
  void initState() {
    super.initState();
    _connect();
  }

  Future<void> _connect() async {
    setState(() => _online = null);
    final ok = await RichaApi.connect() != null;
    if (!mounted) return;
    var samples = <(String, Uint8List)>[];
    if (ok) {
      try {
        samples = await RichaApi.samples();
      } catch (_) {}
    }
    final offline = await RichaOffline.load();
    if (!mounted) return;
    setState(() {
      _online = ok;
      _offline = offline;
      // offline: the saved examples are the only ones Richa can "read"
      _samples = samples.isNotEmpty ? samples : [for (final (id, bytes, _) in offline) (id, bytes)];
    });
  }

  /// Online: ask the reading room. Offline: Richa's saved reading of that example (a new point needs her online).
  Future<Map<String, dynamic>> _ask(Uint8List bytes, Offset? point) async {
    if (_online == true) return RichaApi.read(bytes, point: point);
    for (final (_, b, reading) in _offline) {
      if (identical(b, bytes)) {
        if (point != null) throw Exception(context.tr('richaNeedsOnline'));
        return reading;
      }
    }
    throw Exception(context.tr('richaNeedsOnline'));
  }

  Future<void> _editAddress() async {
    final ctl = TextEditingController(text: RichaApi.custom.isNotEmpty ? RichaApi.custom : (RichaApi.base ?? ''));
    final v = await showDialog<String>(
      context: context,
      builder: (_) => RymaLocalized(
        builder: (context) => AlertDialog(
          title: Text(context.tr('richaAddress')),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.tr('richaAddressHint'), style: const TextStyle(color: NsColors.sub, fontSize: 12.5, height: 1.4)),
            const SizedBox(height: 10),
            TextField(
              controller: ctl,
              autofocus: true,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(hintText: 'https://….trycloudflare.com', border: OutlineInputBorder()),
              onSubmitted: (t) => Navigator.of(context).pop(t),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(''), child: Text(context.tr('richaAuto'))),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: kPrune),
                onPressed: () => Navigator.of(context).pop(ctl.text),
                child: const Text('OK')),
          ],
        ),
      ),
    );
    ctl.dispose();
    if (v == null) return;
    RichaApi.custom = v.trim();
    setState(() {
      _res = null;
      _src = null;
      _error = null;
    });
    _connect();
  }

  Future<void> _read(_Source src, {Offset? point}) async {
    setState(() {
      _src = src;
      _busy = true;
      _error = null;
      if (point == null) {
        _res = null;
        _shapeFix = _marginFix = null;
      }
    });
    try {
      final r = await _ask(src.bytes, point);
      if (!mounted) return;
      setState(() {
        _res = r;
        _mammo = base64Decode(r['mammogram'] as String);
        _crop = base64Decode(r['crop'] as String);
        _shapeFix = _marginFix = null; // new place → Richa's new words
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Richa's word probabilities, or the doctor's correction (a certain word).
  List<double> _dist(String key, int n, int? fix) =>
      fix != null ? [for (var i = 1; i <= n; i++) i == fix ? 1.0 : 0.0] : [for (final v in _res![key] as List) (v as num).toDouble()];

  /// The most likely word (1-based).
  static int _top(List<double> l) => l.indexOf(l.reduce((a, b) => a > b ? a : b)) + 1;

  /// Pinky Promise on Richa's words: Σ P(shape) · P(margin) · Pinky(age, shape, margin) — the soft bottleneck.
  double _pinky(List<double> ps, List<double> pm, int? age) {
    var p = 0.0;
    for (var s = 0; s < 4; s++) {
      for (var m = 0; m < 5; m++) {
        if (ps[s] * pm[m] > 1e-6) p += ps[s] * pm[m] * PinkyModel.predict(PinkyCase(age: age, shape: s + 1, margin: m + 1));
      }
    }
    return p;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kPage,
      body: RymaLocalized(
        builder: (context) => SafeArea(
          child: LayoutBuilder(builder: (context, box) {
            final wide = box.maxWidth > 1000;
            final list = _list(context);
            final main = _main(context, wide);
            return Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
                child: Row(children: [
                  IconButton(
                      tooltip: context.tr('back'),
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_rounded, color: NsColors.ink)),
                  Richa(size: box.maxWidth > 600 ? 56 : 40),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(context.tr('readingRoom'),
                        overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: box.maxWidth > 600 ? 22 : 18, fontWeight: FontWeight.w800, color: NsColors.ink)),
                  ),
                  const LangSwitcher(dark: true),
                  PinkyLogoutButton(compact: box.maxWidth < 600),
                ]),
              ),
              Expanded(
                child: wide
                    ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(width: 280, child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: list)),
                        Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(0, 16, 16, 24), child: main)),
                      ])
                    : SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(children: [list, const SizedBox(height: 12), main])),
              ),
            ]);
          }),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- the list on the left
  Widget _list(BuildContext context) {
    final store = PinkyPromiseStore.instance;
    Widget thumb(_Source s, {String? sub, int? decision}) {
      final on = identical(_src?.bytes, s.bytes);
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: on ? const Color(0xFFFFF0F7) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: on ? NsColors.pink : kLine)),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _online != null && !_busy ? () => _read(s) : null,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.memory(s.bytes, width: 44, height: 60, fit: BoxFit.cover, gaplessPlayback: true, filterQuality: FilterQuality.medium)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.label, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: NsColors.ink, fontSize: 13)),
                    if (sub != null) Text(sub, overflow: TextOverflow.ellipsis, style: const TextStyle(color: NsColors.sub, fontSize: 11.5)),
                  ]),
                ),
                if (decision != null) Text(['', '🟢', '🟠', '🔴'][decision]),
              ]),
            ),
          ),
        ),
      );
    }

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('📥 ${context.tr('received')}', style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
        const SizedBox(height: 8),
        if (store.mammograms.isEmpty) Text(context.tr('noneReceived'), style: const TextStyle(color: NsColors.sub)),
        for (final m in store.mammograms.reversed)
          thumb((label: '${context.tr('from')} ${aliasOf(context, m.fromSeed)}', bytes: m.bytes, from: m),
              sub: m.name, decision: m.decision),
        const SizedBox(height: 14),
        Text('🧪 ${context.tr('testExamples')}', style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
        const SizedBox(height: 8),
        for (final (id, bytes) in _samples) thumb((label: id, bytes: bytes, from: null), sub: 'CBIS-DDSM'),
      ]),
    );
  }

  // ---------------------------------------------------------------- the reading
  Widget _main(BuildContext context, bool wide) {
    if (_online == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(children: [
            const CircularProgressIndicator(),
            if (RichaLocal.supported) ...[
              const SizedBox(height: 14),
              Text(context.tr('richaWaking'), textAlign: TextAlign.center, style: const TextStyle(color: NsColors.sub)),
            ],
          ]),
        ),
      );
    }
    final status = _status(context);
    if (_error != null) {
      return Column(children: [status, Card2D(child: Text('⚠️ $_error', style: const TextStyle(color: _red)))]);
    }
    if (_res == null) {
      return Column(children: [
        status,
        Card2D(
          child: Column(children: [
            Richa(size: 120, talking: _busy),
            Text(context.tr(_busy ? 'reading' : 'pickOne'), style: const TextStyle(color: NsColors.ink, fontWeight: FontWeight.w700)),
            if (_busy) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
          ]),
        ),
      ]);
    }
    final r = _res!;
    final ps = _dist('p_shape', 4, _shapeFix), pm = _dist('p_margin', 5, _marginFix);
    final age = _ageUnknown ? null : _age;
    final p = _pinky(ps, pm, age);
    final zone = PinkyModel.zone(p, age: age);
    final pictures = _pictures(context, r);
    final words = _words(context, ps, pm, p, zone);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      status,
      if (_busy) const Padding(padding: EdgeInsets.only(bottom: 8), child: LinearProgressIndicator()),
      wide
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 5, child: pictures),
              const SizedBox(width: 16),
              Expanded(flex: 6, child: words),
            ])
          : Column(children: [pictures, const SizedBox(height: 12), words]),
      const SizedBox(height: 20),
      // Pinky Promise's own explanation (SHAP, what-if, similar cases) on Richa's most likely words
      Builder(builder: (context) {
        final c = PinkyCase(age: age, shape: _top(ps), margin: _top(pm));
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('🌸 ${context.tr('whyRicha')}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: NsColors.ink)),
          const SizedBox(height: 4),
          Text(context.tr('whyRichaSub').replaceAll('{words}', '${context.tr('shape${c.shape}')} · ${context.tr('margin${c.margin}')}'),
              style: const TextStyle(color: NsColors.sub, fontSize: 12.5, height: 1.4)),
          const SizedBox(height: 10),
          PinkyExplanation(c: c, wide: wide),
        ]);
      }),
      const SizedBox(height: 12),
      Card2D(
        color: const Color(0xFFFBF7FF),
        child: Text('🧚 ${context.tr('readerNote')}', style: const TextStyle(color: NsColors.sub, height: 1.4, fontSize: 12.5)),
      ),
    ]);
  }

  /// Where Richa is (cloud / this PC / the doctor's link) or "offline readings", with the address button.
  Widget _status(BuildContext context) {
    final on = _online == true;
    final where = !on
        ? context.tr('richaOffline')
        : RichaApi.base == RichaApi.inApp
            ? context.tr('richaInApp')
            : RichaApi.base == richaCloud
            ? context.tr('richaCloud')
            : RichaApi.base!.contains('127.0.0.1')
                ? context.tr('richaPc')
                : RichaApi.base!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        decoration: BoxDecoration(
            color: on ? const Color(0xFFEFF8F3) : const Color(0xFFFFF6EC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: (on ? _green : _orange).withValues(alpha: 0.4))),
        child: Row(children: [
          Dot2D(color: on ? _green : _orange, size: 12),
          const SizedBox(width: 8),
          Expanded(
              child: Text(where,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: NsColors.ink, fontSize: 13, fontWeight: FontWeight.w600))),
          if (!on) IconButton(tooltip: context.tr('retry'), onPressed: _connect, icon: const Icon(Icons.refresh_rounded, color: kPrune)),
          IconButton(tooltip: context.tr('richaAddress'), onPressed: _editAddress, icon: const Icon(Icons.link_rounded, color: kPrune)),
        ]),
      ),
    );
  }

  Widget _pictures(BuildContext context, Map<String, dynamic> r) {
    final aspect = (r['aspect'] as num?)?.toDouble() ?? 0.6;
    return Card2D(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${context.tr('placeBy')} ${context.tr(r['by'] == 'doctor' ? 'byDoctor' : 'byFinder')} · ${context.tr('tapPlace')}',
            style: const TextStyle(color: NsColors.sub, fontSize: 12.5)),
        const SizedBox(height: 8),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 560),
            child: AspectRatio(
              aspectRatio: aspect,
              child: LayoutBuilder(
                builder: (context, box) => Semantics(
                  label: context.tr('tapPlace'),
                  button: true,
                  child: GestureDetector(
                    onTapDown: _busy
                        ? null
                        : (d) => _read(_src!, point: Offset(d.localPosition.dx / box.maxWidth, d.localPosition.dy / box.maxHeight)),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(_mammo!, fit: BoxFit.fill, gaplessPlayback: true, filterQuality: FilterQuality.medium),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(context.tr('whereLooked'), style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
        const SizedBox(height: 6),
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.memory(_crop!, width: 240, height: 240, gaplessPlayback: true, filterQuality: FilterQuality.medium),
          ),
        ),
      ]),
    );
  }

  Widget _words(BuildContext context, List<double> ps, List<double> pm, double p, PinkyZone zone) {
    Widget row(String label, double v, bool chosen, bool fixed, VoidCallback onTap) => InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
            child: Row(children: [
              SizedBox(
                width: 130,
                child: Text(label,
                    style: TextStyle(fontSize: 13.5, color: NsColors.ink, fontWeight: chosen ? FontWeight.w900 : FontWeight.w500)),
              ),
              Expanded(child: Bar2D(value: v, color: fixed ? kPrune : NsColors.pink)),
              SizedBox(width: 48, child: Text('${(100 * v).round()} %', textAlign: TextAlign.end, style: const TextStyle(fontSize: 12.5, color: NsColors.sub))),
            ]),
          ),
        );
    final decision = _src?.from?.decision;
    return Card2D(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('richaWords'), style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
        const SizedBox(height: 10),
        Text('${context.tr('shape')}${_shapeFix != null ? ' · ${context.tr('corrected')}' : ''}',
            style: const TextStyle(color: NsColors.sub, fontWeight: FontWeight.w700, fontSize: 12.5)),
        for (var s = 1; s <= 4; s++)
          row(context.tr('shape$s'), ps[s - 1], s == _top(ps), _shapeFix != null, () => setState(() => _shapeFix = _shapeFix == s ? null : s)),
        const SizedBox(height: 8),
        Text('${context.tr('margin')}${_marginFix != null ? ' · ${context.tr('corrected')}' : ''}',
            style: const TextStyle(color: NsColors.sub, fontWeight: FontWeight.w700, fontSize: 12.5)),
        for (var m = 1; m <= 5; m++)
          row(context.tr('margin$m'), pm[m - 1], m == _top(pm), _marginFix != null, () => setState(() => _marginFix = _marginFix == m ? null : m)),
        if (_shapeFix != null || _marginFix != null)
          TextButton.icon(
            onPressed: () => setState(() => _shapeFix = _marginFix = null),
            icon: const Icon(Icons.undo_rounded, size: 18),
            label: Text(context.tr('resetWords')),
          ),
        const Divider(height: 24, color: kLine),
        Row(children: [
          Text('${context.tr('age')}: ', style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
          Text(_ageUnknown ? context.tr('unknown') : '$_age ${context.tr('years')}', style: const TextStyle(color: NsColors.ink)),
          const Spacer(),
          Text(context.tr('unknown'), style: const TextStyle(color: NsColors.sub, fontSize: 12.5)),
          Switch(value: _ageUnknown, activeTrackColor: NsColors.pink, onChanged: (v) => setState(() => _ageUnknown = v)),
        ]),
        if (!_ageUnknown)
          Slider(
              value: _age.toDouble(),
              min: 18,
              max: 96,
              divisions: 78,
              label: '$_age',
              activeColor: NsColors.pink,
              onChanged: (v) => setState(() => _age = v.round())),
        const SizedBox(height: 8),
        Text(context.tr('pinkyDecides'), style: const TextStyle(color: NsColors.sub, fontWeight: FontWeight.w700, fontSize: 12.5)),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: _zoneColor[zone]!.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12), border: Border.all(color: _zoneColor[zone]!)),
          child: Row(children: [
            Dot2D(color: _zoneColor[zone]!, size: 22),
            const SizedBox(width: 10),
            Expanded(child: Text(context.tr(_zoneKey[zone]!), style: TextStyle(fontWeight: FontWeight.w900, color: _zoneColor[zone]))),
            Text('${context.tr('risk')} ${(100 * p).round()} %', style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
          ]),
        ),
        const SizedBox(height: 14),
        Text(context.tr('decide'), style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final (k, key, col) in [(1, 'dFollow', _green), (2, 'dTalk', _orange), (3, 'dBiopsy', _red)])
            Chip2D(label: context.tr(key), selected: decision == k, color: col, onTap: () => _decide(k)),
        ]),
      ]),
    );
  }

  void _decide(int k) {
    final m = _src?.from;
    if (m == null) {
      // a test-set example: nobody to send it to
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('🧪 ${context.tr('testExamples')}')));
      return;
    }
    PinkyPromiseStore.instance.decide(m, k);
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: NsColors.pink, content: Text(context.tr('sentToPatient'))));
  }
}
