import 'package:flutter/material.dart';

import 'package:neuroscan/store.dart';
import 'package:neuroscan/widgets/chat_kit.dart';
import 'package:neuroscan/widgets/fx3d.dart';

/// Partie de Fatma — « Mes questions » devient une discussion avec l'avatar « Fatma ».
/// Elle répond aux questions simples sur le soin, et transmet le reste au médecin.
/// Jamais de score, jamais de diagnostic : des explications générales et douces.
const kFatmaPersona = ChatPersona(
  name: 'Fatma',
  role: 'Ton accompagnante soin\nplanète Soin',
  asset: 'assets/images/avatar_fatma.png',
  color: Color(0xFF6E8FD8),
  pitch: 1.05,
  bg: [Color(0xFFE6EEFF), Color(0xFFC9D8FF)],
);

const _kSuggestions = [
  'Mon plan de soin',
  'Mon rendez-vous',
  'La chimiothérapie ?',
  'La radiothérapie ?',
  'Les effets secondaires',
  'J’ai peur',
  'Écrire au médecin',
  'Mon formulaire',
];

/// Petite base de réponses générales (mots-clés sans accents → réponse).
const _kFaq = <(List<String>, List<String>)>[
  (
    ['chimio'],
    [
      'La chimiothérapie, ce sont des médicaments qui agissent sur les cellules malades dans tout le corps.',
      'On la reçoit par cures, souvent toutes les 2 à 3 semaines, à l’hôpital de jour. Ton médecin t’expliquera le rythme prévu pour toi.',
    ]
  ),
  (
    ['radio'],
    [
      'La radiothérapie envoie des rayons très ciblés sur le sein pour éliminer les cellules qui pourraient rester.',
      'Une séance dure quelques minutes et ne fait pas mal. Il y en a souvent plusieurs par semaine, pendant quelques semaines.',
    ]
  ),
  (
    ['hormon', 'comprime', 'tamoxif'],
    [
      'Quand la tumeur est sensible aux hormones, on peut donner un comprimé à prendre chaque jour, pendant plusieurs années.',
      'Il aide à éviter que la maladie revienne. Il ne faut pas l’arrêter sans en parler au médecin.',
    ]
  ),
  (
    ['operation', 'chirurg', 'opere', 'mastect'],
    [
      'L’opération enlève la boule, et parfois tout le sein. Le chirurgien choisit avec toi la solution la plus adaptée.',
      'Après, on surveille la cicatrice et le bras. Tu peux poser toutes tes questions au chirurgien avant.',
    ]
  ),
  (
    ['fievre', 'temperature'],
    [
      '⚠️ Si tu as plus de 38 °C pendant une chimiothérapie, appelle tout de suite ton médecin ou le SAMU au 190.',
      'C’est important : pendant la chimio, les défenses du corps peuvent être plus faibles.',
    ]
  ),
  (
    ['saign', 'respir', 'essouf', 'urgence', 'malaise'],
    ['⚠️ Si c’est en ce moment et que c’est fort, appelle le SAMU au 190 ou va aux urgences les plus proches.'],
  ),
  (
    ['cheveu', 'perruque', 'chauve'],
    [
      'Avec certaines chimiothérapies, les cheveux tombent. C’est temporaire : ils repoussent quelques semaines après la fin du traitement.',
      'Un foulard ou une perruque peuvent aider en attendant. Tu restes toi 💙',
    ]
  ),
  (
    ['effet', 'fatigue', 'nausee', 'vomi', 'secondaire'],
    [
      'Les effets les plus fréquents sont la fatigue, les nausées et la chute des cheveux pendant la chimio. Ils sont temporaires.',
      'Il existe des médicaments pour les soulager. Dis-le à ton médecin à chaque visite.',
      'Signe à ne pas laisser passer : une fièvre de plus de 38 °C → appelle tout de suite.',
    ]
  ),
  (
    ['manger', 'alimentation', 'nourriture', 'regime'],
    [
      'Mange varié, en petits repas si tu as des nausées, et bois de l’eau régulièrement.',
      'Il n’y a pas de régime miracle contre le cancer. Demande au médecin avant de prendre des plantes ou des compléments.',
    ]
  ),
  (
    ['peur', 'angoiss', 'stress', 'triste', 'pleur', 'seule'],
    [
      'C’est normal d’avoir peur. Tu n’es pas seule : l’équipe est là, et moi aussi 💙',
      'Parler à une personne de confiance aide beaucoup. Tu peux aussi demander à voir une psychologue à l’hôpital.',
      'Si tu veux, j’envoie un petit mot au médecin pour qu’il en parle avec toi.',
    ]
  ),
  (
    ['merci'],
    ['Avec plaisir 💙 Je suis là quand tu veux.'],
  ),
  (
    ['bonjour', 'salut', 'salam', 'coucou'],
    ['Bonjour 💙 Comment tu te sens aujourd’hui ?'],
  ),
];

