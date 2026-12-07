import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'package:neuroscan/parts/najd/najd_model.dart';
import 'package:neuroscan/parts/najd/najd_pick.dart';
import 'package:neuroscan/parts/najd/najd_vision.dart';
import 'package:neuroscan/parts/najd/saisie_guidee.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/flat.dart';

/// PARTIE NAJD — « Tri cytologie » en banc de tri (espace labo / médecin, style 2D).
/// Petit labo régional sans cytologiste : le technicien a les 30 mesures WDBC d'une ponction à l'aiguille fine.
/// Chaque lame passe sur la platine (balayage → mesures → feu), puis file dans sa colonne :
/// le spécialiste voit d'abord la colonne rouge. Aucune donnée n'est envoyée : tout reste en état local.
const _grey = Color(0xFF9A93A0);
const _blue = Color(0xFF4C7BD8);
const _col = {Feu.rouge: NsColors.alert, Feu.orange: NsColors.doubt, Feu.vert: NsColors.ok, Feu.inexploitable: _grey};
const _lanes = [(Feu.rouge, 'Urgent spécialiste'), (Feu.orange, 'Avis spécialiste'), (Feu.inexploitable, 'À refaire'), (Feu.vert, 'Traité vite')];
const _disclaimer = 'Outil d\'aide au tri, pas un dispositif médical certifié — la décision finale reste au médecin.';

/// Un prélèvement : mesures (null = manquante), vérité connue seulement pour le jeu test.
class _Item {
  _Item(this.id, this.x, {this.malin, this.note, this.vision, this.photo});
  final String id;
  final List<double?> x;
  final bool? malin;
  final String? note;
  final Vision? vision; // lame venue d'une photo : noyaux trouvés, qualité (objectifs 3-5)
  final Uint8List? photo;
  String? fait; // 'Envoyé au spécialiste', 'Classé' ou 'À refaire' ; null = pas encore transmis
  bool inLane = false; // rangé dans une colonne du banc

  // photo : la qualité de l'image décide (trop peu de noyaux, floue) ; seuils recalibrés sur Zenodo
  late final String? raison = vision != null ? vision!.raison : NajdModel.invalid(x);
  late final double? p = raison == null ? NajdModel.pMalin([for (final v in x) v!]) : null;
  late final Feu feu = vision == null
      ? NajdModel.feu(x)
      : p == null
          ? Feu.inexploitable
          : p! >= Vision.tHigh
              ? Feu.rouge
              : p! >= Vision.tLow
                  ? Feu.orange
                  : Feu.vert;
  late final _Slide slide = _Slide.of(id, x);

  /// Index de la mesure fautive (manquante ou hors plage), pour la surligner.
  late final int? bad = () {
    if (raison == null) return null;
    for (var k = 0; k < x.length; k++) {
      if (raison!.startsWith('${NajdModel.labelsFr[NajdModel.features[k]]} :')) return k;
    }
    return null;
  }();
}

class TriPanel extends StatefulWidget {
  const TriPanel({super.key, this.wide = true});
  final bool wide;

  @override
  State<TriPanel> createState() => _TriPanelState();
}

class _TriPanelState extends State<TriPanel> with TickerProviderStateMixin {
  final _rnd = Random(4);
  final _items = <_Item>[];
  _Item? _cur;
  bool _all30 = false, _auto = false, _modelOpen = false;
  int _saisies = 0;
  Timer? _autoTimer;
  final _inFlight = <String>{};
  final _flights = <(AnimationController, OverlayEntry)>[];
  final _stageKey = GlobalKey();
  final _laneKeys = {for (final f in Feu.values) f: GlobalKey()};

