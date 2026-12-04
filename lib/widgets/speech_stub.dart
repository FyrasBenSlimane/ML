// Version sans navigateur (APK, bureau) : pas de voix ni de micro, on simule seulement la durée.
void speakNow(String text, {double pitch = 1.1, double rate = 1.0, void Function()? onEnd, void Function(int charIndex)? onBoundary}) {
  Future.delayed(Duration(milliseconds: 600 + text.length * 60), () => onEnd?.call());
}

void stopSpeaking() {}

bool get canListen => false;

void startListening({required void Function(String text, bool isFinal) onResult, required void Function() onEnd, void Function(String error)? onError}) => onEnd();

void stopListening() {}
