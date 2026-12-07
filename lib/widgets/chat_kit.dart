import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/bloom_planet.dart';
import 'package:neuroscan/widgets/fx3d.dart';
import 'package:neuroscan/widgets/speech.dart';

/// Kit commun des chatbots à avatar (Emna : formulaire, Fatma : soin).

class ChatPersona {
  const ChatPersona({required this.name, required this.role, required this.asset, required this.color, this.pitch = 1.1, this.bg = const [Color(0xFFFFE3EF), NsColors.pinkSoft]});
  final String name, role, asset;
  final Color color;
  final double pitch;
  final List<Color> bg;
}

class ChatMsg {
  ChatMsg(this.fromBot, this.text, {this.extra, int? shown, this.live = false}) : shown = shown ?? text.length;
  final bool fromBot;
  String text;
  final Widget? extra;
  /// Nombre de caractères déjà écrits (effet « s'écrit pendant qu'elle parle »).
  int shown;
  /// Bulle de la patiente pendant qu'elle parle au micro (texte en direct).
  bool live;
  bool get writing => shown < text.length;
}

String normChat(String s) {
  const from = 'àâäáãéèêëîïíôöóõùûüúçñ’';
  const to = 'aaaaaeeeeiiioooouuuucn\'';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString().replaceAll(RegExp(r"[^a-z0-9' ]"), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Tous les nombres d'une phrase (« 1 m 62 » → [1, 62]).
List<double> numbersIn(String s) =>
    [for (final m in RegExp(r'\d+(?:[.,]\d+)?').allMatches(s)) double.parse(m.group(0)!.replaceAll(',', '.'))];

/// Associe une phrase entendue à une des bulles (oui / non / je ne sais pas, ou texte de la bulle).
String? matchOption(String heard, List<String> options) {
  final h = ' ${normChat(heard)} ';
  String? starts(String p) {
    for (final o in options) {
      if (normChat(o).startsWith(p)) return o;
    }
    return null;
  }

  // 1) le texte d'une bulle est dit en entier
  for (final o in options) {
    final n = normChat(o);
    if (n.length > 2 && h.contains(' $n ')) return o;
  }
  // 2) je ne sais pas / non / oui
  if (RegExp(r' (sai[st]? pas|sais plus|aucune idee|ne sait pas|j sais pas) ').hasMatch(h)) {
    final o = starts('je ne sais') ?? starts('je sais');
    if (o != null) return o;
  }
  if (RegExp(r' (non|pas du tout|jamais|nope|la la) ').hasMatch(h)) {
    final o = starts('non') ?? starts('pas ');
    if (o != null) return o;
  }
  if (RegExp(r' (oui|ouais|bien sur|exact|exactement|d accord|ok|okay|naam|ey|eyh|yes|absolument|tout a fait) ').hasMatch(h)) {
    final o = starts('oui');
    if (o != null) return o;
  }
  // 3) une bulle dont tous les mots importants sont entendus
  for (final o in options) {
    final words = normChat(o).split(' ').where((w) => w.length > 3).toList();
    if (words.isNotEmpty && words.every((w) => h.contains(w))) return o;
  }
  return null;
}

/// Moteur temps réel : l'avatar lit la phrase pendant qu'elle s'écrit, puis attend la réponse
/// (voix au micro, bulle touchée, ou texte tapé).
class ChatEngine extends ChangeNotifier {
  ChatEngine(this.persona);
  final ChatPersona persona;
  final List<ChatMsg> messages = [];
  bool typing = false, muted = false, listening = false;
  /// Le micro démarre tout seul après chaque question (si le navigateur le permet).
  bool autoListen = canListen;
  bool micBlocked = false;
  /// Bulles proposées pour la réponse en cours.
  List<String> options = const [];
  bool allowFree = false;
  int _speaking = 0;
  bool _disposed = false;
  Completer<String>? _answer;
  Completer<String?>? _heard;
  String? Function(String heard)? _parse;
  ChatMsg? _liveMsg;

  bool get talking => _speaking > 0;
  bool get waiting => _answer != null && !_answer!.isCompleted;
  bool get micAvailable => canListen && !micBlocked;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// L'avatar parle : le texte s'écrit au rythme de la voix. Revient quand elle a fini.
  Future<void> say(String text, {Widget? extra}) async {
    if (_disposed) return;
    typing = true;
    _notify();
    await Future.delayed(const Duration(milliseconds: 320));
    if (_disposed) return;
    typing = false;
    final m = ChatMsg(true, text, extra: extra, shown: 0);
    messages.add(m);
    _notify();

    final clean = cleanForSpeech(text);
    var ended = false;
    var boundary = 0.0;
    final sw = Stopwatch()..start();
    const charsPerSec = 14.0;
    _speaking++;
    void end() {
      if (ended) return;
      ended = true;
      _speaking = math.max(0, _speaking - 1);
    }

    if (muted || clean.isEmpty) {
      Future.delayed(Duration(milliseconds: (text.length / 32 * 1000).round() + 200), end);
    } else {
      speakNow(
        clean,
        pitch: persona.pitch,
        onEnd: end,
        onBoundary: (ci) => boundary = clean.isEmpty ? 0.0 : ci / clean.length,
      );
      Future.delayed(Duration(milliseconds: (clean.length / charsPerSec * 1000).round() + 6000), end); // sécurité
    }

    // écriture synchronisée
    while (!_disposed) {
      await Future.delayed(const Duration(milliseconds: 40));
      final secs = sw.elapsedMilliseconds / 1000;
      final speed = muted ? 32.0 : charsPerSec;
      var ratio = math.max(secs * speed / math.max(1, text.length), boundary + 0.02);
      if (!ended) ratio = math.min(ratio, 0.96); // le texte finit avec la voix
      final target = ended ? text.length : (ratio * text.length).floor().clamp(0, text.length);
      if (target != m.shown) {
        m.shown = math.max(m.shown, target);
        _notify();
      }
      if (ended && m.shown >= text.length) break;
    }
    _notify();
  }

  /// Relire une bulle (bouton haut-parleur).
  void speak(String text) {
    if (muted) return;
    _speaking++;
    _notify();
    var done = false;
    void end() {
      if (done || _disposed) return;
      done = true;
      _speaking = math.max(0, _speaking - 1);
      _notify();
    }

    final clean = cleanForSpeech(text);
    speakNow(clean, pitch: persona.pitch, onEnd: end);
    Future.delayed(Duration(milliseconds: (clean.length / 14 * 1000).round() + 6000), end);
  }

  void user(String text) {
    messages.add(ChatMsg(false, text));
    _notify();
  }

  /// Écoute une phrase au micro. null = rien entendu / micro refusé / annulé.
  Future<String?> listen() async {
    if (!micAvailable || _disposed) return null;
    final c = _heard = Completer<String?>();
    listening = true;
    var last = '';
    _liveMsg = null;
    _notify();
    startListening(
      onResult: (t, fin) {
        if (c.isCompleted || t.isEmpty) return;
        last = t;
        if (_liveMsg == null) {
          _liveMsg = ChatMsg(false, t, live: true);
          messages.add(_liveMsg!);
        } else {
          _liveMsg!.text = t;
          _liveMsg!.shown = t.length;
        }
        _notify();
        if (fin) c.complete(t);
      },
      onEnd: () {
        if (!c.isCompleted) c.complete(last.isEmpty ? null : last);
      },
      onError: (e) {
        if (e == 'not-allowed' || e == 'service-not-allowed' || e == 'audio-capture') {
          micBlocked = true;
          autoListen = false;
        }
      },
    );
    final r = await c.future;
    listening = false;
    // la bulle en direct devient une bulle normale (ou disparaît si rien n'a été dit)
    if (_liveMsg != null) {
      _liveMsg!.live = false;
      if (r == null) messages.remove(_liveMsg);
      _liveMsg = null;
    }
    _notify();
    return r;
  }

  void stopListen() {
    stopListening();
    if (_heard != null && !_heard!.isCompleted) _heard!.complete(null);
  }

  /// Pose la réponse attendue : bulles + micro + (option) texte libre.
  /// [parse] transforme une phrase entendue/tapée en réponse (ex. « j'ai 45 ans » → « 45 ans »).
  Future<String> ask(List<String> opts, {String? Function(String heard)? parse, bool free = false}) async {
    final c = _answer = Completer<String>();
    options = opts;
    allowFree = free;
    _parse = parse;
    _notify();
    var tries = 0;
    while (!c.isCompleted && autoListen && micAvailable && tries < 3 && !_disposed) {
      final h = await listen();
      if (c.isCompleted) break;
      if (h == null) break; // silence : on attend une bulle ou le bouton micro
      if (_accept(h, fromVoice: true)) break;
      tries++;
      await say(tries < 2 ? 'Je n’ai pas bien compris. Tu peux répéter, ou toucher une bulle.' : 'Tu peux aussi toucher une bulle en dessous.');
    }
    return c.future;
  }

  /// Essaie de transformer une phrase en réponse. Les bulles de la patiente sont ajoutées ici.
  bool _accept(String text, {bool fromVoice = false}) {
    final c = _answer;
    if (c == null || c.isCompleted) return false;
    final r = _parse?.call(text) ?? matchOption(text, options) ?? (allowFree ? text : null);
    if (r == null) {
      if (!fromVoice) user(text);
      return false;
    }
    if (!fromVoice) user(text);
    options = const [];
    _notify();
    c.complete(r);
    return true;
  }

  /// Bulle touchée.
  void pick(String o) {
    if (!waiting) return;
    stopListen();
    user(o);
    options = const [];
    _notify();
    _answer!.complete(o);
  }

  /// Texte tapé dans le champ.
  Future<void> submitText(String t) async {
    if (!waiting) return;
    stopListen();
    if (!_accept(t)) await say('Je n’ai pas bien compris. Touche une bulle, ou écris autrement 🌸');
  }

  /// Bouton micro : écoute une fois (ou arrête).
  Future<void> micTap() async {
    if (listening) {
      stopListen();
      return;
    }
    if (micBlocked || !canListen) return;
    autoListen = true;
    final h = await listen();
    if (h != null && waiting && !_accept(h, fromVoice: true)) {
      await say('Je n’ai pas bien compris. Tu peux répéter, ou toucher une bulle.');
    }
  }

  void toggleMute() {
    muted = !muted;
    if (muted) stopSpeaking();
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    stopSpeaking();
    stopListening();
    super.dispose();
  }
}

// ------------------------------------------------------------------ avatar

/// Avatar rond qui « parle » : il bouge, des ondes partent autour, des barres de son vibrent.
class TalkingAvatar extends StatefulWidget {
  const TalkingAvatar({super.key, required this.persona, this.talking = false, this.size = 90});
  final ChatPersona persona;
  final bool talking;
  final double size;

  @override
  State<TalkingAvatar> createState() => _TalkingAvatarState();
}

class _TalkingAvatarState extends State<TalkingAvatar> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final col = widget.persona.color;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value * 2 * math.pi;
        final talk = widget.talking;
        final scale = talk ? 1 + 0.035 * math.sin(t * 7).abs() : 1 + 0.012 * math.sin(t);
        final tilt = talk ? 0.025 * math.sin(t * 3) : 0.0;
        final bob = talk ? -3 * math.sin(t * 7).abs() : 2 * math.sin(t);
        return SizedBox(
          width: s * 1.5,
          height: s * 1.5,
          child: Stack(alignment: Alignment.center, children: [
            // ondes de voix
            if (talk)
              for (var k = 0; k < 3; k++)
                Builder(builder: (_) {
                  final p = (_c.value * 2 + k / 3) % 1;
                  return Container(
                    width: s * (1 + 0.5 * p),
                    height: s * (1 + 0.5 * p),
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: col.withOpacity(0.55 * (1 - p)), width: 3)),
                  );
                }),
            Transform.translate(
              offset: Offset(0, bob),
              child: Transform.rotate(
                angle: tilt,
                child: Transform.scale(
                  scale: scale,
                  child: Container(
                    width: s,
                    height: s,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: widget.persona.bg),
                      border: Border.all(color: Colors.white, width: math.max(3.0, s / 28)),
                      boxShadow: [
                        BoxShadow(color: col.withOpacity(talk ? 0.55 : 0.3), blurRadius: talk ? s / 3 : s / 5, offset: Offset(0, s / 14)),
                        const BoxShadow(color: Color(0x22000000), blurRadius: 6, offset: Offset(0, 3)),
                      ],
                    ),
                    child: ClipOval(child: Image.asset(widget.persona.asset, fit: BoxFit.cover)),
                  ),
                ),
              ),
            ),
            // reflet brillant
            Positioned(
              top: s * 0.3 + bob,
              left: s * 0.42,
              child: IgnorePointer(
                child: Container(
                  width: s * 0.28,
                  height: s * 0.14,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(s), gradient: LinearGradient(colors: [Colors.white.withOpacity(0.45), Colors.white.withOpacity(0)])),
                ),
              ),
            ),
            // pastille « en ligne »
            Positioned(
              right: s * 0.3,
              bottom: s * 0.3,
              child: Container(
                width: s * 0.17,
                height: s * 0.17,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF39C98A),
                  border: Border.all(color: Colors.white, width: math.max(2.0, s / 40)),
                ),
              ),
            ),
          ]),
        );
      },
    );
  }
}

