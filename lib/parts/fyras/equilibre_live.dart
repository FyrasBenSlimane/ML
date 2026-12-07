import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:neuroscan/parts/fyras/equilibre_screen.dart';
import 'package:neuroscan/parts/fyras/fyras_model.dart';
import 'package:neuroscan/parts/fyras/voice_commands.dart';
import 'package:neuroscan/store.dart';
import 'package:neuroscan/widgets/chat_kit.dart' show normChat;
import 'package:neuroscan/widgets/speech.dart';

/// PARTIE FYRAS — « Équilibre Live » (espace médecin) : la console vocale.
/// Le médecin parle (ou tape) ; les cartes du modèle de Fyras apparaissent, se mettent à jour et se rangent
/// d'elles-mêmes autour du noyau d'écoute. La dernière carte touchée prend la place centrale.
/// Même modèle, mêmes règles que le panneau classique : aide à la prévention, jamais un diagnostic.
const _mint = Color(0xFF5EE6B0);
const _violet = Color(0xFFB79CFF);
const _rose = Color(0xFFFF7BAC);
const _bg = [Color(0xFF0E0618), Color(0xFF1C0F2E), Color(0xFF0B1F1A)];
const _ink = Color(0xFFF4ECFF);
const _sub = Color(0xFFB9A8CC);

const _titles = {
  LiveCard.valeurs: ('Bilan', Icons.bloodtype_rounded),
  LiveCard.profil: ('Profil', Icons.donut_large_rounded),
  LiveCard.poids: ('Ce qui pèse', Icons.bar_chart_rounded),
  LiveCard.etsi: ('Et si…', Icons.show_chart_rounded),
  LiveCard.objectifs: ('Objectifs', Icons.flag_rounded),
  LiveCard.apercu: ('Aperçu patiente', Icons.favorite_rounded),
  LiveCard.suivi: ('Suivi 3 mois', Icons.timeline_rounded),
};

/// Visite guidée : une carte à la fois, mise en lumière, avec le métier et l'objectif de Fyras (FICHE_FYRAS.md).
const _tourSteps = <(LiveCard?, String)>[
  (null, 'Bienvenue dans Fulla Équilibre, la partie de Fyras. Son métier : la prévention par le bilan sanguin, chez les femmes vues par la caravane. '
      'Un parcours complet et indépendant : il ne décide d’aucune mammographie.'),
  (LiveCard.valeurs, 'Étape 1, le bilan. L’agente fait une prise de sang. On garde quatre marqueurs : IMC, glycémie, insuline et résistine. '
      'Dis-les en une seule phrase, dans n’importe quel ordre.'),
  (LiveCard.profil, 'Étape 2, le profil. Un réseau de neurones, entraîné sur 116 femmes de Coimbra, donne un score. '
      'Au-dessus du seuil de 0,47 : à surveiller. Sinon : habituel. Ce n’est jamais un diagnostic.'),
  (LiveCard.poids, 'Étape 3, ce qui pèse. Pour cette femme, on voit quel marqueur la rapproche du profil des patientes atteintes. Dis « pourquoi » pour l’entendre.'),
  (LiveCard.etsi, 'Étape 4, et si. On baisse un levier modifiable, la glycémie ou l’insuline, et la courbe montre quand le score passe sous le seuil. '
      'Dis par exemple : et si glycémie 85.'),
  (LiveCard.objectifs, 'Étape 5, les objectifs. Un seul levier suffit. L’IMC n’est pas proposé, il va dans le mauvais sens dans ces données. L’âge n’est jamais un levier.'),
  (LiveCard.apercu, 'Étape 6, la décision du médecin : inscrire ou non au programme Fulla Équilibre. '
      'La patiente reçoit un message doux et ses objectifs, jamais de score ni le mot risque.'),
  (LiveCard.suivi, 'Étape 7, le contrôle à 3 mois. Une prise de sang varie d’un jour à l’autre. Le score a été rendu robuste au bruit du labo par un plan de Taguchi : '
      'un écart de plus de 0,26 est un vrai changement, en dessous c’est du bruit.'),
  (null, 'Voilà l’objectif de Fyras : un score robuste, des leviers modifiables, et un suivi qui distingue le vrai progrès du bruit. '
      'À toi : appelle-moi, puis donne les valeurs.'),
];

/// femme de démonstration du notebook (profil médian « à surveiller »), pour la visite
const _demo = {'BMI': 31.6, 'Glucose': 100.0, 'Insulin': 9.7, 'Resistin': 29.6};

class EquilibreLive extends StatefulWidget {
  const EquilibreLive({super.key, this.onExit});
  final VoidCallback? onExit;

  @override
  State<EquilibreLive> createState() => _EquilibreLiveState();
}

class _EquilibreLiveState extends State<EquilibreLive> with TickerProviderStateMixin {
  final _store = FullaStore.instance;
  final _text = TextEditingController();
  final _focus = FocusNode();
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();
  late final _float = AnimationController(vsync: this, duration: const Duration(seconds: 7))..repeat();

  final _v = <String, double>{}; // valeurs mesurées
  final _sim = <String, double>{}; // « et si »
  String? _uid;
  bool? _programme; // null = proposé par le modèle
  bool _saved = false;
  final _order = <LiveCard>[]; // la plus récente en premier
  final _hidden = <LiveCard>{};
  String _heard = '';
  String _reply = 'Dis « glycémie 100, insuline 9,7, résistine 29,6, IMC 31,6 ».';
  bool _mic = false, _listening = false, _speaking = false, _mute = false;
  DateTime _speakingUntil = DateTime(0); // filet : Chrome n'envoie pas toujours « fin de phrase »
  Timer? _watchdog;
  Timer? _silence; // fin de phrase automatique après un court silence
  String _partial = '';
  int _silentRuns = 0;
  String _lastSaid = ''; // pour reconnaître l'écho de sa propre voix dans le micro
  DateTime _saidEnd = DateTime(0); // écoutes de suite où Chrome n'a reçu aucun son // phrase en cours (pas encore finale)
  bool _wake = true; // il faut dire « Docteur » / « Doctor » avant une commande (micro toujours ouvert)
  DateTime? _armedUntil; // « Docteur » seul → la phrase suivante est écoutée
  int? _tour; // étape de la visite guidée
  int _tourGen = 0;
  final _hover = <LiveCard>{};
  // assistant de saisie (« Docteur ») : il demande la patiente puis chaque valeur, une à une
  String? _asking; // 'patient' ou la variable demandée ; null = pas de saisie guidée
  bool _skipPatient = false;
  static const _askOrder = ['Glucose', 'Insulin', 'Resistin', 'BMI'];
  static const _keyword = {'Glucose': 'glycémie', 'Insulin': 'insuline', 'Resistin': 'résistine', 'BMI': 'IMC'};
  LiveCard? get _tourCard => _tour == null ? null : _tourSteps[_tour!].$1;

