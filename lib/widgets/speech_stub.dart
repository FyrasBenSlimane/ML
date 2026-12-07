// Version sans navigateur (APK, bureau) : pas de voix de synthèse ni de micro. Les phrases enregistrées
// (VoiceClips, voix naturelle) sont jouées avec audioplayers ; les autres, on simule seulement la durée.
import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

import 'voice_clips.dart';

AudioPlayer? _clip;
StreamSubscription<void>? _done;
Timer? _clipTimer;

/// Joue une phrase enregistrée à l'avance. Renvoie false si elle n'a pas pu être jouée.
Future<bool> playVoice(String asset, {void Function()? onEnd}) async {
  try {
    final p = _clip ??= AudioPlayer();
    await p.stop();
    await _done?.cancel();
    if (onEnd != null) _done = p.onPlayerComplete.listen((_) => onEnd());
    await p.play(AssetSource(asset.replaceFirst('assets/', '')));
    return true;
  } catch (_) {
    return false;
  }
}

void speakNow(String text, {double pitch = 1.1, double rate = 1.0, void Function()? onEnd, void Function(int charIndex)? onBoundary}) {
  final clip = text.isEmpty ? null : VoiceClips.find(text);
  if (clip == null) {
    Future.delayed(Duration(milliseconds: 600 + text.length * 60), () => onEnd?.call());
    return;
  }
  () async {
    _clipTimer?.cancel();
    if (!await playVoice(clip, onEnd: () {
      _clipTimer?.cancel();
      onEnd?.call();
    })) {
      onEnd?.call();
      return;
    }
    final p = _clip!;
    if (onBoundary != null) {
      _clipTimer = Timer.periodic(const Duration(milliseconds: 100), (_) async {
        try {
          final at = await p.getCurrentPosition(), d = await p.getDuration();
          if (at != null && d != null && d.inMilliseconds > 0) onBoundary((at.inMilliseconds / d.inMilliseconds * text.length).floor());
        } catch (_) {}
      });
    }
  }();
}

void stopSpeaking() {
  _clipTimer?.cancel();
  _done?.cancel();
  _clip?.stop();
}

bool get canListen => false;

void startListening({required void Function(String text, bool isFinal) onResult, required void Function() onEnd, void Function(String error)? onError}) => onEnd();

void stopListening() {}

/// Termine la phrase en cours en gardant ce qui a été entendu (sans micro ici : rien à faire).
void finishListening() {}
