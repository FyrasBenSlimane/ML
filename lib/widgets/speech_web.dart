// Version web : voix (speechSynthesis) + écoute (SpeechRecognition de Chrome), en français.
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

bool get _ok => globalContext.has('speechSynthesis') && globalContext.has('SpeechSynthesisUtterance');

JSObject? _frenchVoice() {
  final synth = globalContext['speechSynthesis'] as JSObject;
  final voices = synth.callMethod<JSArray<JSObject>>('getVoices'.toJS).toDart;
  JSObject? any;
  for (final v in voices) {
    final lang = (v['lang'] as JSString?)?.toDart ?? '';
    if (!lang.toLowerCase().startsWith('fr')) continue;
    any ??= v;
    final name = ((v['name'] as JSString?)?.toDart ?? '').toLowerCase();
    // voix féminines courantes (Windows, Chrome, macOS)
    if (name.contains('denise') || name.contains('julie') || name.contains('hortense') || name.contains('amelie') ||
        name.contains('audrey') || name.contains('vivienne') || name.contains('female')) {
      return v;
    }
  }
  return any;
}

/// Lit la phrase. onBoundary donne la position (caractère) du mot en cours : sert à écrire le texte en même temps.
void speakNow(String text, {double pitch = 1.1, double rate = 1.0, void Function()? onEnd, void Function(int charIndex)? onBoundary}) {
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