  @override
  void initState() {
    super.initState();
    // gardien : si l'écoute s'est arrêtée sans prévenir, on la relance ; une voix « bloquée » est libérée
    _watchdog = Timer.periodic(const Duration(milliseconds: 1500), (_) {
      if (!mounted) return;
      if (_speaking && DateTime.now().isAfter(_speakingUntil)) _speaking = false;
      if (_mic && !_listening && (_wake || !_speaking)) _listen();
    });
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    _silence?.cancel();
    _mic = false;
    stopListening();
    stopSpeaking();
    _pulse.dispose();
    _float.dispose();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  // ------------------------------------------------ état dérivé
  PatientRecord? get _patient => _uid == null ? null : _store.byUid(_uid!);
  bool get _complete => FyrasModel.invalid(_v) == null;
  Map<String, double> get _now => {..._v, ..._sim};
  double get _measured => FyrasModel.predict(_v);
  bool get _prog => _programme ?? FyrasModel.aSurveiller(_measured);
  List<Bilan> get _bilans => Bilan.listFrom(_patient?.bilans);

  Set<LiveCard> get _available => {
        if (_v.isNotEmpty || _uid != null) LiveCard.valeurs,
        if (_complete) ...[LiveCard.profil, LiveCard.poids, LiveCard.apercu],
        if (_complete && FyrasModel.aSurveiller(_measured)) ...[LiveCard.etsi, LiveCard.objectifs],
        if (_bilans.isNotEmpty) LiveCard.suivi,
        if (_tourCard != null) _tourCard!,
      };

  List<LiveCard> get _visible {
    final a = _available.difference(_hidden);
    return [..._order.where(a.contains), ...LiveCard.values.where((c) => a.contains(c) && !_order.contains(c))];
  }

  void _bump(LiveCard c) {
    _order
      ..remove(c)
      ..insert(0, c);
  }

  // ------------------------------------------------ commandes
  void _run(String heard) {
    final cmds = parseCommands(heard);
    debugPrint('[Equilibre] commande « $heard » → $cmds');
    if (cmds.isEmpty) {
      _say('Je n’ai pas compris. Exemple : « glycémie 100 » ou « et si glycémie 85 ».');
      return;
    }
    final said = <String>[];
    int? goTo; // visite : étape à lancer
    var stopTour = false;
    setState(() {
      for (final c in cmds) {
        switch (c) {
          case SetValue(:final feature, :final value):
            final (lo, hi) = FyrasModel.ranges[feature]!; // même contrôle de saisie que FyrasModel.invalid
            if (value < lo || value > hi) {
              said.add('${FyrasModel.labels[feature]} : entre ${lo.toStringAsFixed(0)} et ${hi.toStringAsFixed(0)}.');
              continue;
            }
            _v[feature] = value;
            _sim.remove(feature);
            _saved = false;
            _bump(LiveCard.valeurs);
          case Simulate(:final feature, :final value):
            if (!_complete) {
              said.add('Donne d’abord les 4 valeurs.');
              continue;
            }
            _sim[feature] = value;
            _bump(LiveCard.etsi);
            final s = FyrasModel.predict(_now);
            said.add('Avec ${FyrasModel.labels[feature]!.toLowerCase()} ${_fmt(value)} : ${FyrasModel.aSurveiller(s) ? 'toujours à surveiller' : 'profil habituel'}.');
          case ClearSim():
            _sim.clear();
            said.add('Retour aux valeurs mesurées.');
          case PickPatient(:final who):
            final p = _find(who);
            if (p == null) {
              said.add('Je ne trouve pas la patiente $who.');
            } else {
              _uid = p.uid;
              _saved = false;
              _bump(_bilans.isEmpty ? LiveCard.valeurs : LiveCard.suivi);
              said.add('Patiente ${p.firstName.isEmpty ? p.uid : p.firstName}.');
            }
          case Programme(:final on):
            _programme = on;
            _bump(LiveCard.apercu);
            said.add(on ? 'Inscrite au programme.' : 'Pas de programme.');
          case ShowCard(:final card, :final show):
            show ? _hidden.remove(card) : _hidden.add(card);
            if (show) _bump(card);
          case Why():
            _hidden.remove(LiveCard.poids);
            _bump(LiveCard.poids);
            if (_complete) said.add(_why());
          case Save():
            said.add(_save());
          case Tour():
            if (!_complete) _v.addAll(_demo); // la visite a besoin de valeurs : la femme de démonstration
            goTo = 0;
          case Next():
            goTo = (_tour ?? -1) + 1;
          case StopTour():
            stopTour = true;
          case Reset():
            _v.clear();
            _sim.clear();
            _programme = null;
            _saved = false;
            _order.clear();
            _hidden.clear();
            said.add('On recommence.');
        }
      }
      final gotValues = cmds.any((c) => c is SetValue);
      if (gotValues) {
        if (_complete) {
          _bump(LiveCard.profil);
          said.add(_verdict());
        } else {
          final miss = [for (final f in FyrasModel.features) if (!_v.containsKey(f)) FyrasModel.labels[f]!.toLowerCase()];
          said.add('Il manque : ${miss.join(', ')}.');
        }
      }
    });
    if (stopTour) {
      _endTour(said.isEmpty ? 'Visite arrêtée.' : said.join(' '));
    } else if (goTo != null) {
      _tourStep(goTo!);
    } else if (said.isNotEmpty) {
      _say(said.join(' '));
    }
  }

  // ------------------------------------------------ visite guidée
  void _tourStep(int i) {
    _asking = null;
    debugPrint('[Equilibre] visite étape $i ← ${StackTrace.current.toString().split('\n').skip(1).take(3).join(' | ')}');
    if (i >= _tourSteps.length) return _endTour('Fin de la visite.');
    final gen = ++_tourGen;
    stopSpeaking();
    setState(() {
      _tour = i;
      final c = _tourSteps[i].$1;
      if (c != null) {
        _hidden.remove(c);
        _bump(c);
      }
    });
    _say(_tourSteps[i].$2, then: () {
      Future.delayed(const Duration(milliseconds: 700), () {
        if (mounted && gen == _tourGen && _tour == i) _tourStep(i + 1);
      });
    });
  }

  void _endTour(String msg) {
    _tourGen++;
    stopSpeaking();
    setState(() => _tour = null);
    _say(msg);
  }

  PatientRecord? _find(String who) {
    if (who.startsWith('FUL-')) return _store.byUid(who);
    for (final p in _store.patients) {
      if (normChat(p.firstName) == who || p.uid.toLowerCase() == who) return p;
    }
    return null;
  }

  String _verdict() {
    final s = _measured;
    if (!FyrasModel.aSurveiller(s)) return 'Profil habituel.';
    final obj = FyrasModel.objectifs(_v);
    if (obj.isEmpty) return 'À surveiller. Aucun levier seul ne suffit : suivi habituel.';
    final e = obj.entries.first;
    return 'À surveiller. ${FyrasModel.labels[e.key]} : viser ${_fmt(e.value)}.';
  }

  String _why() {
    final top = FyrasModel.poids(_v).entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return 'Ce qui pèse le plus : ${FyrasModel.labels[top.first.key]!.toLowerCase()}, puis ${FyrasModel.labels[top[1].key]!.toLowerCase()}.';
  }

  String _save() {
    if (!_complete) return 'Il faut les 4 valeurs avant d’enregistrer.';
    final p = _patient;
    if (p == null) return 'Choisis d’abord une patiente : dis « patiente » et son prénom.';
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final b = Bilan(date: today, values: Map.of(_v), score: _measured, programme: _prog);
    _store.saveBilans(p.uid, b.addTo(p.bilans));
    _saved = true;
    _bump(LiveCard.suivi);
    return 'Bilan enregistré. Elle le verra sur la Planète Menthe, sans score.';
  }

  static String _fmt(double x) => x == x.roundToDouble() ? x.toStringAsFixed(0) : x.toStringAsFixed(1);

  // ------------------------------------------------ voix
  void _say(String text, {VoidCallback? then}) {
    setState(() => _reply = text);
    _lastSaid = text;
    _saidEnd = DateTime.now().add(Duration(milliseconds: text.length * 70)); // estimation, corrigée à la fin réelle
    if (_mute) {
      if (then != null) Future.delayed(Duration(milliseconds: (text.length * 55).clamp(2500, 9000)), then);
      return;
    }
    _speaking = true;
    _speakingUntil = DateTime.now().add(Duration(milliseconds: text.length * 80 + 2000));
    // avec le mot d'éveil, le micro reste ouvert : sa propre voix est ignorée, « Docteur » l'interrompt
    if (!_wake) stopListening();
    speakNow(cleanForSpeech(text), pitch: 1.0, onEnd: () {
      if (!mounted) return;
      _speaking = false;
      _saidEnd = DateTime.now();
      if (_mic && !_listening) _listen();
      then?.call();
    });
  }

  /// « Docteur » pendant que l'app parle : elle se tait et écoute (la visite se met en pause).
  void _bargeIn() {
    _tourGen++; // annule l'enchaînement automatique de la visite
    stopSpeaking();
    setState(() {
      _speaking = false;
      _reply = 'Oui ? Je t’écoute…';
    });
  }

  /// Écho : pendant qu'elle parle ou dans les 4 s qui suivent, une phrase faite surtout de ses propres mots est sa voix.
  bool _isEcho(String t) {
    if (!_speaking && DateTime.now().difference(_saidEnd) > const Duration(seconds: 4)) return false;
    final heard = normChat(t).split(' ').where((w) => w.length > 1).toList();
    if (heard.isEmpty) return true;
    final said = normChat(_lastSaid).split(' ').toSet();
    return heard.where(said.contains).length / heard.length >= 0.6;
  }

  /// Phrase finale entendue au micro : avec le mot d'éveil, seules les phrases « Docteur … » comptent.
  void _heardFinal(String t) {
    if (_asking != null) {
      _armedUntil = DateTime.now().add(const Duration(seconds: 8));
      return _answer(afterWake(t) ?? t);
    }
    if (!_wake) return _run(t);
    final rest = afterWake(t);
    final armed = _armedUntil != null && DateTime.now().isBefore(_armedUntil!);
    if (rest == null && !armed) {
      setState(() {
        _heard = t;
        _reply = 'Ignoré : commence par « Docteur ». (Ou coupe le mot d’éveil en haut.)';
      });
      return;
    }
    if (rest != null && rest.isEmpty) {
      _armedUntil = DateTime.now().add(const Duration(seconds: 8));
      if (!_complete && _tour == null) return _startIntake(); // il manque des valeurs : l'assistant les demande
      setState(() => _reply = 'Oui ? Je t’écoute…');
      return;
    }
    // conversation : après « Docteur », les phrases suivantes comptent aussi tant qu'on parle
    // (Chrome coupe la dictée à chaque pause) ; 8 s de silence → retour au mot d'éveil
    _armedUntil = DateTime.now().add(const Duration(seconds: 8));
    _run(rest ?? t);
  }

  /// Le noyau : pendant qu'on parle, un tap clôt la phrase (elle est traitée tout de suite) ; sinon il ouvre / ferme le micro.
  void _tapCore() {
    if (_mic && _listening && _partial.isNotEmpty) {
      debugPrint('[Equilibre] fin de phrase demandée (tap)');
      _silence?.cancel();
      finishListening();
      return;
    }
    _toggleMic();
  }

  void _toggleMic() {
    debugPrint('[Equilibre] noyau touché · canListen=$canListen');
    if (!canListen) {
      setState(() => _reply = 'Le micro n’est pas disponible ici (utilise Chrome) : tape la phrase en bas.');
      return;
    }
    setState(() => _mic = !_mic);
    _mic ? _listen() : stopListening();
  }

  void _listen() {
    if (!_mic || (_speaking && !_wake)) return;
    setState(() => _listening = true);
    debugPrint('[Equilibre] micro : écoute démarrée (wake=$_wake, parle=$_speaking)');
    startListening(
      onResult: (t, fin) {
        if (!mounted) return;
        debugPrint('[Equilibre] entendu${fin ? ' (final)' : ''} : $t');
        _silentRuns = 0;
        final woke = _wake && afterWake(t) != null;
        if (_speaking) {
          if (!woke) return; // c'est sa propre voix (ou du bruit) : on ignore
          _bargeIn();
        }
        // phrase en cours : si plus aucun mot pendant 1,3 s, on la clôt nous-mêmes (Chrome attend parfois longtemps)
        _partial = fin ? '' : t;
        _silence?.cancel();
        if (!fin) _silence = Timer(const Duration(milliseconds: 1300), finishListening);
        setState(() => _heard = t);
        if (fin && afterWake(t) == null && _isEcho(t)) {
          debugPrint('[Equilibre] écho ignoré : $t');
          setState(() => _heard = '');
          return;
        }
        if (fin && t.trim().isNotEmpty) _heardFinal(t);
      },
      onEnd: () {
        if (!mounted) return;
        debugPrint('[Equilibre] micro : fin de l’écoute');
        setState(() => _listening = false);
        if (_mic && (_wake || !_speaking)) _listen(); // écoute continue (le gardien rattrape les ratés)
      },
      onError: (e) {
        if (!mounted) return;
        debugPrint('[Equilibre] micro : ERREUR $e');
        if (e == 'not-allowed' || e == 'service-not-allowed') {
          setState(() => _mic = false);
          _say('Le micro est refusé : autorise-le dans Chrome, ou tape la phrase.');
        } else if (e == 'audio-capture') {
          setState(() => _reply = 'Aucun micro détecté.');
        } else if (e == 'no-speech' && ++_silentRuns >= 2) {
          // Chrome ouvre le micro mais ne reçoit que du silence : mauvais micro choisi, ou pris par un autre onglet / appli
          setState(() => _reply = 'Je n’entends aucun son. Vérifie le micro choisi dans Chrome (icône 🎙 de la barre d’adresse) '
              'et qu’aucun autre onglet ne l’utilise.');
        } // no-speech, aborted, network : onEnd suit, l'écoute repart toute seule
      },
    );
  }

  void _submit() {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    _text.clear();
    _focus.requestFocus(); // on enchaîne les phrases sans recliquer
    setState(() => _heard = t);
    _asking != null ? _answer(t) : _run(t);
  }

  // ------------------------------------------------ assistant de saisie
  void _startIntake() {
    setState(() {
      _skipPatient = false;
      _hidden.remove(LiveCard.valeurs);
      _bump(LiveCard.valeurs);
    });
    _askNext(hello: true);
  }

  /// Pose la question suivante (patiente, puis la 1re valeur manquante) ; à la fin, donne le verdict.
  void _askNext({bool hello = false}) {
    final hi = hello ? 'Bonjour. ' : '';
    if (_uid == null && !_skipPatient && _store.patients.isNotEmpty) {
      setState(() => _asking = 'patient');
      return _say('${hi}Pour quelle patiente ? Dis son prénom.');
    }
    final f = _askOrder.where((x) => !_v.containsKey(x)).firstOrNull;
    if (f == null) {
      setState(() {
        _asking = null;
        _bump(LiveCard.profil);
      });
      return _say('${_verdict()} Tu peux dire : et si, pourquoi, ou enregistre.');
    }
    setState(() => _asking = f);
    _say('$hi${FyrasModel.labels[f]} ?');
  }

  /// Réponse à la question posée : un nombre suffit (« 100 », « 9 virgule 7 », « cent ») ; une phrase complète marche aussi.
  void _answer(String t) {
    final cmds = parseCommands(t);
    if (cmds.any((c) => c is StopTour || c is Reset)) {
      setState(() => _asking = null);
      return _run(t);
    }
    if (_asking == 'patient') {
      final words = normChat(t).split(' ').toSet();
      final p = _store.patients.where((p) => p.firstName.isNotEmpty && words.contains(normChat(p.firstName))).firstOrNull;
      if (p != null || cmds.any((c) => c is PickPatient)) {
        if (p != null) setState(() => _uid = p.uid);
        if (p == null) _run(t);
      } else if (words.intersection({'exemple', 'sans', 'suivant', 'passe', 'aucune', 'personne'}).isNotEmpty) {
        _skipPatient = true;
      } else {
        final names = [for (final p in _store.patients) if (p.firstName.isNotEmpty) p.firstName].take(4).join(', ');
        return _say('Je ne trouve pas « $t ». ${names.isEmpty ? '' : 'Patientes : $names. '}Ou dis « exemple » pour continuer sans patiente.');
      }
      return _askNext();
    }
    // une phrase avec ses propres mots-clés (« insuline 9,7 ») ; sinon le nombre va à la variable demandée
    var values = [for (final c in cmds) if (c is SetValue) c];
    if (values.isEmpty) values = [for (final c in parseCommands('${_keyword[_asking]} $t')) if (c is SetValue) c];
    if (values.isEmpty) {
      if (cmds.isNotEmpty) _run(t); // une autre commande (pourquoi, montre…) : on l'exécute
      return;
    }
    for (final v in values) {
      final (lo, hi) = FyrasModel.ranges[v.feature]!;
      if (v.value < lo || v.value > hi) {
        return _say('${FyrasModel.labels[v.feature]} : entre ${lo.toStringAsFixed(0)} et ${hi.toStringAsFixed(0)}. Redis la valeur.');
      }
      setState(() {
        _v[v.feature] = v.value;
        _sim.remove(v.feature);
        _saved = false;
      });
    }
    _askNext();
  }

  // ------------------------------------------------ mise en page dynamique
  /// Place les cartes : la 1re (la plus récente) au centre sous le noyau, les autres dans les colonnes.
  /// Hauteur relative dont chaque carte a besoin (une courbe ou une jauge demande plus qu'un message).
  static const _need = {
    LiveCard.valeurs: 0.85, LiveCard.profil: 1.15, LiveCard.poids: 1.0, LiveCard.etsi: 1.25,
    LiveCard.objectifs: 0.8, LiveCard.apercu: 0.8, LiveCard.suivi: 0.9,
  };

  /// Place les cartes : la 1re (la plus récente) au centre sous le noyau ; les autres alternent colonne droite / gauche,
  /// et chaque colonne partage sa hauteur selon le besoin de ses cartes (une carte seule ne prend pas tout).
  Map<LiveCard, Rect> _layout(Size s, List<LiveCard> cards) {
    const pad = 20.0, gap = 14.0;
    final cw = math.min(340.0, (s.width - 2 * pad - 2 * gap) / 3);
    final cx = pad + cw + gap, cWidth = s.width - 2 * (pad + cw + gap);
    final out = <LiveCard, Rect>{};
    if (cards.isEmpty) return out;
    // focus, au-dessus de la saisie ; colonne centrale étroite (dans l'app, à côté du menu) : les suggestions passent sur 3 lignes
    final input = cWidth < 470 ? 176.0 : 110.0;
    out[cards.first] = Rect.fromLTWH(cx, s.height * 0.49, cWidth, s.height * 0.51 - pad - input);
    final right = [for (var i = 1; i < cards.length; i += 2) cards[i]];
    final left = [for (var i = 2; i < cards.length; i += 2) cards[i]];
    void column(List<LiveCard> col, double x) {
      if (col.isEmpty) return;
      final total = math.max(col.fold(0.0, (a, c) => a + _need[c]!), 2.2);
      final avail = s.height - 2 * pad - gap * (col.length - 1);
      var y = pad;
      for (final c in col) {
        final h = avail * _need[c]! / total;
        out[c] = Rect.fromLTWH(x, y, cw, h);
        y += h + gap;
      }
    }

    column(right, s.width - pad - cw);
    column(left, pad);
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final mono = GoogleFonts.jetBrainsMono().fontFamily;
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: mono)),
      child: DefaultTextStyle.merge(
        style: TextStyle(fontFamily: mono, letterSpacing: -0.2),
        child: _console(),
      ),
    );
  }

  Widget _console() {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) => DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: _bg)),
        child: LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= 980 && box.maxHeight >= 560;
          return wide ? _wide(Size(box.maxWidth, box.maxHeight)) : _narrow();
        }),
      ),
    );
  }

  Widget _wide(Size s) {
    final cards = _visible;
    final rects = _layout(s, cards);
    final cw = rects.isEmpty ? 320.0 : math.min(320.0, (s.width - 40 - 28) / 3);
    final centerW = s.width - 2 * (20 + cw + 14);
    return Stack(children: [
      Positioned.fill(child: AnimatedBuilder(animation: _float, builder: (_, _) => CustomPaint(painter: _StarsPainter(_float.value)))),
      // noyau + transcription
      Positioned(
        left: 20 + cw + 14,
        width: centerW,
        top: 16,
        height: s.height * 0.49 - 20,
        child: _core(),
      ),
      for (final c in cards)
        AnimatedPositioned(
          key: ValueKey(c),
          duration: const Duration(milliseconds: 650),
          curve: Curves.easeOutCubic,
          left: rects[c]!.left,
          top: rects[c]!.top,
          width: rects[c]!.width,
          height: rects[c]!.height,
          child: _Spawn(child: _alive(c, cards.indexOf(c), _card(c, focus: c == cards.first))),
        ),
      Positioned(left: 20 + cw + 14, width: centerW, bottom: 14, child: _inputBar()),
    ]);
  }

  Widget _narrow() => Stack(children: [
        Positioned.fill(child: AnimatedBuilder(animation: _float, builder: (_, _) => CustomPaint(painter: _StarsPainter(_float.value)))),
        ListView(padding: const EdgeInsets.all(14), children: [
          SizedBox(height: 300, child: _core()),
          _inputBar(),
          const SizedBox(height: 12),
          for (final c in _visible) Padding(padding: const EdgeInsets.only(bottom: 12), child: _Spawn(key: ValueKey(c), child: SizedBox(height: 260, child: _card(c, focus: false)))),
        ]),
      ]);

  // ------------------------------------------------ noyau d'écoute
  Widget _core() {
    final armed = _armedUntil != null && DateTime.now().isBefore(_armedUntil!);
    final state = (_mic && _partial.isNotEmpty && !_speaking)
        ? 'je t’entends… touche le noyau pour finir la phrase'
        : _asking != null
        ? (_asking == 'patient' ? 'assistant · quelle patiente ?' : 'assistant · ${FyrasModel.labels[_asking]} en ${FyrasModel.units[_asking]} : dis juste le nombre')
        : _tour != null
        ? 'visite ${_tour! + 1}/${_tourSteps.length} · dis « Docteur, suivant » ou « stop »'
        : _speaking
            ? (_wake ? 'je parle · dis « Docteur » pour m’interrompre' : 'je réponds')
            : !_mic
                ? 'touche le noyau pour ouvrir le micro'
                : (_wake && !armed ? 'micro ouvert · dis « Docteur »…' : 'j’écoute… (conversation ouverte 8 s)');
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      // en-tête : se réduit au lieu de déborder quand la colonne centrale est étroite
      FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Text('Équilibre Live', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _ink, letterSpacing: 0.5)),
        const SizedBox(width: 10),
        if (_patient != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: _mint.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20), border: Border.all(color: _mint.withValues(alpha: 0.5))),
            child: Text(_patient!.label, style: const TextStyle(color: _mint, fontWeight: FontWeight.w800, fontSize: 12)),
          ),
        Tooltip(
          message: 'Mot d’éveil : seules les phrases qui commencent par « Docteur » sont des commandes',
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => setState(() => _wake = !_wake),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.only(left: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: _wake ? _violet.withValues(alpha: 0.18) : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _wake ? _violet : Colors.white24),
              ),
              child: Text(_wake ? '« Docteur » ✓' : '« Docteur » off', style: TextStyle(color: _wake ? _violet : _sub, fontSize: 11, fontWeight: FontWeight.w800)),
            ),
          ),
        ),
        IconButton(
          tooltip: _mute ? 'Réactiver la voix' : 'Couper la voix',
          onPressed: () => setState(() {
            _mute = !_mute;
            if (_mute) {
              stopSpeaking();
              _speaking = false; // Chrome n'envoie pas « fin » après une coupure : on libère tout de suite
            }
          }),
          icon: Icon(_mute ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: _sub, size: 20),
        ),
        if (widget.onExit != null)
          IconButton(tooltip: 'Panneau classique', onPressed: widget.onExit, icon: const Icon(Icons.view_agenda_rounded, color: _sub, size: 20)),
      ])),
      const SizedBox(height: 4),
      Expanded(
        child: GestureDetector(
          onTap: _tapCore,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: AnimatedBuilder(
              animation: _pulse,
              builder: (_, _) => CustomPaint(
                painter: _CorePainter(t: _pulse.value, active: _listening || _mic, speaking: _speaking, score: _complete ? FyrasModel.predict(_now) : null),
                child: Center(child: Icon(_mic ? Icons.mic_rounded : Icons.mic_none_rounded, color: Colors.white, size: 30)),
              ),
            ),
          ),
        ),
      ),
      Text(state, style: const TextStyle(color: _sub, fontSize: 12)),
      const SizedBox(height: 6),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: Text(_heard.isEmpty ? ' ' : '« $_heard »', key: ValueKey(_heard), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _ink, fontStyle: FontStyle.italic)),
      ),
      const SizedBox(height: 4),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: _typed(_reply),
      ),
    ]);
  }

  /// Réponse « machine à écrire » ; le texte est capturé (l'ancienne réponse s'efface avec SON texte).
  Widget _typed(String r) => TweenAnimationBuilder<int>(
          key: ValueKey(r),
          tween: IntTween(begin: 0, end: r.length),
          duration: Duration(milliseconds: 14 * r.length),
          builder: (_, n, _) => Text('${r.substring(0, n.clamp(0, r.length))}${n < r.length ? '▍' : ''}',
              textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _mint, fontWeight: FontWeight.w700, fontSize: 12.5)),
        );

  Widget _tourBar() => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var k = 0; k < _tourSteps.length; k++)
          GestureDetector(
            onTap: () => _tourStep(k),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: k == _tour ? 26 : 9,
              height: 9,
              decoration: BoxDecoration(color: k <= _tour! ? _mint : Colors.white24, borderRadius: BorderRadius.circular(5)),
            ),
          ),
        const SizedBox(width: 12),
        TextButton(onPressed: () => _tourStep(_tour! + 1), child: const Text('suivant ›', style: TextStyle(color: _mint))),
        TextButton(onPressed: () => _endTour('Visite arrêtée.'), child: const Text('stop', style: TextStyle(color: _sub))),
      ]);

  Widget _inputBar() {
    const hints = ['Docteur', 'explique-moi', 'et si glycémie 85', 'pourquoi', 'enregistre'];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (_tour != null) _tourBar() else Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
        for (final h in hints)
          Material(
            color: Colors.white.withValues(alpha: 0.07),
            shape: StadiumBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.18))),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () {
                setState(() => _heard = h);
                h == 'Docteur' ? _startIntake() : (_asking != null ? _answer(h) : _run(h));
              },
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), child: Text(h, style: const TextStyle(fontSize: 11, color: _ink))),
            ),
          ),
      ]),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.only(left: 16, right: 4),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(28), border: Border.all(color: Colors.white.withValues(alpha: 0.15))),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _text,
              focusNode: _focus,
              onSubmitted: (_) => _submit(),
              style: const TextStyle(color: _ink),
              cursorColor: _mint,
              decoration: const InputDecoration(border: InputBorder.none, hintText: 'ou tape ici : « patiente Amel, glycémie 100… »', hintStyle: TextStyle(color: _sub)),
            ),
          ),
          IconButton(onPressed: _submit, icon: const Icon(Icons.send_rounded, color: _mint)),
        ]),
      ),
    ]);
  }

  // ------------------------------------------------ cartes
  /// Mouvement : flottement lent (décalé par carte), soulèvement au survol, mise en lumière pendant la visite.
  Widget _alive(LiveCard c, int i, Widget card) {
    final lit = _tourCard == c;
    final dim = _tour != null && !lit;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover.add(c)),
      onExit: (_) => setState(() => _hover.remove(c)),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 450),
        opacity: dim ? 0.22 : 1,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutBack,
          scale: lit ? 1.04 : (_hover.contains(c) ? 1.025 : 1),
          child: AnimatedBuilder(
            animation: _float,
            child: card,
            builder: (_, child) => Transform.translate(offset: Offset(0, 4 * math.sin(2 * math.pi * (_float.value * 2 + i / 7))), child: child),
          ),
        ),
      ),
    );
  }

  Widget _card(LiveCard c, {required bool focus}) {
    final (title, icon) = _titles[c]!;
    final accent = switch (c) {
      LiveCard.profil => _complete && FyrasModel.aSurveiller(FyrasModel.predict(_now)) ? _rose : _mint,
      LiveCard.etsi || LiveCard.objectifs => _violet,
      LiveCard.apercu => _rose,
      _ => _mint,
    };
    final lit = _tourCard == c;
    return GestureDetector(
      onTap: () => setState(() => _bump(c)),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 12),
        decoration: BoxDecoration(
          color: lit ? const Color(0xFF241536) : Colors.white.withValues(alpha: focus ? 0.10 : 0.06),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: lit ? Colors.white : accent.withValues(alpha: focus ? 0.7 : 0.3), width: lit ? 2.2 : (focus ? 1.6 : 1)),
          boxShadow: [
            BoxShadow(color: accent.withValues(alpha: focus ? 0.35 : 0.12), blurRadius: focus ? 30 : 14),
            if (_tourCard == c) BoxShadow(color: accent.withValues(alpha: 0.45), blurRadius: 40, blurStyle: BlurStyle.outer), // halo dehors seulement
          ],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: accent, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: TextStyle(color: _ink, fontWeight: FontWeight.w900, fontSize: focus ? 17 : 14))),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Fermer (dis « montre ${title.toLowerCase()} » pour la rouvrir)',
              onPressed: () => setState(() => _hidden.add(c)),
              icon: const Icon(Icons.close_rounded, color: _sub, size: 16),
            ),
          ]),
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              // échelle du contenu selon la place réelle de la carte (petite colonne → grand centre)
              final k = math.min(box.maxWidth / 300, box.maxHeight / 190).clamp(0.85, 1.6).toDouble();
              return DefaultTextStyle.merge(
                style: TextStyle(color: _ink, fontSize: 13 * k, height: 1.35),
                child: switch (c) {
                  LiveCard.valeurs => _valeurs(k, box),
                  LiveCard.profil => _profil(k, box),
                  LiveCard.poids => _poids(k),
                  LiveCard.etsi => _etsi(k),
                  LiveCard.objectifs => _objectifs(k),
                  LiveCard.apercu => _apercu(k),
                  LiveCard.suivi => _suivi(),
                },
              );
            }),
          ),
        ]),
      ),
    );
  }

  /// 4 tuiles qui remplissent la carte : 4 en ligne si la carte est large, sinon 2 × 2.
  Widget _valeurs(double k, BoxConstraints box) {
    final cols = box.maxWidth / box.maxHeight > 2.2 ? 4 : 2;
    Widget tile(String f) {
      final on = _v.containsKey(f);
      final asked = _asking == f;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 500),
        padding: EdgeInsets.symmetric(horizontal: 12 * k, vertical: 6 * k),
        decoration: BoxDecoration(
          color: on ? _mint.withValues(alpha: 0.14) : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: asked ? _violet : (on ? _mint.withValues(alpha: 0.8) : Colors.white24), width: asked ? 2.5 : 1),
          boxShadow: [if (asked) BoxShadow(color: _violet.withValues(alpha: 0.5), blurRadius: 18)],
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(FyrasModel.labels[f]!, style: TextStyle(color: _sub, fontSize: 11 * k)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(TextSpan(children: [
              TextSpan(text: on ? _fmt(_v[f]!) : (asked ? '?' : '—'), style: TextStyle(fontSize: 20 * k, fontWeight: FontWeight.w800, color: on ? _ink : _sub)),
              TextSpan(text: on ? ' ${FyrasModel.units[f]}' : '', style: TextStyle(fontSize: 11 * k, color: _sub)),
            ])),
          ),
        ]),
      );
    }

    final rows = [for (var i = 0; i < 4; i += cols) FyrasModel.features.sublist(i, i + cols)];
    return Column(children: [
      for (final (r, row) in rows.indexed) ...[
        if (r > 0) SizedBox(height: 8 * k),
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, f) in row.indexed) ...[if (i > 0) SizedBox(width: 8 * k), Expanded(child: tile(f))],
          ]),
        ),
      ],
    ]);
  }

  /// Jauge + verdict : côte à côte si la carte est large, l'un sous l'autre si elle est haute.
  Widget _profil(double k, BoxConstraints box) {
    final s = FyrasModel.predict(_now), m = _measured;
    final watch = FyrasModel.aSurveiller(s);
    final side = box.maxWidth / box.maxHeight >= 1.25;
    final gauge = AspectRatio(
      aspectRatio: 1,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: s),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => CustomPaint(
          painter: _GaugePainter(v),
          child: Center(child: Text(v.toStringAsFixed(2), style: TextStyle(fontSize: 24 * k, fontWeight: FontWeight.w800, color: _ink))),
        ),
      ),
    );
    final info = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: side ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(watch ? 'À surveiller' : 'Habituel', maxLines: 1, style: TextStyle(fontSize: 22 * k, fontWeight: FontWeight.w800, color: watch ? _rose : _mint)),
        ),
        Text('seuil ${FyrasModel.threshold.toStringAsFixed(2)} · bruit ± ${FyrasModel.mdc.toStringAsFixed(2)}',
            style: TextStyle(color: _sub, fontSize: 11 * k), textAlign: side ? TextAlign.start : TextAlign.center),
        if (_sim.isNotEmpty)
          Text('mesuré ${m.toStringAsFixed(2)} → simulé ${s.toStringAsFixed(2)}', style: TextStyle(color: _violet, fontSize: 11 * k, fontWeight: FontWeight.w700)),
      ],
    );
    return side
        ? Row(children: [gauge, SizedBox(width: 16 * k), Expanded(child: info)])
        : Column(children: [Expanded(child: Center(child: gauge)), SizedBox(height: 6 * k), info]);
  }

  Widget _poids(double k) {
    final p = FyrasModel.poids(_v).entries.toList()..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    final mx = p.map((e) => e.value.abs()).fold(0.05, math.max);
    return Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
      for (final e in p)
        Row(children: [
          SizedBox(width: 86 * k, child: Text(FyrasModel.labels[e.key]!, style: TextStyle(fontSize: 12 * k))),
          Expanded(
            child: LayoutBuilder(builder: (_, b) {
              final half = b.maxWidth / 2;
              final w = half * e.value.abs() / mx;
              return SizedBox(
                height: 14,
                child: Stack(children: [
                  Positioned(left: half - 0.5, top: 0, bottom: 0, child: Container(width: 1, color: Colors.white24)),
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: w),
                    duration: const Duration(milliseconds: 600),
                    builder: (_, x, _) => Positioned(
                      left: e.value >= 0 ? half : half - x,
                      top: 2,
                      child: Container(width: x, height: 10, decoration: BoxDecoration(color: e.value >= 0 ? _rose : _mint, borderRadius: BorderRadius.circular(5))),
                    ),
                  ),
                ]),
              );
            }),
          ),
          SizedBox(width: 50 * k, child: Text('${e.value >= 0 ? '+' : '−'}${e.value.abs().toStringAsFixed(2)}', textAlign: TextAlign.right, style: TextStyle(fontSize: 11 * k, color: _sub))),
        ]),
      Text('rose = rapproche du profil des patientes atteintes · vert = éloigne', style: TextStyle(fontSize: 10 * k, color: _sub)),
    ]);
  }

  Widget _etsi(double k) {
    // courbe : score quand on baisse UN levier de sa valeur mesurée jusqu'au plancher (0 → 100 %)
    final curves = <String, List<double>>{};
    for (final MapEntry(key: f, value: floor) in FyrasModel.levers.entries) {
      final x0 = _v[f]!;
      if (x0 <= floor) continue;
      curves[f] = [for (var k = 0; k <= 40; k++) FyrasModel.predict({..._v, f: x0 - (x0 - floor) * k / 40})];
    }
    final dots = <String, double>{
      for (final e in _sim.entries)
        if (FyrasModel.levers[e.key] case final floor? when _v[e.key]! > floor) e.key: ((_v[e.key]! - e.value) / (_v[e.key]! - floor)).clamp(0.0, 1.0),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: CustomPaint(size: Size.infinite, painter: _CurvePainter(curves, dots))),
      Wrap(spacing: 12, children: [
        _legend(_mint, 'glycémie ${_fmt(_v['Glucose']!)} → ${_fmt(FyrasModel.levers['Glucose']!)}'),
        _legend(_violet, 'insuline ${_fmt(_v['Insulin']!)} → ${_fmt(FyrasModel.levers['Insulin']!)}'),
      ]),
      Text('dis « et si glycémie 85 » : un point apparaît sur la courbe', style: TextStyle(fontSize: 10 * k, color: _sub)),
    ]);
  }

  Widget _legend(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 3, color: c),
        const SizedBox(width: 4),
        Text(t, style: const TextStyle(fontSize: 11, color: _sub)),
      ]);

  /// Chaque objectif : grand chiffre « actuel → cible » + barre du chemin à faire ; centré dans la carte.
  Widget _objectifs(double k) {
    final obj = FyrasModel.objectifs(_v);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
      if (obj.isEmpty) Text('Aucun levier seul ne suffit : suivi médical habituel.', style: TextStyle(color: _sub, fontSize: 13 * k)),
      for (final e in obj.entries) ...[
        Text(FyrasModel.labels[e.key]!.toUpperCase(), style: TextStyle(color: _sub, fontSize: 10.5 * k, letterSpacing: 1.2)),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text.rich(TextSpan(children: [
            TextSpan(text: _fmt(_v[e.key]!), style: TextStyle(fontSize: 26 * k, fontWeight: FontWeight.w800, color: _ink)),
            TextSpan(text: '  →  ', style: TextStyle(fontSize: 18 * k, color: _sub)),
            TextSpan(text: _fmt(e.value), style: TextStyle(fontSize: 26 * k, fontWeight: FontWeight.w800, color: _violet)),
            TextSpan(text: ' ${FyrasModel.units[e.key]}', style: TextStyle(fontSize: 12 * k, color: _sub)),
          ])),
        ),
        SizedBox(height: 6 * k),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            // part du chemin vers le plancher du levier que représente cet objectif
            value: ((_v[e.key]! - e.value) / (_v[e.key]! - FyrasModel.levers[e.key]!)).clamp(0.0, 1.0),
            minHeight: 6 * k,
            color: _violet,
            backgroundColor: Colors.white12,
          ),
        ),
        SizedBox(height: 12 * k),
      ],
      Text('Un seul objectif suffit · l’IMC n’est pas proposé (sens inverse dans ces données).', style: TextStyle(fontSize: 10.5 * k, color: _sub)),
    ]);
  }

  /// Le message exact que la patiente reçoit, montré comme une notification sur son téléphone, centré.
  Widget _apercu(double k) {
    final obj = _prog ? FyrasModel.objectifs(_v) : const <String, double>{};
    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 420 * k),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: EdgeInsets.all(14 * k),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(18 * k),
                boxShadow: [BoxShadow(color: _rose.withValues(alpha: 0.35), blurRadius: 24)],
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 34 * k,
                  height: 34 * k,
                  decoration: BoxDecoration(color: const Color(0xFF2F8F6B), borderRadius: BorderRadius.circular(9 * k)),
                  child: Icon(Icons.spa_rounded, color: Colors.white, size: 20 * k),
                ),
                SizedBox(width: 12 * k),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('FULLA · PLANÈTE MENTHE', style: TextStyle(fontSize: 9.5 * k, color: const Color(0xFF78648A), letterSpacing: 1)),
                    SizedBox(height: 3 * k),
                    Text(EquilibreScreen.message(_prog), style: TextStyle(fontSize: 13 * k, fontWeight: FontWeight.w700, color: const Color(0xFF34203F))),
                    for (final e in obj.entries)
                      Text('${FyrasModel.labels[e.key]} : viser ${e.value.toStringAsFixed(0)} ${FyrasModel.units[e.key]}',
                          style: TextStyle(fontSize: 12 * k, color: const Color(0xFF34203F))),
                  ]),
                ),
              ]),
            ),
            SizedBox(height: 10 * k),
            Text(_saved ? 'Enregistré ✓ — visible sur la Planète Menthe' : 'Sans score · sans le mot « risque » · dis « enregistre »',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 11 * k, color: _saved ? _mint : _sub)),
          ]),
        ),
      ),
    );
  }

  Widget _suivi() {
    Bilan demo(String d, Map<String, double> v) => Bilan(date: d, values: v, score: FyrasModel.predict(v), programme: true);
    final b = _bilans.isNotEmpty
        ? _bilans
        : [demo('il y a 3 mois', _demo), demo('aujourd’hui', {..._demo, 'Glucose': 84, 'Insulin': 4})]; // exemple de la visite
    return ListView(padding: EdgeInsets.zero, children: [
      Text('bande = bruit du labo (± ${FyrasModel.mdc.toStringAsFixed(2)})', style: const TextStyle(fontSize: 11, color: _sub)),
      for (var i = 0; i < b.length; i++)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            SizedBox(width: 84, child: Text(b[i].date, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
            Expanded(child: SizedBox(height: 18, child: CustomPaint(painter: _TrackPainter(i == 0 ? null : b[i - 1].score, b[i].score)))),
            SizedBox(
              width: 86,
              child: Text(
                i == 0 ? ' 1er bilan' : switch (FyrasModel.evolution(b[i - 1].score, b[i].score)) {
                  Evolution.amelioration => ' amélioration',
                  Evolution.stable => ' stable',
                  Evolution.degradation => ' à revoir',
                },
                style: const TextStyle(fontSize: 11, color: _sub),
              ),
            ),
          ]),
        ),
    ]);
  }
}