  // une lame = balayage (0 → 0,6) puis verdict (0,62 → 1) ; ~2 s, + 0,5 s de pause en mode auto
  late final _scan = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000))..addStatusListener(_onScan);
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    final pool = [...NajdModel.echantillons]..shuffle(_rnd);
    bool orange(Echantillon e) => NajdModel.feu(e.x) == Feu.orange;
    // file de démo : quelques cas incertains garantis, puis le reste au hasard
    for (final e in [...pool.where(orange).take(2), ...pool.where((e) => !orange(e))].take(11)) {
      _items.add(_Item(e.id, e.x, malin: e.malin));
    }
    // un prélèvement incomplet (tôt dans la file) pour montrer l'état gris
    final g = pool.last;
    _items.insert(3, _Item('LAME-12', [...g.x]..[3] = null, note: 'Saisie incomplète (démo)'));
    _cur = _items.first;
    _scan.forward();
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    for (final (c, e) in _flights) {
      e.remove();
      c.dispose();
    }
    _scan.dispose();
    _pulse.dispose();
    super.dispose();
  }

  Iterable<_Item> get _queue => _items.where((i) => !i.inLane && i != _cur);
  Iterable<_Item> _lane(Feu f) => _items.where((i) => i.inLane && i.feu == f && !_inFlight.contains(i.id));

  // ------------------------------------------------ déroulé
  void _show(_Item it) {
    if (!mounted) return;
    _autoTimer?.cancel();
    setState(() {
      _cur = it;
      it.inLane = false;
    });
    _scan.forward(from: 0);
  }

  void _next() {
    final q = _queue.toList();
    if (q.isEmpty) {
      if (_cur?.inLane ?? false) setState(() => _cur = null);
      _setAuto(false);
      return;
    }
    final i = _cur == null ? -1 : _items.indexOf(_cur!);
    _show(q.firstWhere((e) => _items.indexOf(e) > i, orElse: () => q.first));
  }

  void _onScan(AnimationStatus s) {
    if (s != AnimationStatus.completed || !_auto || _cur == null) return;
    _autoTimer?.cancel();
    _autoTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted && _auto && _cur != null) _act(_cur!, auto: true);
    });
  }

  void _setAuto(bool on) {
    _autoTimer?.cancel();
    if (!mounted || _auto == on) return;
    setState(() => _auto = on);
    if (!on) return;
    if (_cur == null) {
      _next();
    } else if (_scan.isCompleted) {
      _onScan(AnimationStatus.completed);
    }
  }

  /// Range la lame dans sa colonne (vol depuis la platine), puis enchaîne sur la suivante.
  /// En mode auto, la lame est rangée mais pas transmise (fait reste null) : la colonne rouge pulse tant qu'il en reste.
  void _act(_Item it, {bool auto = false}) {
    if (!auto && it.fait == null) {
      it.fait = switch (it.feu) { Feu.vert => 'Classé', Feu.inexploitable => 'À refaire', _ => 'Envoyé au spécialiste' };
    }
    final ov = Overlay.maybeOf(context);
    final ovBox = ov?.context.findRenderObject() as RenderBox?;
    Rect? rect(GlobalKey k) {
      final b = k.currentContext?.findRenderObject() as RenderBox?;
      if (b == null || ovBox == null || !b.attached || !b.hasSize) return null;
      return b.localToGlobal(Offset.zero, ancestor: ovBox) & b.size;
    }

    final from = rect(_stageKey), to = rect(_laneKeys[it.feu]!);
    setState(() {
      it.inLane = true;
      if (from != null && to != null) _inFlight.add(it.id);
    });
    if (ov != null && from != null && to != null) _fly(ov, it, from, to);
    if (!auto && it.feu != Feu.inexploitable) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: _col[it.feu],
        duration: const Duration(seconds: 2),
        content: Text('${it.id} · ${it.fait!.toLowerCase()} (état local, aucun envoi réel)'),
      ));
    }
    _next();
  }

  void _fly(OverlayState ov, _Item it, Rect a, Rect lane) {
    final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 750));
    final b = Rect.fromLTWH(lane.left + 14, lane.top + 40, 34, 34);
    final e = OverlayEntry(
      builder: (_) => AnimatedBuilder(
        animation: c,
        builder: (_, _) {
          final t = Curves.easeInOutCubic.transform(c.value);
          final r = Rect.lerp(a, b, t)!;
          return Positioned(
            left: r.left,
            top: r.top - 80 * sin(pi * t), // petite parabole
            width: r.width,
            height: r.height,
            child: IgnorePointer(child: Transform.rotate(angle: 0.8 * t, child: _Disc(it, ring: _col[it.feu]!, ringWidth: 3 + 5 * (1 - t)))),
          );
        },
      ),
    );
    _flights.add((c, e));
    ov.insert(e);
    c.forward().whenComplete(() {
      e.remove();
      _flights.removeWhere((f) => f.$1 == c);
      c.dispose();
      if (mounted) setState(() => _inFlight.remove(it.id));
    });
  }

  void _addRandom() {
    final used = _items.map((i) => i.id).toSet();
    final free = NajdModel.echantillons.where((e) => !used.contains(e.id)).toList();
    if (free.isEmpty) return;
    final e = free[_rnd.nextInt(free.length)];
    final it = _Item(e.id, e.x, malin: e.malin);
    _items.add(it);
    _show(it);
  }

  /// Découpe le texte collé en 30 valeurs. Décimales avec « . » ; séparateurs « ; », « , » ou espaces.
  /// Renvoie (valeurs, erreur) : une valeur illisible devient null (l'échantillon passera en gris).
  static (List<double?>?, String?) parse(String s) {
    final t = s.trim().split(RegExp(r'[;,\s]+')).where((x) => x.isNotEmpty).toList();
    if (t.length != NajdModel.features.length) {
      return (null, '${t.length} valeur(s) lue(s), il en faut ${NajdModel.features.length}. Décimales avec un point (12.5), séparées par « ; », « , » ou des espaces.');
    }
    return ([for (final x in t) double.tryParse(x)], null);
  }

  Future<void> _saisir() async {
    final x = await saisieGuidee(context, parse: parse);
    if (x == null || !mounted) return;
    final it = _Item('SAISIE-${++_saisies}', x, note: 'Saisie manuelle');
    _items.add(it);
    _show(it);
    if (it.raison != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: _grey, content: Text('Mesures non exploitables · ${it.raison}')));
    }
  }

  // ------------------------------------------------ photo de la lame (objectifs 3-5)
  static const _exemples = [
    ('assets/najd/zenodo_c2.png', 'Exemple bénin (C2)'),
    ('assets/najd/zenodo_c5.png', 'Exemple malin (C5)'),
    ('assets/najd/zenodo_c1.png', 'Exemple insuffisant (C1)'),
  ];
  int _photos = 0;

  Future<void> _photo() async {
    final choice = await showDialog<Object>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Photo de la lame'),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text('Ponction colorée, au microscope 40x. L\'app trouve les noyaux et calcule les 30 mesures.', style: TextStyle(fontSize: 13, color: NsColors.sub)),
          ),
          if (canPickImage)
            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'pick'), child: const Row(children: [Icon(Icons.upload_file_rounded, color: _blue), SizedBox(width: 10), Text('Choisir une photo…')])),
          for (final (path, label) in _exemples)
            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, path), child: Row(children: [const Icon(Icons.image_outlined, color: NsColors.sub), const SizedBox(width: 10), Text(label)])),
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: Text('Exemples : Zenodo 20763900 (FNAC C1-C5), licence CC BY 4.0.', style: TextStyle(fontSize: 11, color: NsColors.sub)),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    final (String name, Uint8List bytes, double mpp)? src = choice == 'pick'
        ? await pickImage().then((r) => r == null ? null : (r.$1, r.$2, 0.25))
        : (choice as String, (await rootBundle.load(choice)).buffer.asUint8List(), 0.25); // exemples à la résolution du scanner
    if (src == null || !mounted) return;
    final nav = Navigator.of(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: Card2D(child: Row(mainAxisSize: MainAxisSize.min, children: [CircularProgressIndicator(), SizedBox(width: 16), Text('Recherche des noyaux…')])),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50)); // laisse le message s'afficher
    Vision? v;
    try {
      v = await analyseImage(src.$2, mpp: src.$3);
    } catch (_) {
      v = null;
    }
    nav.pop();
    if (!mounted) return;
    if (v == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(backgroundColor: _grey, content: Text('Image illisible : choisis une photo PNG ou JPEG.')));
      return;
    }
    final it = _Item('PHOTO-${++_photos}', v.x ?? List<double?>.filled(30, null), vision: v, photo: src.$2, note: 'Photo · ${v.nuclei} noyaux');
    _items.add(it);
    _show(it);
    if (it.raison != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: _grey, content: Text('Photo non exploitable · ${it.raison}')));
    }
  }

  // ------------------------------------------------ mise en page
  @override
  Widget build(BuildContext context) {
    final w = widget.wide;
    final pad = w ? 20.0 : 14.0;
    const gap = SizedBox(height: 12);
    return Column(children: [
      Expanded(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(pad, 14, pad, pad),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _header(),
            gap,
            _intake(),
            gap,
            _stage(),
            gap,
            _lanesView(),
            gap,
            _modelCard(),
          ]),
        ),
      ),
      // avertissement toujours visible, hors du défilement
      Container(
        width: double.infinity,
        color: const Color(0xFFEFE7EC),
        padding: EdgeInsets.symmetric(horizontal: pad, vertical: 10),
        child: const Row(children: [
          Icon(Icons.info_outline_rounded, size: 16, color: NsColors.sub),
          SizedBox(width: 8),
          Expanded(child: Text(_disclaimer, style: TextStyle(fontSize: 12, color: NsColors.ink, fontWeight: FontWeight.w600))),
        ]),
      ),
    ]);
  }

  Widget _header() {
    final title = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text('Tri cytologie', style: brandTitle(size: 24)),
      const Text('Ponction à l\'aiguille fine · 30 mesures WDBC', style: TextStyle(fontSize: 12.5, color: NsColors.sub)),
    ]);
    final tools = Wrap(spacing: 8, runSpacing: 8, alignment: widget.wide ? WrapAlignment.end : WrapAlignment.start, children: [
      Button2D(height: 38, color: _blue, onTap: _addRandom, child: const Text('+ Nouvel échantillon')),
      Button2D(height: 38, color: _blue, outlined: true, onTap: _saisir, child: const Text('Nouvelle lame (questionnaire)')),
      Button2D(
        height: 38,
        color: _blue,
        outlined: true,
        onTap: _photo,
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.photo_camera_outlined, size: 18),
          SizedBox(width: 6),
          Flexible(child: Text('Photo de la lame', overflow: TextOverflow.ellipsis)),
        ]),
      ),
    ]);
    if (!widget.wide) return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title, const SizedBox(height: 10), tools]);
    // le titre garde sa largeur naturelle, les outils passent à la ligne si la place manque
    return Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 16, runSpacing: 10, children: [title, tools]);
  }

  // ------------------------------------------------ file d'attente
  Widget _intake() {
    final q = _queue.toList();
    final done = _items.where((i) => i.fait != null).length;
    final controls = Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Button2D(
        height: 38,
        color: _auto ? NsColors.doubt : kPrune,
        onTap: () => _setAuto(!_auto),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(_auto ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 20),
          const SizedBox(width: 6),
          Text(_auto ? 'Pause' : 'Lancer le tri'),
        ]),
      ),
      Button2D(height: 38, color: kPrune, outlined: true, onTap: q.isEmpty ? null : _next, child: const Text('Suivant')),
      Text('En attente : ${q.length}\nTraitées : $done / ${_items.length}', style: const TextStyle(fontSize: 12, color: NsColors.sub, fontWeight: FontWeight.w700, height: 1.3)),
    ]);
    final strip = SizedBox(
      height: 62,
      child: q.isEmpty
          ? const Align(alignment: Alignment.centerLeft, child: Text('Aucune lame en attente : ajoutez un échantillon.', style: TextStyle(fontSize: 12.5, color: NsColors.sub)))
          : ListView(scrollDirection: Axis.horizontal, children: [
              for (final it in q)
                _Appear(
                  key: ValueKey(it.id),
                  slide: true,
                  child: Tooltip(
                    message: 'Mettre ${it.id} sur la platine',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        _setAuto(false);
                        _show(it);
                      },
                      child: SizedBox(
                        width: 66,
                        child: Column(children: [
                          SizedBox.square(dimension: 40, child: _Disc(it, ring: kPrune, ringWidth: 2.5)),
                          const SizedBox(height: 4),
                          Text(it.id, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: NsColors.ink)),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
    );
    return Card2D(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: widget.wide
          ? Row(children: [controls, const SizedBox(width: 14), Expanded(child: strip)])
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [controls, const SizedBox(height: 8), strip]),
    );
  }

  // ------------------------------------------------ platine (point focal)
  Widget _stage() {
    final it = _cur;
    if (it == null) {
      return const EmptyState(icon: Icons.science_rounded, title: 'Platine libre', hint: 'Ajoutez un échantillon, ou cliquez une lame rangée pour la revoir.');
    }
    return AnimatedBuilder(
      animation: Listenable.merge([_scan, _pulse]),
      builder: (context, _) {
        final s = _scan.value;
        final beam = (s / 0.6).clamp(0.0, 1.0);
        final v = ((s - 0.62) / 0.38).clamp(0.0, 1.0);
        final c = _col[it.feu]!;
        final ve = Curves.easeOut.transform(v);
        final disc = _field(it, beam, v, c);
        final measures = _measures(it, s);
        final verdict = _verdict(it, v, c);
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Color.lerp(Colors.white, c, 0.035 * ve),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Color.lerp(kLine, c, ve)!, width: 1 + 2 * ve),
            boxShadow: [BoxShadow(color: c.withValues(alpha: 0.22 * ve * (0.6 + 0.4 * _pulse.value)), blurRadius: 26, spreadRadius: 1)],
          ),
          child: widget.wide
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  disc,
                  const SizedBox(width: 20),
                  SizedBox(width: _all30 ? 330 : 236, child: measures),
                  const SizedBox(width: 20),
                  Expanded(child: verdict),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Center(child: disc),
                  const SizedBox(height: 14),
                  verdict,
                  const SizedBox(height: 14),
                  measures,
                ]),
        );
      },
    );
  }

  /// Champ du microscope : cellules générées depuis les mesures, faisceau de balayage, tampon gris.
  Widget _field(_Item it, double beam, double v, Color c) {
    final d = widget.wide ? 220.0 : 200.0;
    final grey = it.feu == Feu.inexploitable;
    final pop = Curves.easeOutBack.transform(v);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox.square(
        dimension: d,
        child: Stack(alignment: Alignment.center, children: [
          SizedBox.square(key: _stageKey, dimension: d, child: _Disc(it, scan: beam, ring: Color.lerp(kPrune, c, 0.6 * v)!, ringWidth: 7, wash: grey ? 0 : 0.10 * v)),
          if (grey && v > 0)
            Transform.rotate(
              angle: -0.22,
              child: Transform.scale(
                scale: 1.6 - 0.6 * pop,
                child: Opacity(
                  opacity: v,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFF6E6775), width: 2.5),
                    ),
                    child: const Text('Non exploitable', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFF6E6775))),
                  ),
                ),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 6),
      SizedBox(
        width: d,
        child: Text(it.vision != null ? 'photo réelle · ${it.vision!.nuclei} noyaux mesurés' : 'illustration générée à partir des mesures',
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: NsColors.sub)),
      ),
    ]);
  }

  /// Les 10 moyennes défilent pendant le balayage (ou les 30 en tableau).
  Widget _measures(_Item it, double s) {
    double t(int k) => ((s - 0.05 - k * 0.045) / 0.15).clamp(0.0, 1.0);
    String label(int k) => NajdModel.labelsFr[NajdModel.features[k]] ?? NajdModel.features[k];
    Widget val(int k, double tk, {double width = 64}) {
      final x = it.x[k];
      final bad = it.bad == k;
      return Container(
        width: width,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: bad && tk > 0 ? BoxDecoration(color: NsColors.alert.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(5)) : null,
        child: Opacity(
          opacity: tk,
          child: Text(x == null ? 'manquante' : _fmt(x * Curves.easeOut.transform(tk)),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: bad ? NsColors.alert : NsColors.ink, fontFeatures: const [FontFeature.tabularFigures()])),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        height: 30,
        child: Row(children: [
          const Expanded(child: Text('Mesures', overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink))),
          Flexible(
            flex: 3,
            child: TextButton(
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), visualDensity: VisualDensity.compact),
              onPressed: () => setState(() => _all30 = !_all30),
              child: Text(_all30 ? 'Moyennes seulement' : 'Voir les 30 mesures', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
            ),
          ),
        ]),
      ),
      if (_all30)
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Row(children: [
            const Expanded(child: SizedBox()),
            for (final h in const ['Moy.', 'É.-t.', 'Pire'])
              SizedBox(width: 64, child: Text(h, textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _blue))),
          ]),
        ),
      for (var k = 0; k < 10; k++)
        SizedBox(
          height: 20,
          child: Row(children: [
            Expanded(
              child: Opacity(
                opacity: 0.35 + 0.65 * t(k),
                child: Text(_all30 ? label(k).replaceAll(' (moy.)', '') : label(k), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: NsColors.sub)),
              ),
            ),
            val(k, t(k), width: _all30 ? 64 : 74),
            if (_all30) ...[val(k + 10, t(k)), val(k + 20, t(k))],
          ]),
        ),
      if (_all30) const Text('Pire = moyenne des 3 plus grandes valeurs.', style: TextStyle(fontSize: 10.5, color: NsColors.sub)),
    ]);
  }

  Widget _verdict(_Item it, double v, Color c) {
    final grey = it.feu == Feu.inexploitable;
    final needle = it.p == null ? 0.0 : it.p! * Curves.easeOutBack.transform(v).clamp(0.0, 1.05);
    final ready = v > 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text(it.id, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: NsColors.ink)),
        if (it.fait != null) FittedBox(fit: BoxFit.scaleDown, child: StatusChip(it.fait!, color: c, icon: Icons.check_rounded)),
        if (it.note != null) FittedBox(fit: BoxFit.scaleDown, child: StatusChip(it.note!)),
      ]),
      const SizedBox(height: 10),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _light(it.feu, v),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (!ready)
              const Text('Analyse en cours…', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: NsColors.sub))
            else
              Opacity(
                opacity: v,
                child: Text(NajdModel.verdict[it.feu] ?? '', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: grey ? NsColors.ink : c)),
              ),
            Opacity(opacity: ready ? v : 0, child: Text(NajdModel.action[it.feu] ?? '', style: const TextStyle(fontSize: 13, color: NsColors.ink))),
          ]),
        ),
      ]),
      if (grey && ready)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Opacity(opacity: v, child: Text('Aucun verdict : ${it.raison ?? 'mesures hors des plages connues'}.', style: const TextStyle(fontSize: 12.5, color: NsColors.sub))),
        ),
      if (it.p != null) ...[
        const SizedBox(height: 10),
        Text('Probabilité de malignité : ${ready ? (needle.clamp(0.0, 1.0) * 100).toStringAsFixed(1) : '…'} %',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: NsColors.ink)),
        const SizedBox(height: 6),
        _gauge(needle, c, photo: it.vision != null),
      ],
      if (it.malin != null)
        Text('Vérité (jeu test) : ${it.malin! ? 'malin' : 'bénin'}', style: const TextStyle(fontSize: 11.5, color: _grey)),
      const SizedBox(height: 10),
      Button2D(
        height: 42,
        color: c,
        onTap: ready ? () => _act(it) : null,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(switch (it.feu) { Feu.vert => Icons.check_rounded, Feu.inexploitable => Icons.replay_rounded, _ => Icons.send_rounded }, size: 18),
          const SizedBox(width: 8),
          Flexible(
            child: Text(it.fait != null ? 'Remettre dans sa colonne' : switch (it.feu) { Feu.vert => 'Classer', Feu.inexploitable => 'Mettre à refaire', _ => 'Envoyer au spécialiste' },
                overflow: TextOverflow.ellipsis),
          ),
        ]),
      ),
    ]);
  }

  static String _fmt(double? v) => v == null ? 'manquante' : v.abs() >= 100 ? v.toStringAsFixed(0) : v.abs() >= 1 ? v.toStringAsFixed(2) : v.toStringAsFixed(4);

  /// Feu tricolore : la lampe du verdict s'allume avec un halo qui respire ; gris = tout éteint.
  Widget _light(Feu f, double v) {
    final pop = Curves.easeOutBack.transform(v);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(color: kPrune, borderRadius: BorderRadius.circular(16)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final l in const [Feu.rouge, Feu.orange, Feu.vert])
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: 28,
            height: 28,
            transform: Matrix4.diagonal3Values(l == f ? 0.8 + 0.2 * pop : 1, l == f ? 0.8 + 0.2 * pop : 1, 1),
            transformAlignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Color.lerp(_col[l]!.withValues(alpha: 0.2), _col[l], l == f ? v : 0),
              boxShadow: l == f && v > 0 ? [BoxShadow(color: _col[l]!.withValues(alpha: 0.7 * v * (0.5 + 0.5 * _pulse.value)), blurRadius: 16, spreadRadius: 2)] : null,
            ),
          ),
      ]),
    );
  }

  /// Jauge 0–100 % : zones vert / orange / rouge, seuils marqués, aiguille sur p.
  /// Seuils de la photo : recalibrés sur Zenodo (le réseau transféré aux images est moins sûr que sur WDBC).
  Widget _gauge(double p, Color c, {bool photo = false}) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        final lo = photo ? Vision.tLow : NajdModel.tLow, hi = photo ? Vision.tHigh : NajdModel.tHigh;
        String pc(double t) => t < 0.01 || t > 0.99 ? (t * 100).toStringAsFixed(1) : '${(t * 100).round()}';
        Widget zone(double a, double b, Color z) => Positioned(left: w * a, width: w * (b - a), top: 6, height: 10, child: ColoredBox(color: z.withValues(alpha: 0.24)));
        Widget mark(double t) => Positioned(left: w * t - 1, top: 0, child: Container(width: 2, height: 22, color: NsColors.ink));
        const st = TextStyle(fontSize: 10.5, color: NsColors.sub);
        final x = w * p.clamp(0.0, 1.0);
        return SizedBox(
          height: 40,
          child: Stack(clipBehavior: Clip.none, children: [
            zone(0, lo, NsColors.ok),
            zone(lo, hi, NsColors.doubt),
            zone(hi, 1, NsColors.alert),
            mark(lo),
            mark(hi),
            // libellés à DROITE de leur repère (le seuil bas est tout près de 0)
            Positioned(left: w * lo + 5, top: 24, child: Text('seuil bas ${pc(lo)} %', style: st)),
            // seuil haut près de 100 % : libellé à gauche du repère
            if (hi > 0.85)
              Positioned(right: w * (1 - hi) + 5, top: 24, child: Text('seuil haut ${pc(hi)} %', style: st))
            else
              Positioned(left: w * hi + 5, top: 24, child: Text('seuil haut ${pc(hi)} %', style: st)),
            Positioned(left: x - 1.5, top: -2, child: Container(width: 3, height: 24, color: c)),
            Positioned(left: x - 7, top: 4, child: Container(width: 14, height: 14, decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2.5)))),
          ]),
        );
      });

  // ------------------------------------------------ colonnes du banc
  Widget _lanesView() {
    if (widget.wide) {
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (i, (f, t)) in _lanes.indexed) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: _laneBox(f, t, 150))],
      ]);
    }
    return LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - 10) / 2;
      return Wrap(spacing: 10, runSpacing: 10, children: [for (final (f, t) in _lanes) SizedBox(width: w, child: _laneBox(f, t, 140))]);
    });
  }

  Widget _laneBox(Feu f, String title, double h) {
    final its = _lane(f).toList();
    final c = _col[f]!;
    final unsent = its.where((i) => i.fait == null).length;
    final breathe = f == Feu.rouge && unsent > 0;
    final body = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Dot2D(color: c, size: 12),
        const SizedBox(width: 7),
        Expanded(child: Text(title, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: NsColors.ink))),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          transitionBuilder: (child, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: child),
          child: Container(
            key: ValueKey(its.length),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: its.isEmpty ? c.withValues(alpha: 0.12) : c, borderRadius: BorderRadius.circular(10)),
            child: Text('${its.length}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: its.isEmpty ? c : Colors.white)),
          ),
        ),
      ]),
      SizedBox(
        height: 16,
        child: Text(
          unsent > 0 && (f == Feu.rouge || f == Feu.orange) ? '$unsent à transmettre' : its.isEmpty ? 'vide' : '',
          style: TextStyle(fontSize: 11, color: unsent > 0 ? c : NsColors.sub, fontWeight: FontWeight.w700),
        ),
      ),
      const SizedBox(height: 4),
      Wrap(spacing: 6, runSpacing: 6, children: [for (final it in its) _Appear(key: ValueKey(it.id), child: _laneCard(it, c))]),
    ]);
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        final g = breathe ? Curves.easeInOut.transform(_pulse.value) : 0.0;
        return Container(
          key: _laneKeys[f],
          constraints: BoxConstraints(minHeight: h), // grandit avec la colonne : aucune lame cachée
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          decoration: BoxDecoration(
            color: Color.lerp(Colors.white, c, breathe ? 0.04 + 0.05 * g : 0.025),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Color.lerp(kLine, c, breathe ? 0.45 + 0.55 * g : 0.2)!, width: breathe ? 1.6 : 1),
            boxShadow: breathe ? [BoxShadow(color: c.withValues(alpha: 0.30 * g), blurRadius: 22, spreadRadius: 1)] : null,
          ),
          child: child,
        );
      },
      child: body,
    );
  }

  Widget _laneCard(_Item it, Color c) => Tooltip(
        message: it.fait ?? 'Non transmis : cliquez pour revoir la lame',
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9), side: BorderSide(color: c.withValues(alpha: 0.45))),
          child: InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: () {
              _setAuto(false);
              _show(it);
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(5, 4, 8, 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox.square(dimension: 20, child: _Disc(it, ring: c, ringWidth: 1.5)),
                const SizedBox(width: 6),
                Flexible(child: Text(it.id, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: NsColors.ink))),
                if (it.p != null) Text('  ${(it.p! * 100).round()} %', style: const TextStyle(fontSize: 11, color: NsColors.sub)),
                const SizedBox(width: 4),
                Icon(it.fait == null ? Icons.schedule_rounded : (it.feu == Feu.vert ? Icons.check_rounded : Icons.send_rounded), size: 13, color: it.fait == null ? NsColors.sub : c),
              ]),
            ),
          ),
        ),
      );

  // ------------------------------------------------ le modèle (repliable)
  Widget _modelCard() {
    final m = NajdModel.metriques;
    String pc(String k) => m[k] == null ? '—' : '${(m[k]! * 100).toStringAsFixed(1)} %';
    const st = TextStyle(fontSize: 13, color: NsColors.ink, height: 1.4);
    return Card2D(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => _modelOpen = !_modelOpen),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(children: [
              const Text('Le modèle', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: NsColors.ink)),
              const SizedBox(width: 10),
              Expanded(child: Text('Réseau de neurones · AUC ${m['auc']?.toStringAsFixed(3) ?? '—'}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: NsColors.sub))),
              AnimatedRotation(turns: _modelOpen ? 0.5 : 0, duration: const Duration(milliseconds: 250), child: const Icon(Icons.expand_more_rounded, color: NsColors.sub)),
            ]),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !_modelOpen
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Réseau de neurones 30 → 30 (ReLU) → 2 (softmax) · entraîné sur WDBC (569 patientes, Wisconsin).', style: st),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      StatusChip('Exactitude ${pc('acc')}', color: _blue),
                      StatusChip('Rappel (malins détectés) ${pc('recall')}', color: _blue),
                      StatusChip('Précision ${pc('precision')}', color: _blue),
                      StatusChip('AUC ${m['auc']?.toStringAsFixed(3) ?? '—'}', color: _blue),
                    ]),
                    const SizedBox(height: 10),
                    Text(
                      'Sur le jeu test (${NajdModel.echantillons.length} prélèvements jamais vus). '
                      'Vert si p < ${(NajdModel.tLow * 100).round()} %, rouge si p ≥ ${(NajdModel.tHigh * 100).round()} %, orange entre les deux.',
                      style: st,
                    ),
                    const SizedBox(height: 6),
                    const Text('Limites : seuils choisis sur l\'entraînement ; valeurs WDBC, pas encore extraites d\'images ; '
                        'l\'image de la platine est une illustration générée, pas la vraie lame.',
                        style: TextStyle(fontSize: 12, color: NsColors.sub)),
                  ]),
                ),
        ),
      ]),
    );
  }
}

