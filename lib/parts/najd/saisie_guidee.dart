// PARTIE NAJD — saisie guidée d'une lame : 10 questions (une par mesure du noyau), 3 valeurs chacune
// (moyenne, erreur-type, pire), avec repère de plage et contrôle immédiat. Le collage des 30 valeurs reste possible.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:neuroscan/parts/najd/najd_model.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/flat.dart';

const _blue = Color(0xFF4C7BD8);

/// Les 10 mesures du noyau, dans l'ordre WDBC (indice m ; la valeur s de la mesure m est features[s * 10 + m]).
const _mesures = <(String, String)>[
  ('Rayon', 'Distance moyenne du centre du noyau à son contour.'),
  ('Texture', 'Écart-type des niveaux de gris dans le noyau.'),
  ('Périmètre', 'Longueur du contour du noyau.'),
  ('Aire', 'Surface du noyau.'),
  ('Régularité', 'Variation locale du rayon le long du contour.'),
  ('Compacité', 'Périmètre² ÷ aire − 1 : plus le noyau est irrégulier, plus elle monte.'),
  ('Concavité', 'Profondeur des creux du contour.'),
  ('Points concaves', 'Nombre de creux sur le contour.'),
  ('Symétrie', 'Symétrie du noyau de part et d\'autre de son grand axe.'),
  ('Dimension fractale', '« Approximation du littoral » − 1 : finesse des détails du contour.'),
];
const _stats = ['Moyenne', 'Erreur-type', 'Pire (3 plus grandes)'];

/// Ouvre le questionnaire. Renvoie les 30 valeurs (null pour une valeur absente), ou null si annulé.
Future<List<double?>?> saisieGuidee(BuildContext context, {required (List<double?>?, String?) Function(String) parse}) =>
    showDialog<List<double?>>(context: context, builder: (_) => _Saisie(parse: parse));

/// État d'une valeur saisie : vide, lisible et habituelle, lisible mais inhabituelle, refusée.
enum _Etat { vide, ok, inhabituel, refuse }

_Etat etatValeur(int i, String txt) {
  final t = txt.trim().replaceAll(',', '.');
  if (t.isEmpty) return _Etat.vide;
  final v = double.tryParse(t);
  if (v == null || v < 0) return _Etat.refuse;
  final (lo, hi) = NajdModel.plage(i);
  if (v < lo * 0.5 || v > hi * 1.5) return _Etat.refuse; // même borne que NajdModel.invalid
  return v < lo || v > hi ? _Etat.inhabituel : _Etat.ok;
}

class _Saisie extends StatefulWidget {
  const _Saisie({required this.parse});
  final (List<double?>?, String?) Function(String) parse;

  @override
  State<_Saisie> createState() => _SaisieState();
}

class _SaisieState extends State<_Saisie> {
  final _c = List.generate(30, (_) => TextEditingController());
  final _f = List.generate(30, (_) => FocusNode());
  final _coller = TextEditingController();
  int _step = 0; // 0..9 : une mesure ; 10 : récapitulatif
  bool _paste = false;
  String? _msg;

