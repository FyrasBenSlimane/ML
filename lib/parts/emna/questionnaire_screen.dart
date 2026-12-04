import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import 'package:neuroscan/store.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/chat_kit.dart';
import 'package:neuroscan/widgets/fx3d.dart';
import 'package:neuroscan/widgets/uid_badge.dart';
import 'package:neuroscan/widgets/day_header.dart';
import 'package:neuroscan/parts/emna/risk_model.dart';

/// Partie d'Emna — formulaire en conversation temps réel avec l'avatar « Emna ».
/// Emna lit chaque question pendant qu'elle s'écrit, puis écoute la réponse (micro), ou attend une bulle.
/// Chaque question = une variable du jeu de données BCSC (modèle de risque) ou du score d'Eisinger (héréditaire).
/// Aucun score n'est montré à la patiente.
const kEmnaPersona = ChatPersona(
  name: 'Emna',
  role: 'Ton guide dépistage\nplanète Mission',
  asset: 'assets/images/avatar_emna.png',
  color: NsColors.pink,
  pitch: 1.2,
  bg: [Color(0xFFFFE6F1), Color(0xFFFFBFD8)],
);

const _yn = ['Oui', 'Non', 'Je ne sais pas'];

class _Q {
  _Q(this.id, this.short, this.text, this.options, {this.parse, this.when, this.source = 'BCSC'});
  /// id = nom de la variable du dataset (ou de l'item Eisinger).
  final String id, short, text, source;
  final List<String> options;
  final String? Function(String heard)? parse;
  final bool Function(Map<String, String> a)? when;
}

String? _num(String h, double min, double max, String unit) {
  final n = numbersIn(h);
  if (n.isEmpty) return null;
  var v = n.first;
  if (unit == 'cm') {
    if (n.length >= 2 && n[0] == 1 && n[1] < 100) v = 100 + n[1]; // « 1 m 62 »
    if (v < 3) v *= 100; // « 1,62 »
  }
  if (v < min || v > max) return null;
  return '${v.round()} $unit';
}