/// Entrée douce d'une vignette (glisse depuis la droite) ou d'une carte de colonne (petit « pop »).
class _Appear extends StatelessWidget {
  const _Appear({super.key, required this.child, this.slide = false});
  final Widget child;
  final bool slide;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: slide ? 450 : 380),
        curve: slide ? Curves.easeOutCubic : Curves.easeOutBack,
        builder: (_, t, c) => Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset(slide ? 40 * (1 - t) : 0, 0), child: Transform.scale(scale: slide ? 1 : 0.6 + 0.4 * t, child: c)),
        ),
        child: child,
      );
}

// ------------------------------------------------ lame générée depuis les mesures
/// Disque de lame : champ circulaire + anneau (oculaire) ; scan < 1 = balayage en cours.
class _Disc extends StatelessWidget {
  const _Disc(this.it, {this.scan = 1, required this.ring, this.ringWidth = 2, this.wash = 0});
  final _Item it;
  final double scan, ringWidth, wash;
  final Color ring;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ring, width: ringWidth)),
        child: Padding(
          padding: EdgeInsets.all(ringWidth),
          child: it.photo != null
              // vraie photo : l'image, et par-dessus les contours des noyaux mesurés
              ? ClipOval(
                  child: Stack(fit: StackFit.expand, children: [
                    Image.memory(it.photo!, fit: BoxFit.cover, gaplessPlayback: true),
                    CustomPaint(painter: _NucleiPainter(it.vision!, scan)),
                  ]),
                )
              : CustomPaint(painter: _SlidePainter(it.slide, scan, wash > 0 ? ring.withValues(alpha: wash) : null), child: const SizedBox.expand()),
        ),
      );
}

