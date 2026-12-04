import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import 'package:neuroscan/parts/emna/fulla_model.dart';
import 'package:neuroscan/store.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/chat_kit.dart';
import 'package:neuroscan/widgets/fx3d.dart';

/// Partie d'Emna — la caravane en conversation temps réel.
/// Emna (avatar) demande à l'agente le code de la patiente puis les 5 variables WDBC du modèle,
/// une à une, à voix haute. L'agente répond au micro (« deux cent onze virgule cinq ») ou au clavier.
/// Calcul sur le téléphone (vrai réseau entraîné) → tri à deux seuils → envoi au médecin.
const kCaravanePersona = ChatPersona(
  name: 'Emna',
  role: 'Assistante de la caravane\nanalyse de la ponction',
  asset: 'assets/images/avatar_emna.png',
  color: Color(0xFFA06EF0),
  pitch: 1.2,
  bg: [Color(0xFFF1E6FF), Color(0xFFD9C4FF)],
);

class CaravaneChat extends StatefulWidget {
  const CaravaneChat({super.key});

  @override
  State<CaravaneChat> createState() => _CaravaneChatState();
}

class _CaravaneChatState extends State<CaravaneChat> {
  final _chat = ChatEngine(kCaravanePersona);
  final _store = FullaStore.instance;
  bool _alive = true;
  PatientRecord? _patient;
  final List<double?> _v = List.filled(FullaModel.k, null);

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _alive = false;
    _chat.dispose();
    super.dispose();
  }

  static String _fmt(double v) => v.toStringAsFixed(v < 2 ? 3 : 1).replaceAll('.', ',');

  /// « FUL 2 H M F », « ful-2hmf », « 2HMF » → FUL-2HMF
  static String? _code(String h) {
    final t = h.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final m = RegExp(r'FUL([A-Z0-9]{4})').firstMatch(t);
    if (m != null) return 'FUL-${m.group(1)}';
    if (t.length == 4) return 'FUL-$t';
    return null;
  }

  Future<void> _run() async {
    await _chat.say('Bonjour ! Je suis Emna, ton assistante de caravane 🚐');
    await _chat.say('On analyse une ponction ensemble : je te demande les mesures une par une, tu me les dis à voix haute ou tu les tapes.');
    while (_alive) {
      await _askPatient();
      if (!_alive) return;
      await _askMeasures();
      if (!_alive) return;
      final again = await _result();
      if (!_alive || !again) return;
    }
  }

  Future<void> _askPatient() async {
    _patient = null;
    _v.fillRange(0, _v.length, null);
    if (mounted) setState(() {});
    final known = _store.patients.where((p) => p.answers != null).take(4).map((p) => p.uid).toList();
    await _chat.say('Quel est le code de la patiente ? Il commence par FUL. Sinon, dis « sans code » pour un exemple.');
    while (_alive) {
      final r = await _chat.ask([...known, 'Sans code (exemple)'], parse: (h) {
        if (normChat(h).contains('sans code')) return 'Sans code (exemple)';
        return _code(h);
      }, free: true);
      if (!_alive) return;
      if (r.startsWith('Sans code')) {
        await _chat.say('D’accord, on fait un exemple : rien ne sera envoyé.');
        return;
      }
      final p = _code(r) == null ? null : _store.byUid(_code(r)!);
      if (p == null) {
        await _chat.say('Je ne trouve pas ce code. Vérifie-le avec la patiente, et redis-le moi.');
        continue;
      }
      setState(() => _patient = p);
      await _chat.say('Patiente ${p.label} ✓');
      final a = {for (final (q, r) in p.answers ?? const <(String, String)>[]) q: r};
      if (a['Boule ressentie'] == 'Oui') await _chat.say('Elle a signalé une boule dans le sein : cette ponction est importante.');
      final risk = a['Profil de risque (BCSC)'];
      if (risk != null && risk.contains('élevé')) {
        await _chat.say('Son profil de risque (modèle BCSC) est élevé : il faudra lui proposer une mammographie en priorité.');
      }
      final e = a['Score d’Eisinger (simplifié)'];
      if (e != null && !e.startsWith('0') && !e.startsWith('1 ') && !e.startsWith('2 ')) {
        await _chat.say('Attention : son histoire familiale compte (Eisinger $e). Le médecin en tiendra compte.');
      }
      return;
    }
  }

  Future<void> _askMeasures() async {
    var i = 0;
    while (i < FullaModel.k && _alive) {
      final lo = FullaModel.minV[i], hi = FullaModel.maxV[i];
      await _chat.say('Mesure ${i + 1} sur ${FullaModel.k} : ${FullaModel.labels[i]}, c’est-à-dire ${FullaModel.hints[i]}. Habituellement entre ${_fmt(lo)} et ${_fmt(hi)}.');
      final r = await _chat.ask(
        i == 0 ? const ['Ponction exemple A', 'Ponction exemple B', 'Ponction exemple C'] : const [],
        parse: (h) {
          final n = numbersIn(h);
          return n.isEmpty ? null : n.first.toString();
        },
      );
      if (!_alive) return;
      if (r.startsWith('Ponction exemple')) {
        final key = {'A': 'benin', 'B': 'doute', 'C': 'malin'}[r.substring(r.length - 1)]!;
        final ex = FullaModel.examples[key]!;
        setState(() {
          for (var k = 0; k < FullaModel.k; k++) {
            _v[k] = ex[k];
          }
        });
        await _chat.say('Je remplis les 5 mesures de la ponction $key du jeu de test ✓');
        return;
      }
      final v = double.parse(r);
      // contrôle de saisie : valeur hors de la plage vue à l'entraînement
      if (v < lo * 0.8 || v > hi * 1.2) {
        await _chat.say('${_fmt(v)}, ça sort beaucoup de la plage habituelle. Tu confirmes cette valeur ?');
        final c = await _chat.ask(const ['Oui, je confirme', 'Non, je corrige']);
        if (!_alive) return;
        if (c.startsWith('Non')) continue;
      }
      setState(() => _v[i] = v);
      HapticFeedback.selectionClick();
      i++;
    }
  }

  /// true = nouvelle patiente
  Future<bool> _result() async {
    final x = [for (final v in _v) v ?? 0.0];
    final sw = Stopwatch()..start();
    final p = FullaModel.predict(x);
    final us = sw.elapsedMicroseconds;
    final t = FullaModel.triage(p);
    final (title, msg, col) = switch (t) {
      Triage.benin => ('Bénin · suivi normal', 'Zone bénigne : l’IA est sûre. Le médecin confirmera quand même.', const Color(0xFF2F966E)),
      Triage.doute => ('Doute → avis du médecin', 'Zone de doute : je préfère passer la main au médecin.', const Color(0xFFDE8028)),
      Triage.prioritaire => ('Priorité haute', 'Cas prioritaire : il faut un rendez-vous rapide à l’hôpital.', const Color(0xFFD9407A)),
    };
    await _chat.say('Calcul fait sur le téléphone, sans internet. $msg', extra: _ResultCard(p: p, title: title, color: col, micros: us));
    var sent = false;
    while (_alive) {
      final r = await _chat.ask([if (_patient != null && !sent) 'Envoyer au médecin', 'Corriger les mesures', 'Nouvelle patiente']);
      if (!_alive) return false;
      if (r.startsWith('Envoyer')) {
        _store.saveScore(_patient!.uid, p, measures: x, triage: t.name);
        sent = true;
        celebrate(context);
        await _chat.say('Envoyé ✓ Le cas ${_patient!.uid} apparaît chez le médecin référent. La patiente recevra un rendez-vous, sans résultat médical.');
        continue;
      }
      if (r.startsWith('Corriger')) {
        await _askMeasures();
        return _result();
      }
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return AvatarChat(
      engine: _chat,
      showInput: true,
      inputHint: 'Ou tape le code / la valeur…',
      stageExtra: _measuresCard(),
    );
  }

  /// Les 5 mesures se remplissent sous l'avatar.
  Widget _measuresCard() => Container(
        padding: const EdgeInsets.all(12),
        decoration: insetDecoration(color: const Color(0xFFF3EAFF), radius: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(_patient == null ? 'Patiente : —' : 'Patiente : ${_patient!.uid}', style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
          const SizedBox(height: 6),
          for (var i = 0; i < FullaModel.k; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                Icon(_v[i] == null ? Icons.radio_button_unchecked_rounded : Icons.check_circle_rounded, size: 16, color: kCaravanePersona.color),
                const SizedBox(width: 6),
                Expanded(child: Text(FullaModel.labels[i], style: const TextStyle(fontSize: 12, color: NsColors.sub))),
                Text(_v[i] == null ? '—' : _fmt(_v[i]!), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: NsColors.ink)),
              ]),
            ),
        ]),
      );
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.p, required this.title, required this.color, required this.micros});
  final double p;
  final String title;
  final Color color;
  final int micros;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: insetDecoration(color: const Color(0xFFF7F0FF), radius: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color)),
          const SizedBox(height: 8),
          GlossBar(value: p.clamp(0.0, 1.0), color: color, height: 14),
          const SizedBox(height: 6),
          Text('score ${(p * 100).toStringAsFixed(1)} % · seuils ${(FullaModel.tLow * 100).toStringAsFixed(1)} % et ${(FullaModel.tHigh * 100).round()} % · ${(micros / 1000).toStringAsFixed(2)} ms',
              style: const TextStyle(fontSize: 12, color: NsColors.sub)),
        ]),
      );
}
