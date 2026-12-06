import 'package:flutter/widgets.dart';

import 'ryma_i18n.dart';
import 'ryma_music_io.dart' if (dart.library.js_interop) 'ryma_music_web.dart' as impl;

/// RYMA'S PART — Richa's voice: a teenage girl (Ava made younger in French and English, Reem — the Tunisian voice —
/// in Arabic), recorded by ml/ryma/make_fulla_voice.py → assets/audio/ryma/richa_<line>_<fr|en|ar>.mp3.
/// She says each bubble once when it appears, and again when she is tapped; the switch in « Moi » silences her.
class RichaVoice {
  RichaVoice._();

  /// The lines she can say (the same list as RICHA_LINES in make_fulla_voice.py).
  static const lines = {
    'q1', 'q2', 'q3', 'q4', 'q5', 'ob1', 'tip0', 'tip1', 'tip2', 'tip3', 'tip4', //
    'checkIntro', 'noticedT', 'courtQuinze', 'friendsIntro', 'allOpen', 'gatesHint', 'promiseIntro',
  };

  /// The switch in « Moi » (on by default).
  static final on = ValueNotifier<bool>(true);

  /// The line she is saying now (null = quiet): her mouth moves while it is hers.
  static final speaking = ValueNotifier<String?>(null);

  /// Says [line] in the current language (nothing if she is switched off or the line has no recording).
  static void say(String line) {
    if (!on.value || !lines.contains(line)) return;
    speaking.value = line;
    impl.voice('assets/audio/ryma/richa_${line}_${rymaLang.value.name}.mp3', () {
      if (speaking.value == line) speaking.value = null;
    });
  }

  static void stop() {
    impl.stopVoice();
    speaking.value = null;
  }
}