/// Petites barres de son.
class SoundBars extends StatefulWidget {
  const SoundBars({super.key, required this.active, required this.color, this.height = 18});
  final bool active;
  final Color color;
  final double height;

  @override
  State<SoundBars> createState() => _SoundBarsState();
}

class _SoundBarsState extends State<SoundBars> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var k = 0; k < 5; k++)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              width: 4,
              height: widget.active ? widget.height * (0.3 + 0.7 * (0.5 + 0.5 * math.sin(_c.value * 2 * math.pi * 2 + k * 1.3)).abs()) : widget.height * 0.2,
              decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(3)),
            ),
        ]),
      );
}

// ------------------------------------------------------------------ bulles

class _Appear extends StatelessWidget {
  const _Appear({required this.child, required this.fromLeft});
  final Widget child;
  final bool fromLeft;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutBack,
        builder: (context, v, c) => Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset((fromLeft ? -24 : 24) * (1 - v), 10 * (1 - v)), child: Transform.scale(scale: 0.9 + 0.1 * v, alignment: fromLeft ? Alignment.bottomLeft : Alignment.bottomRight, child: c)),
        ),
        child: child,
      );
}

class ChatBubble extends StatelessWidget {
  const ChatBubble({super.key, required this.msg, required this.engine});
  final ChatMsg msg;
  final ChatEngine engine;