class FatmaChat extends StatefulWidget {
  const FatmaChat({super.key, required this.patient, required this.onOpenPlan, required this.onOpenForm});
  final PatientRecord patient;
  final VoidCallback onOpenPlan, onOpenForm;

  @override
  State<FatmaChat> createState() => _FatmaChatState();
}

/// Même principe que l'avatar d'Emna : Fatma lit sa réponse pendant qu'elle s'écrit,
/// puis écoute la question suivante (micro), ou attend une bulle / un texte.
class _FatmaChatState extends State<FatmaChat> {
  final _chat = ChatEngine(kFatmaPersona);
  final _store = FullaStore.instance;
  bool _alive = true;

  PatientRecord get _p => widget.patient;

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

  Widget _btn(String label, VoidCallback onTap) => Align(
        alignment: Alignment.centerLeft,
        child: Pill3D(height: 42, color: kFatmaPersona.color, onTap: onTap, child: Text(label, style: const TextStyle(fontSize: 14))),
      );

  Future<void> _run() async {
    final name = _p.firstName.isNotEmpty ? ' ${_p.firstName}' : '';
    await _chat.say('Bonjour$name ! Moi c’est Fatma 💙 Je t’accompagne pendant ton soin.');
    final plan = _p.carePlan;
    if (plan != null && !plan.seenByPatient) {
      await _chat.say('Bonne nouvelle : ton médecin t’a préparé ton plan de soin 🌷', extra: _btn('Voir mon plan', widget.onOpenPlan));
    }
    await _chat.say('Pose-moi ta question à voix haute, écris-la, ou touche une bulle.');
    while (_alive) {
      final q = await _chat.ask(_kSuggestions, free: true, parse: (h) => h);
      if (!_alive) return;
      await _answer(q);
    }
  }

  Future<void> _answer(String text) async {
    final n = normChat(text);

    if (n.contains('plan')) {
      final plan = _p.carePlan;
      if (plan == null) {
        await _chat.say('Ton médecin prépare encore ton plan de soin. Je te préviendrai ici dès qu’il arrive 🌷');
      } else {
        await _chat.say('Ton plan de soin est prêt. Il est expliqué en douceur, étape par étape.', extra: _btn('Voir mon plan', widget.onOpenPlan));
      }
      return;
    }
    if (n.contains('rendez') || n.contains('rdv')) {
      final a = _p.appointment;
      await _chat.say(a == null
          ? 'Pas encore de rendez-vous : le médecin va le fixer bientôt. Tu le verras dans la planète Rendez-vous, et par SMS.'
          : 'Ton rendez-vous : le ${a.date} à ${a.hour}. Transport : ${a.transport} 🚐');
      return;
    }
    if (n.contains('formulaire')) {
      await _chat.say(_p.answers == null ? 'Ton formulaire n’est pas encore rempli. Emna va te poser quelques questions 🌸' : 'Ton formulaire est déjà chez le médecin. Emna peut t’aider à le reprendre 🌸',
          extra: _btn('Parler avec Emna', widget.onOpenForm));
      return;
    }
    if (n.contains('ecrire') || (n.contains('medecin') && n.length < 25)) {
      await _chat.say('Dis-moi ou écris ta question ✍️ Je la transmets à ton médecin avec ton code.');
      final q = await _chat.ask(const [], free: true, parse: (h) => h);
      if (!_alive) return;
      _send(q);
      await _chat.say('C’est envoyé au médecin ✓ Il te répondra au prochain rendez-vous.');
      return;
    }

    // questions générales
    for (final (keys, answers) in _kFaq) {
      if (keys.any(n.contains)) {
        for (final a in answers) {
          await _chat.say(a);
        }
        return;
      }
    }

    // pas trouvé → proposer de transmettre
    await _chat.say('Je ne veux pas te répondre au hasard 💙 Je peux envoyer ta question à ton médecin. On l’envoie ?');
    final r = await _chat.ask(const ['Oui, envoyer', 'Non merci']);
    if (!_alive) return;
    if (r.startsWith('Oui')) {
      _send(text);
      await _chat.say('C’est envoyé ✓ Le médecin te répondra au prochain rendez-vous.');
    } else {
      await _chat.say('D’accord 💙 Autre chose ?');
    }
  }

  void _send(String q) {
    _store.askQuestion(_p.uid, q);
    celebrate(context);
  }

  @override
  Widget build(BuildContext context) {
    final sent = _p.questions.length;
    return AvatarChat(
      engine: _chat,
      showInput: true,
      inputHint: 'Écris ta question à Fatma…',
      stageExtra: sent == 0
          ? null
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: insetDecoration(color: const Color(0xFFE9EFFF), radius: 18),
              child: Text('✉️ $sent question${sent > 1 ? 's' : ''} envoyée${sent > 1 ? 's' : ''} au médecin',
                  style: TextStyle(fontWeight: FontWeight.w800, color: darken(kFatmaPersona.color, 0.2))),
            ),
    );
  }
}