  @override
  void initState() {
    super.initState();
    for (final c in _c) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in _c) {
      c.dispose();
    }
    for (final f in _f) {
      f.dispose();
    }
    _coller.dispose();
    super.dispose();
  }

  int _idx(int m, int s) => s * 10 + m;
  _Etat _etat(int i) => etatValeur(i, _c[i].text);
  bool _stepOk(int m) => [for (var s = 0; s < 3; s++) _etat(_idx(m, s))].every((e) => e == _Etat.ok || e == _Etat.inhabituel);
  int get _faites => [for (var m = 0; m < 10; m++) _stepOk(m)].where((b) => b).length;
  List<double?> get _valeurs => [for (final c in _c) double.tryParse(c.text.trim().replaceAll(',', '.'))];

  void _go(int step) {
    setState(() {
      _step = step;
      _msg = null;
    });
    if (step < 10) WidgetsBinding.instance.addPostFrameCallback((_) => _f[_idx(step, 0)].requestFocus());
  }

  void _exemple() {
    final e = NajdModel.echantillons[Random().nextInt(NajdModel.echantillons.length)];
    for (var i = 0; i < 30; i++) {
      _c[i].text = '${e.x[i]}'; // valeur exacte : l'arrondi changerait la prédiction
    }
    _go(10);
  }

  void _depuisCollage() {
    final (v, err) = widget.parse(_coller.text);
    if (v == null) return setState(() => _msg = err);
    for (var i = 0; i < 30; i++) {
      _c[i].text = v[i] == null ? '' : '${v[i]}';
    }
    setState(() => _paste = false);
    _go(10);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 640),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 22, 26, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _header(),
            const SizedBox(height: 14),
            Flexible(
              child: SingleChildScrollView(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(position: Tween(begin: const Offset(0.06, 0), end: Offset.zero).animate(a), child: child),
                  ),
                  child: KeyedSubtree(key: ValueKey(_paste ? 'coller' : _step), child: _paste ? _collage() : (_step < 10 ? _question(_step) : _recap())),
                ),
              ),
            ),
            if (_msg != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_msg!, style: const TextStyle(color: NsColors.alert, fontWeight: FontWeight.w700))),
            const SizedBox(height: 16),
            _actions(),
          ]),
        ),
      ),
    );
  }

  Widget _header() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Text('Nouvelle lame', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: NsColors.ink))),
          TextButton.icon(onPressed: _exemple, icon: const Icon(Icons.auto_awesome_rounded, size: 16), label: const Text('Exemple')),
          TextButton.icon(
            onPressed: () => setState(() {
              _paste = !_paste;
              _msg = null;
            }),
            icon: Icon(_paste ? Icons.quiz_rounded : Icons.content_paste_rounded, size: 16),
            label: Text(_paste ? 'Questionnaire' : 'Coller les 30'),
          ),
        ]),
        Text(_paste ? 'Collez les 30 valeurs du logiciel d\'analyse.' : _step < 10 ? 'Question ${_step + 1} sur 10 · $_faites mesure(s) complète(s)' : 'Vérifiez avant d\'analyser',
            style: const TextStyle(fontSize: 13, color: NsColors.sub)),
        const SizedBox(height: 12),
        // pastilles : une par mesure, cliquables, l'état se lit d'un coup d'œil
        Row(children: [
          for (var m = 0; m < 10; m++)
            Expanded(
              child: Tooltip(
                message: _mesures[m].$1,
                child: InkWell(
                  onTap: _paste ? null : () => _go(m),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: _stepOk(m) ? NsColors.ok : (m == _step && !_paste ? _blue : kLine),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ]);

  Widget _question(int m) {
    final (titre, aide) = _mesures[m];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(titre, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: kPrune)),
      const SizedBox(height: 4),
      Text(aide, style: const TextStyle(fontSize: 14, color: NsColors.sub)),
      const SizedBox(height: 18),
      for (var s = 0; s < 3; s++) _champ(m, s),
    ]);
  }

  Widget _champ(int m, int s) {
    final i = _idx(m, s);
    final (lo, hi) = NajdModel.plage(i);
    final e = _etat(i);
    final (icon, color, note) = switch (e) {
      _Etat.vide => (Icons.radio_button_unchecked_rounded, kLine, 'habituel : ${NajdModel.fmt(lo)} – ${NajdModel.fmt(hi)}'),
      _Etat.ok => (Icons.check_circle_rounded, NsColors.ok, 'dans la plage habituelle'),
      _Etat.inhabituel => (Icons.error_outline_rounded, NsColors.doubt, 'inhabituel (habituel ${NajdModel.fmt(lo)} – ${NajdModel.fmt(hi)}) : vérifiez'),
      _Etat.refuse => (Icons.cancel_rounded, NsColors.alert, 'refusé : attendu entre ${NajdModel.fmt(lo * 0.5)} et ${NajdModel.fmt(hi * 1.5)}'),
    };
    final last = s == 2;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 170, child: Padding(padding: const EdgeInsets.only(top: 14), child: Text(_stats[s], style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)))),
        Expanded(
          child: TextField(
            controller: _c[i],
            focusNode: _f[i],
            autofocus: s == 0 && !_paste,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            textInputAction: last ? TextInputAction.done : TextInputAction.next,
            onSubmitted: (_) => last ? (_stepOk(m) ? _go(m + 1) : null) : _f[i + 10].requestFocus(),
            decoration: InputDecoration(
              isDense: true,
              border: const OutlineInputBorder(),
              enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: e == _Etat.vide ? kLine : color, width: e == _Etat.vide ? 1 : 1.6)),
              suffixIcon: Icon(icon, color: color, size: 20),
              helperText: note,
              helperStyle: TextStyle(color: e == _Etat.vide ? NsColors.sub : color, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _recap() {
    final v = _valeurs;
    final ok = NajdModel.invalid(v) == null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(ok ? 'Les 30 mesures sont prêtes.' : 'Il manque des mesures : la lame passera en « à refaire ».',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ok ? NsColors.ok : NsColors.alert)),
      const SizedBox(height: 10),
      Table(
        columnWidths: const {0: FlexColumnWidth(1.6)},
        children: [
          TableRow(children: [
            const SizedBox(),
            for (final s in ['Moy.', 'É.-t.', 'Pire']) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(s, style: const TextStyle(fontSize: 12, color: NsColors.sub, fontWeight: FontWeight.w800))),
          ]),
          for (var m = 0; m < 10; m++)
            TableRow(children: [
              InkWell(onTap: () => _go(m), child: Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text(_mesures[m].$1, style: const TextStyle(fontWeight: FontWeight.w700)))),
              for (var s = 0; s < 3; s++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text(_c[_idx(m, s)].text.isEmpty ? '—' : _c[_idx(m, s)].text,
                      style: TextStyle(
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: switch (_etat(_idx(m, s))) { _Etat.ok => NsColors.ink, _Etat.inhabituel => NsColors.doubt, _ => NsColors.alert },
                          fontWeight: FontWeight.w600)),
                ),
            ]),
        ],
      ),
      const SizedBox(height: 6),
      const Text('Touchez une mesure pour la corriger.', style: TextStyle(fontSize: 12, color: NsColors.sub)),
    ]);
  }

  Widget _collage() => TextField(
        controller: _coller,
        maxLines: 6,
        autofocus: true,
        decoration: const InputDecoration(border: OutlineInputBorder(), hintText: '17.99; 10.38; 122.8; 1001; 0.1184; … (ordre WDBC : 10 moyennes, 10 erreurs-types, 10 pires)'),
      );

  Widget _actions() {
    final cancel = TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler'));
    if (_paste) {
      return Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        cancel,
        const SizedBox(width: 8),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: _blue), onPressed: _depuisCollage, child: const Text('Lire les valeurs')),
      ]);
    }
    return Row(children: [
      if (_step > 0) OutlinedButton.icon(onPressed: () => _go(_step - 1), icon: const Icon(Icons.arrow_back_rounded, size: 18), label: const Text('Précédent')),
      const Spacer(),
      cancel,
      const SizedBox(width: 8),
      if (_step < 10)
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: _blue),
          onPressed: _stepOk(_step) ? () => _go(_step + 1) : null,
          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
          label: Text(_step == 9 ? 'Vérifier' : 'Suivant'),
        )
      else
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: kPrune),
          onPressed: () => Navigator.pop(context, _valeurs),
          icon: const Icon(Icons.biotech_rounded, size: 18),
          label: const Text('Analyser la lame'),
        ),
    ]);
  }
}
