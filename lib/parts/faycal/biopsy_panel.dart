import 'package:flutter/material.dart';

import 'package:neuroscan/core/api.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/cell.dart';
import 'package:neuroscan/widgets/flat.dart';

/// PARTIE FAYÇAL — onglet « Biopsie évitable » de l'espace médecin (style 2D).
/// Objectif : réduire les biopsies chirurgicales inutiles en identifiant avec certitude
/// les tumeurs bénignes dès la ponction à l'aiguille fine.
/// 1) Duel : le médecin donne son avis, puis l'IA révèle le sien.
/// 2) Curseur de sécurité : certitude exigée (VPN) ↔ biopsies évitées.
/// 3) Compteur : opérations évitées (lu dans la base MySQL).
///
/// Les scores de l'IA ci-dessous sont des EXEMPLES en attendant le modèle de Fayçal.
class BiopsyPanel extends StatefulWidget {
  const BiopsyPanel({super.key, required this.wide});
  final bool wide;

  @override
  State<BiopsyPanel> createState() => _BiopsyPanelState();
}

class _Case {
  const _Case(this.code, this.s, this.x, this.c, this.aiScore);
  final String code;
  final double s, x, c, aiScore;
  String get ai => aiScore >= 0.5 ? 'malin' : 'benin';
}

const _cases = [
  _Case('C-12', 0.22, 0.18, 0.06, 0.02),
  _Case('C-13', 0.62, 0.62, 0.48, 0.91),
  _Case('C-14', 0.30, 0.25, 0.10, 0.05),
  _Case('C-15', 0.80, 0.78, 0.66, 0.98),
  _Case('C-16', 0.40, 0.35, 0.22, 0.12),
];

const _blue = Color(0xFF3C82D2);
const _green = Color(0xFF2F966E);
const _orange = Color(0xFFDE8028);
const _rose = Color(0xFFD9407A);

