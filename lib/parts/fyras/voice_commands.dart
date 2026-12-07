// PARTIE FYRAS — « Équilibre Live » : ce que le médecin dit → commandes.
// Une phrase peut contenir plusieurs valeurs et commandes, dans n'importe quel ordre :
// « patiente Amel, glycémie 100, insuline 9,7… et si la glycémie passe à 85, inscris-la, enregistre ».
import 'package:neuroscan/widgets/chat_kit.dart' show normChat;

/// Les cartes de la console.
enum LiveCard { valeurs, profil, poids, etsi, objectifs, apercu, suivi }

sealed class Cmd {
  const Cmd();
}

/// Valeur mesurée (le bilan réel).
final class SetValue extends Cmd {
  const SetValue(this.feature, this.value);
  final String feature;
  final double value;
  @override
  String toString() => 'set $feature=$value';
}

/// « Et si… » / « objectif… » : simulation seulement, jamais enregistrée.
final class Simulate extends Cmd {
  const Simulate(this.feature, this.value);
  final String feature;
  final double value;
  @override
  String toString() => 'sim $feature=$value';
}

final class PickPatient extends Cmd {
  const PickPatient(this.who);
  final String who; // prénom (minuscules, sans accents) ou code FUL-XXXX
  @override
  String toString() => 'patient $who';
}

final class Programme extends Cmd {
  const Programme(this.on);
  final bool on;
  @override
  String toString() => 'programme $on';
}

final class ShowCard extends Cmd {
  const ShowCard(this.card, {this.show = true});
  final LiveCard card;
  final bool show;
  @override
  String toString() => '${show ? 'show' : 'hide'} ${card.name}';
}

final class Save extends Cmd {
  const Save();
  @override
  String toString() => 'save';
}

final class Reset extends Cmd {
  const Reset();
  @override
  String toString() => 'reset';
}

final class Why extends Cmd {
  const Why();
  @override
  String toString() => 'why';
}

/// Visite guidée : carte par carte, le métier et l'objectif de Fyras.
final class Tour extends Cmd {
  const Tour();
  @override
  String toString() => 'tour';
}

final class Next extends Cmd {
  const Next();
  @override
  String toString() => 'next';
}

final class StopTour extends Cmd {
  const StopTour();
  @override
  String toString() => 'stop';
}

/// Retour aux valeurs réelles (annule les « et si »).
final class ClearSim extends Cmd {
  const ClearSim();
  @override
  String toString() => 'real';
}

const _features = {
  'glycemie': 'Glucose', 'glucose': 'Glucose', 'sucre': 'Glucose', 'glycemia': 'Glucose',
  'insuline': 'Insulin', 'insulinemie': 'Insulin', 'insulin': 'Insulin',
  'resistine': 'Resistin', 'resistin': 'Resistin', 'resiste': 'Resistin', 'resistance': 'Resistin', 'resisting': 'Resistin', 'resistant': 'Resistin', // Chrome entend parfois « résiste-t-il »
  'imc': 'BMI', 'bmi': 'BMI',
};
const _cards = {
  'valeurs': LiveCard.valeurs, 'valeur': LiveCard.valeurs, 'bilan': LiveCard.valeurs,
  'profil': LiveCard.profil, 'score': LiveCard.profil,
  'poids': LiveCard.poids, 'pese': LiveCard.poids, 'explication': LiveCard.poids,
  'simulation': LiveCard.etsi, 'courbe': LiveCard.etsi,
  'objectifs': LiveCard.objectifs, 'objectif': LiveCard.objectifs,
  'apercu': LiveCard.apercu, 'message': LiveCard.apercu,
  'suivi': LiveCard.suivi, 'historique': LiveCard.suivi,
};
const _showVerbs = {'montre', 'montrer', 'affiche', 'afficher', 'ouvre', 'ouvrir', 'voir'};
const _hideVerbs = {'ferme', 'fermer', 'cache', 'cacher', 'masque', 'enleve'};
const _saveWords = {'enregistre', 'enregistrer', 'valide', 'valider', 'sauvegarde', 'sauvegarder'};
const _resetWords = {'recommence', 'recommencer', 'efface', 'effacer', 'reinitialise', 'nouvelle'};
const _tourWords = {'explique', 'expliquer', 'visite', 'tutoriel', 'tuto', 'guide', 'presente', 'presentation'};
const _nextWords = {'suivant', 'suivante', 'continue', 'ensuite'};
const _stopWords = {'stop', 'arrete', 'termine'};
const _enrolWords = {'inscris', 'inscrire', 'inscrit', 'inscrite', 'inscription'};