/// Apparition d'une carte : elle grandit et s'éclaire.
class _Spawn extends StatelessWidget {
  const _Spawn({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOutBack,
        builder: (_, v, c) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.scale(scale: 0.7 + 0.3 * v, child: c)),
        child: child,
      );
}

// ------------------------------------------------ dessins
class _StarsPainter extends CustomPainter {
  _StarsPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size s) {
    final r = math.Random(7);
    final p = Paint();
    for (var i = 0; i < 140; i++) {
      final x = r.nextDouble(), y = r.nextDouble(), phase = r.nextDouble();
      final tw = 0.5 + 0.5 * math.sin(2 * math.pi * (t * 3 + phase));
      p.color = Colors.white.withValues(alpha: 0.1 + 0.5 * tw * r.nextDouble());
      // lente dérive vers le haut : l'espace respire
      canvas.drawCircle(Offset(x * s.width, ((y - t * 0.05) % 1) * s.height), 0.4 + r.nextDouble(), p);
    }
  }

  @override
  bool shouldRepaint(_StarsPainter o) => o.t != t;
}

/// Le noyau : une sphère menthe/violette, des ondes quand il écoute, un anneau = score simulé.
class _CorePainter extends CustomPainter {
  _CorePainter({required this.t, required this.active, required this.speaking, this.score});
  final double t;
  final bool active, speaking;
  final double? score;

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = math.min(s.width, s.height) * 0.26;
    final col = speaking ? _violet : _mint;
    if (active || speaking) {
      for (var k = 0; k < 3; k++) {
        final ph = (t + k / 3) % 1;
        canvas.drawCircle(c, r * (1 + ph * 0.9), Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = col.withValues(alpha: (1 - ph) * 0.5));
      }
    }
    final breathe = 1 + 0.04 * math.sin(t * 2 * math.pi);
    canvas.drawCircle(c, r * 1.25 * breathe, Paint()..shader = RadialGradient(colors: [col.withValues(alpha: 0.35), Colors.transparent]).createShader(Rect.fromCircle(center: c, radius: r * 1.25)));
    canvas.drawCircle(c, r * breathe, Paint()..shader = RadialGradient(center: const Alignment(-0.3, -0.4), colors: [Colors.white, col, const Color(0xFF3A1F5C)], stops: const [0, 0.45, 1]).createShader(Rect.fromCircle(center: c, radius: r)));
    if (score != null) {
      final rr = Rect.fromCircle(center: c, radius: r * 1.45);
      canvas.drawArc(rr, -math.pi / 2, 2 * math.pi, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = Colors.white12);
      canvas.drawArc(rr, -math.pi / 2, 2 * math.pi * score!, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = score! >= FyrasModel.threshold ? _rose : _mint);
      final a = -math.pi / 2 + 2 * math.pi * FyrasModel.threshold;
      canvas.drawLine(c + Offset(math.cos(a), math.sin(a)) * (r * 1.35), c + Offset(math.cos(a), math.sin(a)) * (r * 1.55), Paint()
        ..strokeWidth = 2
        ..color = Colors.white70);
    }
  }

  @override
  bool shouldRepaint(_CorePainter o) => o.t != t || o.active != active || o.speaking != speaking || o.score != score;
}

