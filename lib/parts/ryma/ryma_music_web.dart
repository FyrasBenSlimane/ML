import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

/// Web player for the lullaby: the browser's own HTMLAudioElement, looped, with a gentle fade-in.
@JS('Audio')
extension type _Audio._(JSObject _) implements JSObject {
  external _Audio(String src);
  external JSPromise<JSAny?> play();
  external void pause();
  external set loop(bool value);
  external double get volume;
  external set volume(double value);
  external set onended(JSFunction? f);
  external set onerror(JSFunction? f);
}

const supported = true;
const _maxVolume = 0.35;

_Audio? _audio;
Timer? _fade;

Future<bool> play(String asset) async {
  try {
    final audio = _audio ??= _Audio(ui_web.assetManager.getAssetUrl(asset))..loop = true;
    audio.volume = 0;
    await audio.play().toDart;
    _fade?.cancel();
    _fade = Timer.periodic(const Duration(milliseconds: 80), (timer) {
      final v = audio.volume + 0.015;
      audio.volume = v >= _maxVolume ? _maxVolume : v;
      if (v >= _maxVolume) timer.cancel();
    });
    return true;
  } catch (_) {
    return false; // file not bundled yet, or the browser refused: stay silent
  }
}

void stop() {
  _fade?.cancel();
  _audio?.pause();
}

/// A short sound effect, fire and forget (a fresh element each time, so pops can overlap).
void playOnce(String asset) {
  try {
    final a = _Audio(ui_web.assetManager.getAssetUrl(asset))..volume = 0.6;
    a.play().toDart.catchError((Object _) => null);
  } catch (_) {
    // not bundled yet, or the browser refused: stay silent
  }
}

_Audio? _voice;

/// Richa's voice: one line at a time (a new line stops the previous one); onEnd when it finishes or cannot play.
void voice(String asset, void Function() onEnd) {
  stopVoice();
  try {
    final a = _voice = _Audio(ui_web.assetManager.getAssetUrl(asset))..volume = 1;
    var done = false;
    void finish(JSAny? _) {
      if (done) return;
      done = true;
      onEnd();
    }

    a.onended = finish.toJS;
    a.onerror = finish.toJS;
    a.play().toDart.catchError((Object _) {
      finish(null); // the browser refused before a first tap: she stays quiet this time
      return null;
    });
  } catch (_) {
    onEnd();
  }
}

void stopVoice() => _voice?.pause();