final _plan = <_Q>[
  _Q('age', 'Âge', 'Quel âge as-tu ?', ['Moins de 30 ans', '30 à 39 ans', '40 à 49 ans', '50 à 59 ans', '60 à 69 ans', '70 ans ou plus'],
      parse: (h) => _num(h, 15, 110, 'ans')),
  _Q('boule', 'Boule ressentie', 'As-tu senti une petite boule, ou un changement, dans un sein ?', _yn, source: 'signal clinique'),
  _Q('first_degree_hx', 'Mère, sœur ou fille touchée', 'Ta mère, ta sœur ou ta fille a-t-elle eu un cancer du sein ?', _yn),
  _Q('fdr_age', 'Âge de la parente', 'À quel âge a-t-elle été malade ? Si plusieurs, la plus jeune.',
      ['Avant 30 ans', '30 à 39 ans', '40 à 49 ans', '50 à 70 ans', 'Après 70 ans', 'Je ne sais pas'],
      when: (a) => a['first_degree_hx'] == 'Oui', source: 'Eisinger'),
  _Q('autre_femme', 'Autre femme touchée', 'Une autre femme de ta famille, du même côté, a-t-elle eu un cancer du sein ? Une tante ou une grand-mère, par exemple.', _yn,
      source: 'Eisinger'),
  _Q('ovaire', 'Cancer de l’ovaire', 'Dans ta famille, quelqu’un a-t-il eu un cancer de l’ovaire ?', _yn, source: 'Eisinger'),
  _Q('homme', 'Homme touché', 'Un homme de ta famille a-t-il eu un cancer du sein ?', _yn, source: 'Eisinger'),
  _Q('brca', 'Mutation BRCA connue', 'Un test génétique a-t-il trouvé une mutation BRCA dans ta famille ?', _yn, source: 'Eisinger'),
  _Q('age_menarche', 'Premières règles', 'À quel âge as-tu eu tes premières règles ?', ['Avant 12 ans', '12 ou 13 ans', '14 ans ou plus', 'Je ne sais pas'], parse: (h) {
    final n = numbersIn(h);
    if (n.isEmpty) return null;
    return n.first < 12 ? 'Avant 12 ans' : (n.first < 14 ? '12 ou 13 ans' : '14 ans ou plus');
  }),
  _Q('age_first_birth', 'Premier enfant', 'As-tu des enfants ? Si oui, à quel âge as-tu eu le premier ?',
      ['Pas d’enfant', 'Avant 20 ans', '20 à 24 ans', '25 à 29 ans', '30 ans ou plus'], parse: (h) {
    final t = normChat(h);
    if (t.contains('pas d enfant') || t.contains('aucun') || t.startsWith('non')) return 'Pas d’enfant';
    final n = numbersIn(h);
    if (n.isEmpty) return null;
    final v = n.first;
    return v < 20 ? 'Avant 20 ans' : (v < 25 ? '20 à 24 ans' : (v < 30 ? '25 à 29 ans' : '30 ans ou plus'));
  }),
  _Q('menopaus', 'Ménopause', 'Tes règles se sont-elles arrêtées ? C’est la ménopause.',
      ['Non, j’ai encore mes règles', 'Oui, naturellement', 'Oui, après une opération', 'Je ne sais pas'], parse: (h) {
    final t = normChat(h);
    if (t.contains('operation') || t.contains('opere')) return 'Oui, après une opération';
    if (t.startsWith('non') || t.contains('encore')) return 'Non, j’ai encore mes règles';
    if (t.startsWith('oui') || t.contains('arrete')) return 'Oui, naturellement';
    return null;
  }),
  _Q('current_hrt', 'Traitement hormonal', 'Prends-tu un traitement hormonal pour la ménopause ?', _yn,
      when: (a) => (a['menopaus'] ?? '').startsWith('Oui')),
  _Q('poids', 'Poids', 'Combien pèses-tu, à peu près ?', ['Moins de 50 kg', '50 à 59 kg', '60 à 69 kg', '70 à 79 kg', '80 à 89 kg', '90 kg ou plus', 'Je ne sais pas'],
      parse: (h) => _num(h, 30, 250, 'kg')),
  _Q('taille', 'Taille', 'Et ta taille ?', ['Moins de 150 cm', '150 à 159 cm', '160 à 169 cm', '170 cm ou plus', 'Je ne sais pas'],
      parse: (h) => _num(h, 120, 210, 'cm')),
  _Q('biophx', 'Ponction ou biopsie avant', 'As-tu déjà eu une ponction ou une biopsie du sein ?', _yn),
];

class QuestionnaireScreen extends StatefulWidget {
  const QuestionnaireScreen({super.key});

  @override
  State<QuestionnaireScreen> createState() => _QuestionnaireScreenState();
}

class _QuestionnaireScreenState extends State<QuestionnaireScreen> {
  final _chat = ChatEngine(kEmnaPersona);
  final _store = FullaStore.instance;
  final Map<String, String> _a = {};
  int _asked = 0;
  bool _alive = true;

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

  int get _total => _plan.where((q) => q.when == null || q.when!(_a)).length;