class _GaugePainter extends CustomPainter {
  _GaugePainter(this.v);
  final double v;

  @override
  void paint(Canvas canvas, Size s) {
    final rect = Rect.fromCircle(center: s.center(Offset.zero), radius: math.min(s.width, s.height) / 2 - 8);
    const start = math.pi * 0.75, sweep = math.pi * 1.5;
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, start, sweep, false, base..color = Colors.white12);
    canvas.drawArc(rect, start, sweep * v.clamp(0.0, 1.0), false, base..color = v >= FyrasModel.threshold ? _rose : _mint);
    final a = start + sweep * FyrasModel.threshold;
    final c = rect.center, r = rect.width / 2;
    canvas.drawLine(c + Offset(math.cos(a), math.sin(a)) * (r - 9), c + Offset(math.cos(a), math.sin(a)) * (r + 9), Paint()
      ..strokeWidth = 2.5
      ..color = Colors.white);
  }

  @override
  bool shouldRepaint(_GaugePainter o) => o.v != v;
}

class _CurvePainter extends CustomPainter {
  _CurvePainter(this.curves, this.dots);
  final Map<String, List<double>> curves; // score pour 0 → 100 % de baisse
  final Map<String, double> dots; // position simulée (0–1)

  @override
  void paint(Canvas canvas, Size s) {
    Offset pt(double x, double y) => Offset(x * s.width, s.height * (1 - y));
    final ty = FyrasModel.threshold;
    canvas.drawLine(pt(0, ty), pt(1, ty), Paint()
      ..color = Colors.white38
      ..strokeWidth = 1);
    final tp = TextPainter(text: const TextSpan(text: 'seuil', style: TextStyle(color: Colors.white54, fontSize: 10)), textDirection: TextDirection.ltr)..layout();
    tp.paint(canvas, pt(0, ty) + const Offset(2, -13));
    for (final MapEntry(key: f, value: ys) in curves.entries) {
      final col = f == 'Glucose' ? _mint : _violet;
      final path = Path();
      for (var k = 0; k < ys.length; k++) {
        final o = pt(k / (ys.length - 1), ys[k]);
        k == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = col);
      if (dots[f] case final d?) {
        final y = ys[(d * (ys.length - 1)).round()];
        canvas.drawCircle(pt(d, y), 7, Paint()..color = col.withValues(alpha: 0.3));
        canvas.drawCircle(pt(d, y), 4, Paint()..color = Colors.white);
      }
    }
  }

