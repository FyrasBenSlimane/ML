import 'package:flutter/widgets.dart';

import 'ryma_music_io.dart' if (dart.library.js_interop) 'ryma_music_web.dart' as impl;

/// RYMA'S PART — the Pinky Promise lullaby: an original music-box + harp loop, synthesised by
/// ml/ryma/compose_lullaby.py (no licence issue). Only inside Ryma's part (RymaMusicScope), ON by default;
/// the switch in « Moi » mutes it. Browsers allow sound only after a tap: if refused, it starts on the first tap.
/// Web: the browser's own <audio>; phones: the audioplayers package (ryma_music_io.dart).
class RymaMusic {
  RymaMusic._();

  static const asset = 'assets/audio/ryma/pinky_lullaby.wav';

  /// true while the lullaby plays (drives the music button).
  static final playing = ValueNotifier<bool>(false);

  static bool get supported => impl.supported;

  /// On by default; muting in « Moi » or with the music button keeps it off until switched on again.
  static bool wanted = true;
  static bool _starting = false;

  /// Plays if wanted and not already playing (a refused start is retried on the next tap).
  static Future<void> start() async {
    if (!wanted || playing.value || _starting) return;
    _starting = true;
    playing.value = await impl.play(asset);
    _starting = false;
  }

  static Future<void> toggle() async {
    wanted = !playing.value;
    if (wanted) {
      await start();
    } else {
      stop();
    }
  }

  static void stop() {
    impl.stop();
    playing.value = false;
  }
}

/// Wraps the screens of Ryma's part: the lullaby plays while one of them is open and stops when her part is left.
/// Each tap retries the start, so the music begins even where the browser refused it before the first gesture.
class RymaMusicScope extends StatefulWidget {
  const RymaMusicScope({super.key, required this.child});
  final Widget child;

  @override
  State<RymaMusicScope> createState() => _RymaMusicScopeState();
}

class _RymaMusicScopeState extends State<RymaMusicScope> {
  /// Scopes alive (onboarding → home swaps one for another without a silence).
  static int _open = 0;

  @override
  void initState() {
    super.initState();
    _open++;
    RymaMusic.start();
  }

  @override
  void dispose() {
    if (--_open == 0) RymaMusic.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Listener(behavior: HitTestBehavior.translucent, onPointerDown: (_) => RymaMusic.start(), child: widget.child);
}

/// The little sounds of the garden (original, from ml/ryma/compose_sfx.py): a pop for buttons and buds, a
/// sparkle when a streak flower blooms, two chimes when a gentle hello leaves. Always after a tap.
class RymaSfx {
  RymaSfx._();

  static void pop() => impl.playOnce('assets/audio/ryma/pop.wav');
  static void bloom() => impl.playOnce('assets/audio/ryma/bloom.wav');
  static void hello() => impl.playOnce('assets/audio/ryma/hello.wav');
}