  @override
  Widget build(BuildContext context) {
    final p = engine.persona;
    if (!msg.fromBot) {
      return _Appear(
        fromLeft: false,
        child: Align(
          alignment: Alignment.centerRight,
          child: Container(
            margin: const EdgeInsets.only(left: 60, bottom: 10),
            constraints: const BoxConstraints(maxWidth: 480),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: msg.live ? [lighten(NsColors.pink, 0.55), lighten(NsColors.pink, 0.35)] : [lighten(NsColors.pink, 0.22), NsColors.pink]),
              borderRadius: const BorderRadius.only(topLeft: Radius.circular(22), topRight: Radius.circular(22), bottomLeft: Radius.circular(22), bottomRight: Radius.circular(6)),
              boxShadow: [BoxShadow(color: NsColors.pink.withOpacity(0.35), blurRadius: 12, offset: const Offset(0, 6))],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (msg.live) ...[const Icon(Icons.mic_rounded, color: Colors.white, size: 18), const SizedBox(width: 6)],
              Flexible(
                child: Text(msg.live ? '${msg.text}…' : msg.text,
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15.5, fontStyle: msg.live ? FontStyle.italic : FontStyle.normal)),
              ),
            ]),
          ),
        ),
      );
    }
    return _Appear(
      fromLeft: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10, right: 40),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          _MiniAvatar(persona: p),
          const SizedBox(width: 8),
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color(0xFFFFF6FA)]),
                borderRadius: const BorderRadius.only(topLeft: Radius.circular(22), topRight: Radius.circular(22), bottomRight: Radius.circular(22), bottomLeft: Radius.circular(6)),
                border: Border.all(color: p.color.withOpacity(0.18), width: 1.5),
                boxShadow: [BoxShadow(color: p.color.withOpacity(0.16), blurRadius: 14, offset: const Offset(0, 6))],
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Flexible(
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: msg.text.substring(0, msg.shown.clamp(0, msg.text.length))),
                        if (msg.writing) TextSpan(text: ' ▍', style: TextStyle(color: p.color)),
                        // le reste, invisible : la bulle garde sa taille finale (pas de saut)
                        if (msg.writing) TextSpan(text: msg.text.substring(msg.shown.clamp(0, msg.text.length)), style: const TextStyle(color: Colors.transparent)),
                      ]),
                      style: const TextStyle(color: NsColors.ink, fontSize: 15.5, height: 1.35, fontWeight: FontWeight.w500),
                    ),
                  ),
                  // réécouter
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => engine.speak(msg.text),
                    child: Padding(padding: const EdgeInsets.all(4), child: Icon(Icons.volume_up_rounded, size: 18, color: p.color.withOpacity(0.7))),
                  ),
                ]),
                if (msg.extra != null && !msg.writing) ...[const SizedBox(height: 10), msg.extra!],
              ]),
            ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _MiniAvatar extends StatelessWidget {
  const _MiniAvatar({required this.persona});
  final ChatPersona persona;

  @override
  Widget build(BuildContext context) => Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(colors: persona.bg),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: [BoxShadow(color: persona.color.withOpacity(0.3), blurRadius: 6, offset: const Offset(0, 3))],
        ),
        child: ClipOval(child: Image.asset(persona.asset, fit: BoxFit.cover)),
      );
}

