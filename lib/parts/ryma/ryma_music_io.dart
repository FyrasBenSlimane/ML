import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

/// Phone / desktop player for the lullaby (Android, iOS…): the audioplayers package, looped, with the same gentle
/// fade-in as the web. The little sounds mix with it instead of pausing it.
const supported = true;
const _maxVolume = 0.35;

AudioPlayer? _player;
Timer? _fade;
bool _mixing = false;

/// audioplayers reads assets relative to 'assets/'.
String _src(String asset) => asset.replaceFirst('assets/', '');

Future<void> _mix() async {
  if (_mixing) return;
  _mixing = true;
  await AudioPlayer.global.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
}

Future<bool> play(String asset) async {
  try {
    await _mix();
    final p = _player ??= AudioPlayer();
    await p.setReleaseMode(ReleaseMode.loop);
    await p.play(AssetSource(_src(asset)), volume: 0);
    _fade?.cancel();
    var v = 0.0;
    _fade = Timer.periodic(const Duration(milliseconds: 80), (timer) {
      v = (v + 0.015).clamp(0.0, _maxVolume);
      p.setVolume(v);
      if (v >= _maxVolume) timer.cancel();
    });
    return true;
  } catch (_) {
    return false; // no audio on this device: stay silent
  }
}

void stop() {
  _fade?.cancel();
  _player?.stop().catchError((Object _) {});
}

/// A short sound effect, fire and forget (a fresh player each time, so pops can overlap; freed when it ends).
void playOnce(String asset) {
  () async {
    try {
      await _mix();
      final p = AudioPlayer();
      p.onPlayerComplete.first.then((_) => p.dispose());
      await p.play(AssetSource(_src(asset)), volume: 0.6);
    } catch (_) {
      // no audio on this device: stay silent
    }
  }();
}

AudioPlayer? _voice;
StreamSubscription<void>? _voiceDone;

/// Richa's voice: one line at a time (a new line stops the previous one); onEnd when it finishes or cannot play.
void voice(String asset, void Function() onEnd) {
  () async {
    try {
      await _mix();
      final p = _voice ??= AudioPlayer();
      await p.stop();
      await _voiceDone?.cancel();
      _voiceDone = p.onPlayerComplete.listen((_) => onEnd());
      await p.play(AssetSource(_src(asset)));
    } catch (_) {
      onEnd(); // no audio on this device
    }
  }();
}

void stopVoice() {
  _voiceDone?.cancel();
  _voice?.stop().catchError((Object _) {});
}