  Future<void> _run() async {
    final p = _store.current;
    final name = (p?.firstName.isNotEmpty ?? false) ? ' ${p!.firstName}' : '';
    if (p?.answers != null) {
      await _chat.say('Re-bonjour$name ! 🌸 Tes réponses sont déjà chez le médecin.');
      await _chat.say('Quelque chose a changé depuis ? On peut tout reprendre ensemble.');
      final r = await _chat.ask(['Oui, on reprend', 'Non, tout va bien']);
      if (!_alive) return;
      if (r.startsWith('Non')) {
        await _chat.say('Parfait ! Prends bien soin de toi 💗');
        await _chat.ask(['Retour aux planètes']);
        if (mounted) Navigator.of(context).pop();
        return;
      }
    } else {
      await _chat.say('Bonjour$name ! Moi c’est Emna 🌸');
      await _chat.say('Je vais te poser quelques questions, une à la fois. Tu peux me répondre à voix haute, ou toucher une bulle.');
      await _chat.say('Tes réponses restent privées : seul le médecin les lit. On commence ?');
      await _chat.ask(['On commence !']);
    }
    if (!_alive) return;

    var go = true;
    while (go && _alive) {
      _a.clear();
      _asked = 0;
      for (final q in _plan) {
        if (!_alive) return;
        if (q.when != null && !q.when!(_a)) continue;
        await _chat.say(q.text);
        final r = await _chat.ask(q.options, parse: q.parse);
        if (!_alive) return;
        HapticFeedback.selectionClick();
        setState(() {
          _a[q.id] = r;
          _asked++;
        });
        // quelques réactions douces (pas à chaque fois : la conversation reste fluide)
        if (q.id == 'boule' && r == 'Oui') await _chat.say('Merci de me le dire, tu as bien fait. Le médecin va regarder ça avec toi 💗');
        if (q.id == 'first_degree_hx' && r == 'Oui') await _chat.say('Merci, c’est important pour le médecin.');
        if (q.id == 'brca') await _chat.say('Plus que quelques questions sur toi 🌷');
      }
      await _chat.say('Voilà ce que tu m’as dit. On l’envoie au médecin ?', extra: _SummaryCard(answers: Map.of(_a)));
      final r = await _chat.ask(['Envoyer au médecin 💌', 'Recommencer']);
      go = r.startsWith('Recommencer');
    }
    if (!_alive) return;
    _send();
    await _chat.say('C’est envoyé ! 💌');
    await _chat.say('Le médecin va lire tes réponses et t’enverra un message. Tu le verras en haut de l’écran des planètes 💌');
    await _chat.ask(['Retour aux planètes']);
    if (mounted) Navigator.of(context).pop();
  }

  void _send() {
    final uid = _store.currentUid;
    if (uid == null) return;
    final (score, txt) = eisinger(_a);
    final codes = bcscCodes(_a);
    _store.saveAnswers(uid, [
      for (final q in _plan)
        if (_a.containsKey(q.id)) (q.short, _a[q.id]!),
      ('Score d’Eisinger (simplifié)', '$score · $txt'),
      ('Profil de risque (BCSC)', () {
        final p = FullaRiskModel.predict(codes);
        return '${(p * 100).toStringAsFixed(1)} % · ×${FullaRiskModel.rr(p).toStringAsFixed(1)} la moyenne · ${FullaRiskModel.tierLabel(FullaRiskModel.tier(p))}';
      }()),
      ('Variables BCSC', codes.entries.map((e) => '${e.key}=${e.value}').join(' ')),
    ]);
    celebrate(context);
  }

  @override
  Widget build(BuildContext context) {
    final uid = _store.currentUid ?? '—';
    return Scaffold(
      body: Aurora(
        base: const [Color(0xFFFFEEF6), Color(0xFFF1E1FF)],
        blobs: const [Color(0xFFFFC2DC), Color(0xFFE6CCFF), Color(0xFFFFD6E8), Color(0xFFFFE9F2)],
        child: SafeArea(
          child: Column(children: [
            // en-tête jour / nuit (même que l'espace médecin)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: DayHeader(who: _store.current?.firstName ?? '', height: 130, radius: 24),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
              child: Row(children: [
                IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded, color: NsColors.ink)),
                const Flexible(
                  child: Text('Mon formulaire · avec Emna', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: NsColors.ink)),
                ),
                const Spacer(),
                UidBadge(uid: uid),
              ]),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: AvatarChat(engine: _chat, stageExtra: _progress(), inputHint: 'Ou écris ta réponse…'),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _progress() {
    final t = _total;
    return SizedBox(
      width: 220,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        GlossBar(value: t == 0 ? 0 : (_asked / t).clamp(0.0, 1.0), height: 12),
        const SizedBox(height: 4),
        Text('$_asked / $t réponses', style: const TextStyle(fontSize: 12, color: NsColors.sub, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

/// Récapitulatif dans la bulle d'Emna.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.answers});
  final Map<String, String> answers;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: insetDecoration(color: const Color(0xFFFFF0F6), radius: 18),
        child: Column(children: [
          for (final q in _plan)
            if (answers.containsKey(q.id))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Expanded(child: Text(q.short, style: const TextStyle(color: NsColors.sub, fontWeight: FontWeight.w600))),
                  const SizedBox(width: 8),
                  Flexible(child: Text(answers[q.id]!, textAlign: TextAlign.right, style: const TextStyle(color: NsColors.ink, fontWeight: FontWeight.w800))),
                ]),
              ),
        ]),
      );
}
