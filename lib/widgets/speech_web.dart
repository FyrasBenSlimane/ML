// Version web : voix (enregistrements naturels, sinon speechSynthesis) + écoute (SpeechRecognition de Chrome), en français.
import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;

import 'voice_clips.dart';

bool get _ok => globalContext.has('speechSynthesis') && globalContext.has('SpeechSynthesisUtterance');

/// La meilleure voix française du navigateur : d'abord une voix « naturelle » féminine (Edge, Chrome), puis une voix
/// féminine classique, puis n'importe quelle voix française (jamais une voix anglaise qui lirait mal le français).
JSObject? _frenchVoice() {
  final synth = globalContext['speechSynthesis'] as JSObject;
  final voices = synth.callMethod<JSArray<JSObject>>('getVoices'.toJS).toDart;
  const female = ['denise', 'vivienne', 'eloise', 'brigitte', 'coralie', 'jacqueline', 'josephine', 'yvette', 'celeste',
      'julie', 'hortense', 'amelie', 'audrey', 'marie', 'female', 'google français'];
  JSObject? best;
  var bestScore = -1;
  for (final v in voices) {
    final lang = (v['lang'] as JSString?)?.toDart ?? '';
    if (!lang.toLowerCase().startsWith('fr')) continue;
    final name = ((v['name'] as JSString?)?.toDart ?? '').toLowerCase();
    final score = (female.any(name.contains) ? 2 : 0) + (name.contains('natural') || name.contains('online') || name.contains('google') ? 1 : 0);
    if (score > bestScore) {
      best = v;
      bestScore = score;
    }
  }
  return best;
}

@JS('Audio')
extension type _Audio._(JSObject _) implements JSObject {
  external _Audio(String src);
  external JSPromise<JSAny?> play();
  external void pause();
  external set onended(JSFunction? f);
  external set onerror(JSFunction? f);
  external double get currentTime;
  external double get duration;
}

_Audio? _clip;
Timer? _clipTimer;

/// Joue l'enregistrement naturel d'une phrase (VoiceClips) ; onBoundary suit la position dans le fichier, pour que
/// le texte s'écrive au rythme de la voix. Si le navigateur refuse, la voix du navigateur prend le relais.
void _speakClip(String asset, String text, {double pitch = 1.1, double rate = 1.0, void Function()? onEnd, void Function(int charIndex)? onBoundary}) {
  stopSpeaking();
  final a = _clip = _Audio(ui_web.assetManager.getAssetUrl(asset));
  var done = false;
  void finish() {
    if (done) return;
    done = true;
    _clipTimer?.cancel();
    onEnd?.call();
  }

  void ended(JSAny? _) => finish();
  a.onended = ended.toJS;
  a.onerror = ended.toJS;
  if (onBoundary != null) {
    _clipTimer = Timer.periodic(const Duration(milliseconds: 80), (_) {
      final d = a.duration;
      if (d.isFinite && d > 0) onBoundary((a.currentTime / d * text.length).floor());
    });
  }
  a.play().toDart.catchError((Object _) {
    if (done || !identical(_clip, a)) return null;
    _clipTimer?.cancel();
    done = true;
    _speakSynth(text, pitch: pitch, rate: rate, onEnd: onEnd, onBoundary: onBoundary);
    return null;
  });
}

/// Joue une phrase enregistrée à l'avance (voix naturelle, même son sur tous les appareils).
/// Renvoie false si le fichier manque ou si le navigateur refuse : on lit alors le texte avec speakNow.
Future<bool> playVoice(String asset, {void Function()? onEnd}) async {
  stopSpeaking();
  try {
    final a = _clip = _Audio(ui_web.assetManager.getAssetUrl(asset));
    if (onEnd != null) {
      void done(JSAny? _) => onEnd();
      a.onended = done.toJS;
    }
    await a.play().toDart;
    return true;
  } catch (_) {
    return false;
  }
}