/// « … » pendant que l'avatar écrit.
class TypingBubble extends StatefulWidget {
  const TypingBubble({super.key, required this.persona});
  final ChatPersona persona;

  @override
  State<TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<TypingBubble> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          _MiniAvatar(persona: widget.persona),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.only(topLeft: Radius.circular(22), topRight: Radius.circular(22), bottomRight: Radius.circular(22), bottomLeft: Radius.circular(6)),
              boxShadow: [BoxShadow(color: widget.persona.color.withOpacity(0.15), blurRadius: 10, offset: const Offset(0, 5))],
            ),
            // trois boutons de fleur qui s'ouvrent l'un après l'autre
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => Row(children: [
                for (var k = 0; k < 3; k++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: CustomPaint(
                      size: const Size(18, 18),
                      painter: _BudPainter(
                        open: math.max(0.0, math.sin((_c.value - k * 0.22) * 2 * math.pi)),
                        color: widget.persona.color,
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ]),
      );
}

// ------------------------------------------------------------------ réponses rapides

class QuickReplies extends StatelessWidget {
  const QuickReplies({super.key, required this.options, required this.onPick, required this.color});
  final List<String> options;
  final ValueChanged<String> onPick;
  final Color color;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: Wrap(
          key: ValueKey(options.join('|')),
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            for (var i = 0; i < options.length; i++)
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: 300 + 70 * i),
                curve: Curves.easeOutBack,
                builder: (context, v, c) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: c)),
                child: _ReplyChip(label: options[i], color: color, onTap: () => onPick(options[i])),
              ),
          ],
        ),
      );
}