class _BiopsyPanelState extends State<BiopsyPanel> {
  int _i = 0;
  String? _doctor; // avis du médecin
  bool _revealed = false;
  double _security = 99.0; // certitude exigée, en %
  int _avoided = 0, _reviews = 0, _agreements = 0;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final r = await Api.get('biopsy_stats');
    if (!mounted || r == null || r['ok'] != true) return;
    final st = Map<String, dynamic>.from(r['stats'] as Map);
    setState(() {
      _reviews = (st['reviews'] as num).toInt();
      _agreements = (st['agreements'] as num).toInt();
      _avoided = (st['avoided'] as num).toInt();
    });
  }

  _Case get _case => _cases[_i % _cases.length];

  void _choose(String opinion) {
    if (_revealed) return;
    setState(() {
      _doctor = opinion;
      _revealed = true;
      _reviews++;
      if (opinion == _case.ai) {
        _agreements++;
        if (opinion == 'benin') _avoided++;
      }
    });
    Api.send('biopsy_review', {'case_code': _case.code, 'doctor_opinion': opinion, 'ai_opinion': _case.ai, 'ai_score': _case.aiScore});
  }

  void _next() => setState(() {
        _i++;
        _doctor = null;
        _revealed = false;
      });

  /// Illustration : plus la certitude exigée est haute, moins on évite de biopsies.
  int get _avoidedPct => (92 - (_security - 95) / 4.9 * 21).round();

  @override
  Widget build(BuildContext context) {
    final duel = _duelCard();
    final right = Column(children: [_securityCard(), const SizedBox(height: 18), _counterCard()]);
    return SingleChildScrollView(
      padding: EdgeInsets.all(widget.wide ? 32 : 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Biopsie évitable', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: NsColors.ink)),
        const Text('Aide au diagnostic après ponction · le chirurgien décide · partie de Fayçal', style: TextStyle(fontSize: 14, color: NsColors.sub)),
        const SizedBox(height: 18),
        if (widget.wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 520, child: duel),
            const SizedBox(width: 20),
            Expanded(child: right),
          ])
        else ...[duel, const SizedBox(height: 18), right],
      ]),
    );
  }

  // ------------------------------------------------ 1. le duel
  Widget _duelCard() {
    final c = _case;
    final agree = _doctor == c.ai;
    final aiCol = c.ai == 'benin' ? _green : _rose;
    return Card2D(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Duel : votre avis contre l’IA', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: NsColors.ink)),
        const Text('Donnez votre avis d’abord, puis l’IA révèle le sien.', style: TextStyle(fontSize: 13, color: NsColors.sub)),
        const SizedBox(height: 16),
        Center(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFF7F8FD), borderRadius: BorderRadius.circular(12), border: Border.all(color: kLine)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              RotatedBox(quarterTurns: 3, child: Text('Lame ${c.code}', style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.pink))),
              const SizedBox(width: 12),
              Microscope(s: c.s, x: c.x, c: c.c, size: 150, flat: true, score: _revealed ? c.aiScore : 0.4),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        const Text('Votre avis :', style: TextStyle(fontWeight: FontWeight.w700, color: NsColors.sub)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _opinionBtn('Bénin', 'benin')),
          const SizedBox(width: 12),
          Expanded(child: _opinionBtn('Malin', 'malin')),
        ]),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: !_revealed
              ? Container(
                  key: const ValueKey('hidden'),
                  height: 80,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: const Color(0xFFF1F3FA), borderRadius: BorderRadius.circular(12)),
                  child: const Text('L’avis de l’IA est caché', style: TextStyle(color: NsColors.sub)),
                )
              : Column(key: ValueKey('ai$_i'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Card2D(
                    padding: const EdgeInsets.all(14),
                    color: aiCol.withOpacity(0.08),
                    border: aiCol.withOpacity(0.4),
                    child: Column(children: [
                      Text('IA : ${c.ai == 'benin' ? 'bénin' : 'malin'}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: aiCol)),
                      Text('score ${c.aiScore.toStringAsFixed(2).replaceAll('.', ',')} (exemple)', style: const TextStyle(color: NsColors.sub)),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                    decoration: BoxDecoration(color: agree ? _green : _orange, borderRadius: BorderRadius.circular(10)),
                    child: Text(
                      agree
                          ? (c.ai == 'benin' ? 'Accord · biopsie évitable' : 'Accord · biopsie nécessaire')
                          : 'Désaccord · deuxième regard conseillé (second cytologiste)',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Button2D(onTap: _next, outlined: true, child: const Text('Lame suivante')),
                ]),
        ),
      ]),
    );
  }

  Widget _opinionBtn(String label, String value) {
    final on = _doctor == value;
    return Button2D(
      color: _blue,
      outlined: !on,
      onTap: _revealed ? null : () => _choose(value),
      child: Text(label),
    );
  }

  // ------------------------------------------------ 2. curseur de sécurité
  Widget _securityCard() {
    return Card2D(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Curseur de sécurité', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: NsColors.ink)),
        const Text('Certitude exigée avant d’éviter une biopsie (valeur prédictive négative)', style: TextStyle(fontSize: 13, color: NsColors.sub)),
        Row(children: [
          Expanded(
            child: SliderTheme(
              data: slider2D(context, _blue),
              child: Slider(min: 95, max: 99.9, value: _security, onChanged: (v) => setState(() => _security = v)),
            ),
          ),
          Text('${_security.toStringAsFixed(1).replaceAll('.', ',')} %', style: const TextStyle(fontWeight: FontWeight.w800, color: _blue)),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          const Dot2D(color: _green, size: 14),
          const SizedBox(width: 8),
          Text('Biopsies évitées parmi les tumeurs bénignes : $_avoidedPct %', style: const TextStyle(fontWeight: FontWeight.w700, color: NsColors.ink)),
        ]),
        const SizedBox(height: 8),
        Bar2D(value: _avoidedPct / 100, color: _green),
        const SizedBox(height: 6),
        const Text('Plus on exige de certitude, moins on évite de biopsies (illustration).', style: TextStyle(fontSize: 12, color: NsColors.sub)),
      ]),
    );
  }

  // ------------------------------------------------ 3. compteur
  Widget _counterCard() {
    return Card2D(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Biopsies évitées', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: NsColors.ink)),
        Text('$_reviews lames relues · $_agreements accords médecin / IA', style: const TextStyle(fontSize: 13, color: NsColors.sub)),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: _avoided.toDouble()),
            duration: const Duration(milliseconds: 500),
            builder: (_, v, __) => Text('${v.round()}', style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w800, color: _green, height: 1)),
          ),
          const SizedBox(width: 10),
          const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('opérations évitées', style: TextStyle(fontSize: 16, color: NsColors.sub))),
        ]),
        const SizedBox(height: 12),
        _line(Icons.schedule_rounded, '${_avoided * 18} jours d’attente gagnés'),
        _line(Icons.payments_rounded, '${_avoided * 1500} DT économisés'),
        const SizedBox(height: 4),
        const Text('Hypothèses : 18 jours et 1 500 DT par biopsie évitée (à remplacer par des chiffres réels).', style: TextStyle(fontSize: 11, color: NsColors.sub)),
      ]),
    );
  }

  Widget _line(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Icon(icon, size: 18, color: NsColors.sub),
          const SizedBox(width: 8),
          Text(text, style: const TextStyle(fontWeight: FontWeight.w600, color: NsColors.ink)),
        ]),
      );
}