/// Lit la phrase. onBoundary donne la position (caractère) du mot en cours : sert à écrire le texte en même temps.
/// Une phrase enregistrée (VoiceClips) est jouée avec sa voix naturelle ; les autres, avec la voix du navigateur.
void speakNow(String text, {double pitch = 1.1, double rate = 1.0, void Function()? onEnd, void Function(int charIndex)? onBoundary}) {
  final clip = text.isEmpty ? null : VoiceClips.find(text);
  if (clip != null) {
    _speakClip(clip, text, pitch: pitch, rate: rate, onEnd: onEnd, onBoundary: onBoundary);
    return;
  }
  _speakSynth(text, pitch: pitch, rate: rate, onEnd: onEnd, onBoundary: onBoundary);
}

void _speakSynth(String text, {double pitch = 1.1, double rate = 1.0, void Function()? onEnd, void Function(int charIndex)? onBoundary}) {
  if (!_ok || text.isEmpty) {
    onEnd?.call();
    return;
  }
  final synth = globalContext['speechSynthesis'] as JSObject;
  final ctor = globalContext['SpeechSynthesisUtterance'] as JSFunction;
  final u = ctor.callAsConstructor<JSObject>(text.toJS);
  u['lang'] = 'fr-FR'.toJS;
  u['pitch'] = pitch.toJS;
  u['rate'] = rate.toJS;
  final v = _frenchVoice();
  if (v != null) u['voice'] = v;
  if (onEnd != null) {
    void done(JSAny? _) => onEnd();
    u['onend'] = done.toJS;
    u['onerror'] = done.toJS;
  }
  if (onBoundary != null) {
    void bound(JSObject e) {
      final ci = e['charIndex'];
      if (ci != null) onBoundary((ci as JSNumber).toDartInt);
    }
    u['onboundary'] = bound.toJS;
  }
  synth.callMethod('speak'.toJS, u);
}

void stopSpeaking() {
  _clipTimer?.cancel();
  _clip?.pause();
  if (_ok) (globalContext['speechSynthesis'] as JSObject).callMethod('cancel'.toJS);
}

// ------------------------------------------------------------------ écoute (micro)

JSObject? _rec;

bool get canListen => globalContext.has('SpeechRecognition') || globalContext.has('webkitSpeechRecognition');

/// Écoute une phrase. onResult(texte, final) en direct ; onEnd quand le micro s'arrête ; onError('not-allowed', 'no-speech'…).
void startListening({required void Function(String text, bool isFinal) onResult, required void Function() onEnd, void Function(String error)? onError}) {
  if (!canListen) {
    onEnd();
    return;
  }
  stopListening();
  final ctor = (globalContext.has('SpeechRecognition') ? globalContext['SpeechRecognition'] : globalContext['webkitSpeechRecognition']) as JSFunction;
  final rec = ctor.callAsConstructor<JSObject>();
  rec['lang'] = 'fr-FR'.toJS;
  rec['interimResults'] = true.toJS;
  rec['continuous'] = false.toJS;
  rec['maxAlternatives'] = 1.toJS;
  void res(JSObject e) {
    final results = e['results'] as JSObject;
    final n = (results['length'] as JSNumber).toDartInt;
    final b = StringBuffer();
    var fin = false;
    for (var i = 0; i < n; i++) {
      final r = results.callMethod<JSObject>('item'.toJS, i.toJS);
      final alt = r.callMethod<JSObject>('item'.toJS, 0.toJS);
      b.write((alt['transcript'] as JSString).toDart);
      fin = (r['isFinal'] as JSBoolean).toDart;
    }
    onResult(b.toString().trim(), fin);
  }

  void end(JSAny? _) {
    if (identical(_rec, rec)) _rec = null;
    onEnd();
  }

  void err(JSObject e) {
    final code = (e['error'] as JSString?)?.toDart ?? 'error';
    onError?.call(code);
  }

  rec['onresult'] = res.toJS;
  rec['onend'] = end.toJS;
  rec['onerror'] = err.toJS;
  _rec = rec;
  try {
    rec.callMethod('start'.toJS);
  } catch (_) {
    _rec = null;
    onEnd();
  }
}

void stopListening() {
  final r = _rec;
  _rec = null;
  if (r != null) {
    try {
      r.callMethod('abort'.toJS);
    } catch (_) {}
  }
}

/// Termine la phrase en cours en GARDANT ce qui a été entendu (stop) — stopListening, lui, l'abandonne (abort).
void finishListening() {
  final r = _rec;
  if (r == null) return;
  try {
    r.callMethod('stop'.toJS);
  } catch (_) {}
}