/// Contours des noyaux trouvés, à l'échelle de l'image affichée en « cover » ; ils apparaissent avec le balayage.
class _NucleiPainter extends CustomPainter {
  _NucleiPainter(this.v, this.scan);
  final Vision v;
  final double scan;

  @override
  void paint(Canvas canvas, Size size) {
    final k = max(size.width / v.w, size.height / v.h);
    final dx = (size.width - v.w * k) / 2, dy = (size.height - v.h * k) / 2;
    final line = Paint()
      ..color = const Color(0xFF39E6B4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final shown = (v.contours.length * (scan / 0.6).clamp(0.0, 1.0)).round();
    for (final c in v.contours.take(shown)) {
      final path = Path()..moveTo(dx + c.first.$1 * k, dy + c.first.$2 * k);
      for (final (x, y) in c.skip(1)) {
        path.lineTo(dx + x * k, dy + y * k);
      }
      canvas.drawPath(path..close(), line);
    }
  }

  @override
  bool shouldRepaint(_NucleiPainter o) => o.scan != scan || o.v != v;
}

class _Cell {
  const _Cell(this.cyto, this.nucleus, this.grain, this.grainR, this.nucleolus);
  final Path cyto, nucleus;
  final List<Offset> grain;
  final double grainR;
  final Offset nucleolus;
}

/// Amas cellulaire stylisé, en unités du champ (rayon 1, centre 0), déterministe pour un identifiant donné.
/// rayon → taille, texture → grain, concavité / points concaves → encoches, régularité → contour ondulé,
/// symétrie → allongement, aire / périmètre → nombre de cellules et densité de l'amas.
class _Slide {
  _Slide(this.cells, this.debris);
  final List<_Cell> cells;
  final List<Offset> debris;

