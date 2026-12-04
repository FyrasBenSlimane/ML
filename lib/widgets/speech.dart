// Voix des avatars : synthèse vocale du navigateur (web) ; muet ailleurs.
export 'speech_stub.dart' if (dart.library.js_interop) 'speech_web.dart';

/// Retire les émojis et symboles avant la lecture à voix haute.
String cleanForSpeech(String t) =>
    t.replaceAll(RegExp(r"[^\p{L}\p{N}\s.,;:!?'’()%°-]", unicode: true), '').replaceAll(RegExp(r'\s+'), ' ').trim();