class _ReplyChip extends StatefulWidget {
  const _ReplyChip({required this.label, required this.color, required this.onTap});
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  State<_ReplyChip> createState() => _ReplyChipState();
}

class _ReplyChipState extends State<_ReplyChip> with SingleTickerProviderStateMixin {
  bool _hover = false, _down = false, _picked = false;
  late final AnimationController _burst = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.color;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) {
          if (_picked) return;
          setState(() {
            _down = false;
            _picked = true;
          });
          // une petite gerbe de pétales, puis la réponse part
          _burst.forward(from: 0);
          Future.delayed(const Duration(milliseconds: 230), () {
            if (mounted) _picked = false;
            widget.onTap();
          });
        },
        child: CustomPaint(
          foregroundPainter: _PetalBurstPainter(_burst, c),
          child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          transform: Matrix4.translationValues(0, _down ? 2 : (_hover ? -3 : 0), 0),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: _hover ? [lighten(c, 0.3), c] : const [Colors.white, Color(0xFFFFF0F7)],
            ),
            border: Border.all(color: _hover ? darken(c, 0.1) : c.withOpacity(0.45), width: 2),
            boxShadow: [
              BoxShadow(color: c.withOpacity(_hover ? 0.4 : 0.18), blurRadius: _hover ? 16 : 8, offset: Offset(0, _down ? 1 : 5)),
              BoxShadow(color: darken(c, 0.25).withOpacity(_hover ? 0.9 : 0.25), offset: Offset(0, _down ? 1 : 3)),
            ],
          ),
          child: Text(widget.label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _hover ? Colors.white : darken(c, 0.15))),
        ),
        ),
      ),
    );
  }
}