  static _Slide of(String id, List<double?> x) {
    final rnd = Random(id.codeUnits.fold<int>(7, (h, c) => (h * 31 + c) & 0x7fffffff));
    double n(int i, double lo, double hi, double dflt) {
      final v = i < x.length ? x[i] : null;
      return v == null || v.isNaN ? dflt : ((v - lo) / (hi - lo)).clamp(0.0, 1.0);
    }

    // plages approximatives des moyennes WDBC
    final rad = n(0, 7, 28, .35), tex = n(1, 9.7, 39.3, .35), per = n(2, 44, 188, .3), area = n(3, 143, 2501, .25);
    final smo = n(4, .053, .163, .4), conc = n(6, 0, .427, .2), cp = n(7, 0, .201, .2), sym = n(8, .106, .304, .4);

    final r = 0.065 + 0.075 * rad; // rayon du noyau
    final count = 9 + ((per + area) / 2 * 20).round();
    final indents = (conc * 4 + cp * 5).round();
    final depth = 0.12 + 0.4 * cp;
    final wobble = 0.03 + 0.16 * smo;
    final elong = 1 + 0.75 * sym;
    final spread = 0.42 - 0.12 * area; // amas plus serré quand les cellules sont grandes
    final centre = Offset((rnd.nextDouble() - .5) * .2, (rnd.nextDouble() - .5) * .2);

    double gauss() => sqrt(-2 * log(1 - rnd.nextDouble())) * cos(2 * pi * rnd.nextDouble());

    Path outline(Offset c, double rr, double rot, double el, double wob, List<double> notches, double dep) {
      final ph1 = rnd.nextDouble() * 2 * pi, ph2 = rnd.nextDouble() * 2 * pi;
      final p = Path();
      const steps = 44;
      for (var s = 0; s <= steps; s++) {
        final th = s / steps * 2 * pi;
        var k = 1 + wob * (0.6 * sin(3 * th + ph1) + 0.4 * sin(5 * th + ph2));
        for (final a in notches) {
          var d = (th - a).abs() % (2 * pi);
          if (d > pi) d = 2 * pi - d;
          k -= dep * exp(-d * d / 0.06);
        }
        final px = cos(th) * rr * k * el, py = sin(th) * rr * k;
        final q = c + Offset(px * cos(rot) - py * sin(rot), px * sin(rot) + py * cos(rot));
        s == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
      }
      return p..close();
    }

    final centres = <Offset>[];
    for (var tries = 0; centres.length < count && tries < count * 40; tries++) {
      final c = centre + Offset(gauss(), gauss()) * spread;
      if (c.distance > 0.86 - r) continue;
      if (centres.any((o) => (o - c).distance < r * 1.9)) continue;
      centres.add(c);
    }

    final cells = [
      for (final c in centres)
        () {
          final rot = rnd.nextDouble() * pi;
          final rr = r * (0.85 + 0.3 * rnd.nextDouble());
          final notches = [for (var i = 0; i < indents; i++) rnd.nextDouble() * 2 * pi];
          final g = 4 + (tex * 16).round();
          return _Cell(
            outline(c, rr * 1.85, rot, 1 + (elong - 1) * 0.5, 0.08, const [], 0),
            outline(c, rr, rot, elong, wobble, notches, depth),
            [
              for (var i = 0; i < g; i++)
                () {
                  final a = rnd.nextDouble() * 2 * pi, d = sqrt(rnd.nextDouble()) * rr * 0.65;
                  return c + Offset(cos(a) * d * elong * cos(rot) - sin(a) * d * sin(rot), cos(a) * d * elong * sin(rot) + sin(a) * d * cos(rot));
                }(),
            ],
            rr * (0.06 + 0.05 * tex),
            c + Offset((rnd.nextDouble() - .5) * rr * .5, (rnd.nextDouble() - .5) * rr * .5),
          );
        }(),
    ];
    final debris = [
      for (var i = 0; i < 25 + (tex * 70).round(); i++)
        () {
          final a = rnd.nextDouble() * 2 * pi, d = sqrt(rnd.nextDouble()) * 0.98;
          return Offset(cos(a) * d, sin(a) * d);
        }(),
    ];
    return _Slide(cells, debris);
  }
}

class _SlidePainter extends CustomPainter {
  _SlidePainter(this.slide, this.scan, this.wash);
  final _Slide slide;
  final double scan;
  final Color? wash;

