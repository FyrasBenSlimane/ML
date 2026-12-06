// Version sans navigateur (APK, bureau) : pas de voix de synthèse ni de micro, on simule seulement la durée ;
// les phrases enregistrées (playVoice) sont jouées avec audioplayers.
import 'package:audioplayers/audioplayers.dart';

AudioPlayer? _clip;

/// Joue une phrase enregistrée à l'avance. Renvoie false si elle n'a pas pu être jouée.
Future<bool> playVoice(String asset, {void Function()? onEnd}) async {
  try {
    final p = _clip ??= AudioPlayer();
    await p.stop();
    if (onEnd != null) p.onPlayerComplete.first.then((_) => onEnd());
    await p.play(AssetSource(asset.replaceFirst('assets/', '')));
    return true;
  } catch (_) {
    return false;
  }
}

void speakNow(String text, {double pitch = 1.1, double rate = 1.0, void Function()? onEnd, void Function(int charIndex)? onBoundary}) {
  Future.delayed(Duration(milliseconds: 600 + text.length * 60), () => onEnd?.call());
}

void stopSpeaking() => _clip?.stop();

bool get canListen => false;

void startListening({required void Function(String text, bool isFinal) onResult, required void Function() onEnd, void Function(String error)? onError}) => onEnd();

void stopListening() {}