/// Pétales qui jaillissent d'une bulle touchée.
class _PetalBurstPainter extends CustomPainter {
  _PetalBurstPainter(this.t, this.color) : super(repaint: t);
  final Animation<double> t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    if (v == 0 || v == 1) return;
    final c = size.center(Offset.zero);
    final paint = Paint();
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi * 2 / 12 + (i.isEven ? 0.2 : -0.1);
      final d = (size.shortestSide * 0.4 + 46) * Curves.easeOutCubic.transform(v);
      final p = c + Offset(math.cos(a) * (d + size.width * 0.25), math.sin(a) * d * 0.8);
      paint.color = (i % 3 == 0 ? Colors.white : (i.isEven ? color : lighten(color, 0.35))).withOpacity((1 - v) * 0.95);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(a + v * 3);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 10 * (1 - v * 0.4), height: 6 * (1 - v * 0.4)), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _PetalBurstPainter old) => false;
}

/// Petit bouton de fleur (5 pétales) : [open] 0 = fermé, 1 = ouvert.
class _BudPainter extends CustomPainter {
  _BudPainter({required this.open, required this.color});
  final double open;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final len = r * (0.45 + 0.55 * open), wid = len * (0.45 + 0.25 * open);
    final petal = Paint()..color = Color.lerp(lighten(color, 0.35), color, 0.4 + 0.6 * open)!;
    for (var i = 0; i < 5; i++) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(i * 2 * math.pi / 5 + (1 - open) * 0.5);
      canvas.drawPath(
          Path()
            ..moveTo(0, 0)
            ..cubicTo(wid, -len * 0.25, wid * 0.8, -len, 0, -len)
            ..cubicTo(-wid * 0.8, -len, -wid, -len * 0.25, 0, 0),
          petal);
      canvas.restore();
    }
    canvas.drawCircle(c, r * (0.16 + 0.1 * open), Paint()..color = const Color(0xFFFFC857));
  }

  @override
  bool shouldRepaint(covariant _BudPainter old) => old.open != open || old.color != color;
}

/// Progression en fleur : un pétale se colore à chaque réponse.
class PetalProgress extends StatelessWidget {
  const PetalProgress({super.key, required this.done, required this.total, this.color = NsColors.pink, this.size = 120});
  final int done, total;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        TweenAnimationBuilder<double>(
          tween: Tween(end: done.toDouble()),
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutBack,
          builder: (context, v, _) => CustomPaint(
            size: Size.square(size),
            painter: _PetalProgressPainter(v, math.max(total, 1), color),
            child: SizedBox.square(
              dimension: size,
              child: Center(
                child: Text('$done/$total', style: TextStyle(fontSize: size * 0.15, fontWeight: FontWeight.w900, color: darken(color, 0.2))),
              ),
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(done >= total && total > 0 ? 'ta fleur est complète 🌸' : 'une réponse = un pétale',
            style: const TextStyle(fontSize: 12, color: NsColors.sub, fontWeight: FontWeight.w700)),
      ]);
}

class _PetalProgressPainter extends CustomPainter {
  _PetalProgressPainter(this.done, this.total, this.color);
  final double done;
  final int total;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final R = size.shortestSide / 2;
    final len = R * 0.62, wid = R * 2 * math.pi / total * 0.36;
    for (var i = 0; i < total; i++) {
      final fill = (done - i).clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(i * 2 * math.pi / total);
      final path = Path()
        ..moveTo(0, -R * 0.3)
        ..cubicTo(wid, -R * 0.42, wid * 0.9, -R * 0.3 - len, 0, -R * 0.3 - len)
        ..cubicTo(-wid * 0.9, -R * 0.3 - len, -wid, -R * 0.42, 0, -R * 0.3);
      canvas.drawPath(path, Paint()..color = const Color(0xFFFBE3EE));
      if (fill > 0) {
        canvas.save();
        canvas.scale(0.4 + 0.6 * fill);
        canvas.drawPath(
            path,
            Paint()
              ..shader = LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [color, lighten(color, 0.35)])
                  .createShader(Rect.fromLTWH(-wid, -R, wid * 2, R)));
        canvas.restore();
      }
      canvas.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white);
      canvas.restore();
    }
    canvas.drawCircle(c, R * 0.3, Paint()..color = Colors.white);
    canvas.drawCircle(c, R * 0.3, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFFFFC857));
  }

  @override
  bool shouldRepaint(covariant _PetalProgressPainter old) => old.done != done || old.total != total || old.color != color;
}