  @override
  bool shouldRepaint(_CurvePainter o) => true;
}

/// Ligne 0–1 du suivi : bande ± MDC autour du bilan précédent, rond creux = avant, rond plein = après.
class _TrackPainter extends CustomPainter {
  _TrackPainter(this.before, this.after);
  final double? before;
  final double after;

  @override
  void paint(Canvas canvas, Size s) {
    final y = s.height / 2;
    double x(double q) => s.width * q.clamp(0.0, 1.0);
    canvas.drawLine(Offset(0, y), Offset(s.width, y), Paint()
      ..color = Colors.white24
      ..strokeWidth = 2);
    if (before != null) {
      canvas.drawRRect(RRect.fromLTRBR(x(before! - FyrasModel.mdc), y - 6, x(before! + FyrasModel.mdc), y + 6, const Radius.circular(6)), Paint()..color = Colors.white12);
      canvas.drawCircle(Offset(x(before!), y), 5, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = _sub);
    }
    canvas.drawLine(Offset(x(FyrasModel.threshold), y - 8), Offset(x(FyrasModel.threshold), y + 8), Paint()
      ..color = Colors.white70
      ..strokeWidth = 1.5);
    final col = before == null
        ? _sub
        : switch (FyrasModel.evolution(before!, after)) { Evolution.amelioration => _mint, Evolution.degradation => _rose, Evolution.stable => const Color(0xFFFFC46B) };
    canvas.drawCircle(Offset(x(after), y), 6, Paint()..color = col);
  }

  @override
  bool shouldRepaint(_TrackPainter o) => o.before != before || o.after != after;
}
