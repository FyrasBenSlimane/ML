import 'package:flutter/foundation.dart';

import 'ryma_music_stub.dart' if (dart.library.js_interop) 'ryma_music_web.dart' as impl;

/// RYMA'S PART — the Pinky Promise lullaby: an original music-box + harp loop, synthesised by
/// ml/ryma/compose_lullaby.py (no licence issue). It only starts after a tap (browsers forbid sound
/// before a gesture) and a visible button mutes it. Web: the browser's own <audio>, no extra package.
class RymaMusic {
  RymaMusic._();

  static const asset = 'assets/audio/ryma/pinky_lullaby.wav';

  /// true while the lullaby plays (drives the music button).
  static final playing = ValueNotifier<bool>(false);

  static bool get supported => impl.supported;

  static Future<void> toggle() async {
    if (playing.value) {
      stop();
    } else {
      playing.value = await impl.play(asset);
    }
  }

  static void stop() {
    impl.stop();
    playing.value = false;
  }
}

/// The little sounds of the garden (original, from ml/ryma/compose_sfx.py): a pop for buttons and buds, a
/// sparkle when a streak flower blooms, two chimes when a gentle hello leaves. Always after a tap.
class RymaSfx {
  RymaSfx._();

  static void pop() => impl.playOnce('assets/audio/ryma/pop.wav');
  static void bloom() => impl.playOnce('assets/audio/ryma/bloom.wav');
  static void hello() => impl.playOnce('assets/audio/ryma/hello.wav');
}