// ------------------------------------------------------------------ écran de discussion

/// Mise en page : la scène de l'avatar (gauche sur grand écran, en haut sur téléphone) + la discussion.
/// Le bas de la discussion vient du moteur : bulles de réponse, bouton micro, champ de texte.
class AvatarChat extends StatefulWidget {
  const AvatarChat({super.key, required this.engine, this.stageExtra, this.showInput = false, this.inputHint = 'Écris ta réponse…', this.bloom});
  final ChatEngine engine;
  /// Planète fleurie qui tourne derrière l'avatar (null = pas de planète).
  final BloomPalette? bloom;
  final Widget? stageExtra;
  /// Champ de texte toujours visible (sinon seulement quand une réponse libre est attendue).
  final bool showInput;
  final String inputHint;

  @override
  State<AvatarChat> createState() => _AvatarChatState();
}

class _AvatarChatState extends State<AvatarChat> {
  final _scroll = ScrollController();
  int _lastCount = -1;

  @override
  void initState() {
    super.initState();
    widget.engine.addListener(_toEnd);
  }

  @override
  void dispose() {
    widget.engine.removeListener(_toEnd);
    _scroll.dispose();
    super.dispose();
  }

  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final max = _scroll.position.maxScrollExtent;
      if (widget.engine.messages.length != _lastCount) {
        _lastCount = widget.engine.messages.length;
        _scroll.animateTo(max, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      } else if (max - _scroll.offset < 160) {
        _scroll.jumpTo(max);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.engine;
    return ListenableBuilder(
      listenable: e,
      builder: (context, _) => LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth > 820;
        final panel = _panel(e);
        if (wide) {
          return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(width: 300, child: _stage(e, big: true)),
            const SizedBox(width: 18),
            Expanded(child: panel),
          ]);
        }
        return Column(children: [_stage(e, big: false), const SizedBox(height: 10), Expanded(child: panel)]);
      }),
    );
  }

  String _status(ChatEngine e) {
    if (e.talking) return 'parle…';
    if (e.typing) return 'écrit…';
    if (e.listening) return 't’écoute 🎙️';
    if (e.waiting) return 'attend ta réponse';
    return 'en ligne';
  }

  Widget _stage(ChatEngine e, {required bool big}) {
    final p = e.persona;
    final status = Row(mainAxisSize: MainAxisSize.min, children: [
      SoundBars(active: e.talking || e.listening, color: e.listening ? NsColors.pink : p.color, height: big ? 18 : 14),
      const SizedBox(width: 8),
      Text(_status(e), style: TextStyle(fontWeight: FontWeight.w800, color: e.listening ? NsColors.pink : p.color)),
    ]);
    final mute = IconButton(
      tooltip: e.muted ? 'Activer la voix' : 'Couper la voix',
      onPressed: e.toggleMute,
      style: IconButton.styleFrom(backgroundColor: Colors.white, shadowColor: p.color, elevation: 4),
      icon: Icon(e.muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: p.color),
    );
    if (!big) {
      return GlassPanel(
        radius: 30,
        padding: const EdgeInsets.fromLTRB(4, 4, 14, 4),
        child: Row(children: [
          widget.bloom == null
              ? TalkingAvatar(persona: p, talking: e.talking, size: 64)
              : SizedBox.square(
                  dimension: 72,
                  child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                    IgnorePointer(child: OverflowBox(maxWidth: 140, maxHeight: 140, child: BloomPlanet(palette: widget.bloom!, size: 140, turnSeconds: 30))),
                    TalkingAvatar(persona: p, talking: e.talking, size: 64),
                  ]),
                ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: NsColors.ink)),
              status,
              if (widget.stageExtra != null) Padding(padding: const EdgeInsets.only(top: 4), child: widget.stageExtra!),
            ]),
          ),
          mute,
        ]),
      );
    }
    // Emna « flotte » à gauche, sans carte : face à face avec la discussion
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 16),
      child: SingleChildScrollView(
        child: Column(children: [
          Align(alignment: Alignment.topRight, child: mute),
          if (widget.bloom == null)
            TalkingAvatar(persona: p, talking: e.talking, size: 170)
          else
            // l'avatar devant sa planète fleurie qui tourne
            SizedBox(
              height: 230,
              width: double.infinity,
              child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                IgnorePointer(child: OverflowBox(maxWidth: 360, maxHeight: 360, child: BloomPlanet(palette: widget.bloom!, size: 360, turnSeconds: 36))),
                TalkingAvatar(persona: p, talking: e.talking, size: 160),
              ]),
            ),
          Text(p.name, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: NsColors.ink, shadows: [Shadow(color: Colors.white, offset: Offset(0, 2))])),
          Text(p.role, textAlign: TextAlign.center, style: const TextStyle(color: NsColors.sub, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), decoration: insetDecoration(color: p.bg.first), child: status),
          if (widget.stageExtra != null) ...[const SizedBox(height: 16), widget.stageExtra!],
        ]),
      ),
    );
  }

  Widget _panel(ChatEngine e) {
    final showText = widget.showInput || (e.waiting && e.allowFree);
    return ClayCard(
      radius: 34,
      lift: false,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(children: [
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.only(bottom: 8),
            children: [
              for (var i = 0; i < e.messages.length; i++) ChatBubble(key: ValueKey(e.messages[i]), msg: e.messages[i], engine: e),
              if (e.typing) TypingBubble(persona: e.persona),
            ],
          ),
        ),
        const Divider(height: 18, color: Color(0x14000000)),
        if (e.waiting && e.options.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SizedBox(width: double.infinity, child: QuickReplies(options: e.options, onPick: e.pick, color: e.persona.color)),
          ),
        Row(children: [
          if (canListen) _MicButton(engine: e),
          if (canListen) const SizedBox(width: 10),
          Expanded(
            child: showText
                ? ChatInput(color: e.persona.color, hint: widget.inputHint, onSend: e.submitText)
                : Text(
                    e.listening
                        ? 'Je t’écoute… parle normalement 🎙️'
                        : e.waiting
                            ? (canListen ? 'Réponds à voix haute, ou touche une bulle.' : 'Touche une bulle pour répondre.')
                            : '',
                    style: const TextStyle(color: NsColors.sub, fontWeight: FontWeight.w600),
                  ),
          ),
        ]),
      ]),
    );
  }
}