  static const _cyto = Color(0xFFEFA3C2), _nuc = Color(0xFF5B3F9E), _edge = Color(0xFF3B2A72), _chrom = Color(0xFF2A1B57), _deb = Color(0xFFC77DA4);

  void _cells(Canvas canvas, double a) {
    final deb = Paint()..color = _deb.withValues(alpha: 0.35 * a);
    for (final d in slide.debris) {
      canvas.drawCircle(d, 0.008, deb);
    }
    final cy = Paint()..color = _cyto.withValues(alpha: 0.5 * a);
    for (final c in slide.cells) {
      canvas.drawPath(c.cyto, cy);
    }
    final nf = Paint()..color = _nuc.withValues(alpha: 0.72 * a);
    final ne = Paint()
      ..color = _edge.withValues(alpha: 0.9 * a)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.008;
    final gr = Paint()..color = _chrom.withValues(alpha: 0.55 * a);
    for (final c in slide.cells) {
      canvas.drawPath(c.nucleus, nf);
      canvas.drawPath(c.nucleus, ne);
      for (final g in c.grain) {
        canvas.drawCircle(g, c.grainR, gr);
      }
      canvas.drawCircle(c.nucleolus, c.grainR * 1.8, Paint()..color = _chrom.withValues(alpha: 0.85 * a));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rad = size.shortestSide / 2;
    final ctr = size.center(Offset.zero);
    final field = Rect.fromCircle(center: ctr, radius: rad);
    canvas.save();
    canvas.clipPath(Path()..addOval(field));
    canvas.drawRect(field, Paint()..shader = const RadialGradient(colors: [Color(0xFFFFFAFC), Color(0xFFF7E3EC), Color(0xFFEBCFDC)], stops: [0, .75, 1]).createShader(field));
    canvas.translate(ctr.dx, ctr.dy);
    canvas.scale(rad);
    if (scan >= 1) {
      _cells(canvas, 1);
    } else {
      final bx = -1.15 + 2.3 * scan;
      _cells(canvas, 0.22);
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(-1, -1, bx, 1));
      _cells(canvas, 1);
      canvas.restore();
      if (scan > 0) {
        final beam = Rect.fromLTRB(bx - 0.28, -1, bx + 0.02, 1);
        canvas.drawRect(beam, Paint()..shader = LinearGradient(colors: [_blueA(0), _blueA(0.28)]).createShader(beam));
        canvas.drawRect(Rect.fromLTRB(bx - 0.008, -1, bx + 0.008, 1), Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.9));
      }
    }
    if (wash != null) canvas.drawCircle(Offset.zero, 1, Paint()..color = wash!);
    canvas.restore();
  }

  static Color _blueA(double a) => _blue.withValues(alpha: a);

  @override
  bool shouldRepaint(_SlidePainter o) => o.slide != slide || o.scan != scan || o.wash != wash;
}