/// Mot d'éveil : « Hey Doctor », « Doctor », « Docteur ». Renvoie la suite de la phrase ('' si le mot seul),
/// ou null s'il n'a pas été dit (la phrase est alors ignorée).
String? afterWake(String heard) {
  final m = RegExp(r'\b(doctor|docteur|doc)\b[\s,!.:]*', caseSensitive: false).firstMatch(heard);
  return m == null ? null : heard.substring(m.end).trim();
}

List<Cmd> parseCommands(String heard) {
  final out = <Cmd>[];
  var s = heard.toLowerCase();
  // code patiente d'abord (il contient des chiffres) : « FUL-NA9D », « ful na9d »
  final code = RegExp(r'ful[\s-]*([a-z0-9]{4})\b').firstMatch(s);
  if (code != null) {
    out.add(PickPatient('FUL-${code[1]!.toUpperCase()}'));
    s = s.replaceRange(code.start, code.end, ' ');
  }
  // décimales dites ou écrites : « 9,7 », « 9 virgule 7 »
  s = s.replaceAllMapped(RegExp(r'(\d)\s*(?:,|virgule)\s*(\d)'), (m) => '${m[1]}.${m[2]}');
  final t = <String>[
    for (final m in RegExp(r'\d+(?:\.\d+)?|[^\s\d.,;:!?«»"()]+').allMatches(s))
      if (RegExp(r'^\d').hasMatch(m[0]!)) m[0]! else ...normChat(m[0]!).split(RegExp(r"[\s']")).where((w) => w.isNotEmpty),
  ];

  double? numberAfter(int i) {
    for (var j = i + 1; j < t.length && j <= i + 4; j++) {
      final d = double.tryParse(t[j]);
      if (d != null) return d;
      if (t[j] == 'cent' || (t[j] == 'sans' && j == i + 1)) return 100; // « glycémie cent » est souvent transcrit « glycémie sans »
      if (_features.containsKey(t[j])) return null; // un autre marqueur commence : pas de valeur pour celui-ci
    }
    return null;
  }

  var sim = false;
  for (var i = 0; i < t.length; i++) {
    final w = t[i];
    final prev = i > 0 ? t[i - 1] : '';
    final next = i + 1 < t.length ? t[i + 1] : '';
    if (_showVerbs.contains(w) || _hideVerbs.contains(w)) {
      for (var j = i + 1; j < t.length && j <= i + 3; j++) {
        final c = t[j] == 'et' && j + 1 < t.length && t[j + 1] == 'si' ? LiveCard.etsi : _cards[t[j]];
        if (c != null) {
          out.add(ShowCard(c, show: _showVerbs.contains(w)));
          i = j;
          break;
        }
      }
      continue;
    }
    if ((w == 'si' && prev == 'et') || w == 'objectif' || w == 'simule' || w == 'imagine') {
      sim = true;
    } else if (_features[w] case final f?) {
      final n = numberAfter(i);
      if (n != null) out.add(sim ? Simulate(f, n) : SetValue(f, n));
    } else if (w == 'patiente' && next.isNotEmpty && double.tryParse(next) == null && !_features.containsKey(next)) {
      if (code == null) out.add(PickPatient(next));
      i++;
    } else if (_enrolWords.contains(w)) {
      out.add(const Programme(true));
    } else if (w == 'desinscris' || (w == 'programme' && (prev == 'sans' || (prev == 'de' && i > 1 && t[i - 2] == 'pas')))) {
      out.add(const Programme(false));
    } else if (_saveWords.contains(w)) {
      out.add(const Save());
    } else if (_resetWords.contains(w)) {
      out.add(const Reset());
    } else if (w == 'pourquoi') {
      out.add(const Why());
    } else if (_tourWords.contains(w) || (w == 'marche' && prev == 'ca' && i > 1 && t[i - 2] == 'comment')) {
      out.add(const Tour());
    } else if (_nextWords.contains(w)) {
      out.add(const Next());
    } else if (_stopWords.contains(w)) {
      out.add(const StopTour());
    } else if (w == 'reel' || w == 'reelles' || w == 'annule') {
      out.add(const ClearSim());
    }
  }
  return out;
}