/// Gros bouton micro : pulse quand il écoute.
class _MicButton extends StatefulWidget {
  const _MicButton({required this.engine});
  final ChatEngine engine;

  @override
  State<_MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<_MicButton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.engine;
    final on = e.listening;
    final col = e.micBlocked ? Colors.grey : (on ? NsColors.pink : e.persona.color);
    return Tooltip(
      message: e.micBlocked ? 'Micro refusé par Chrome' : (on ? 'Arrêter l’écoute' : 'Parler'),
      child: GestureDetector(
        onTap: e.micTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => SizedBox(
              width: 58,
              height: 58,
              child: Stack(alignment: Alignment.center, children: [
                if (on)
                  Container(
                    width: 46 + 14 * _c.value,
                    height: 46 + 14 * _c.value,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: col.withOpacity(0.3 * (1 - _c.value))),
                  ),
                Orb(color: col, size: 46, child: Icon(on ? Icons.stop_rounded : (e.micBlocked ? Icons.mic_off_rounded : Icons.mic_rounded), color: Colors.white, size: 24)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Champ de saisie libre + bouton envoyer.
class ChatInput extends StatefulWidget {
  const ChatInput({super.key, required this.onSend, required this.color, this.hint = 'Écris ta question…'});
  final ValueChanged<String> onSend;
  final Color color;
  final String hint;

  @override
  State<ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<ChatInput> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _go() {
    final t = _c.text.trim();
    if (t.isEmpty) return;
    _c.clear();
    widget.onSend(t);
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(18, 4, 6, 4),
        decoration: insetDecoration(color: const Color(0xFFF7ECF6)),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _c,
              onSubmitted: (_) => _go(),
              decoration: InputDecoration(border: InputBorder.none, hintText: widget.hint, hintStyle: const TextStyle(color: NsColors.sub)),
            ),
          ),
          GestureDetector(
            onTap: _go,
            child: MouseRegion(cursor: SystemMouseCursors.click, child: Orb(color: widget.color, size: 44, child: const Icon(Icons.send_rounded, color: Colors.white, size: 20))),
          ),
        ]),
      );
}
