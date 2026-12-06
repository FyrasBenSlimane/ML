import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// Les phrases enregistrées avec une voix naturelle (ml/ryma/make_fulla_voice.py → assets/audio/voice/) :
/// speakNow joue l'enregistrement quand la phrase existe, sinon la voix de l'appareil la lit.
class VoiceClips {
  VoiceClips._();

  static Map<String, String> _clips = const {};
  static Future<void>? _loading;

  /// À lancer au démarrage : la liste est petite et sert ensuite sans attente.
  static Future<void> load() => _loading ??= () async {
        try {
          final j = jsonDecode(await rootBundle.loadString('assets/audio/voice/manifest.json')) as Map<String, dynamic>;
          _clips = (j['clips'] as Map).cast<String, String>();
        } catch (_) {
          _clips = const {}; // pas d'enregistrements : la voix de l'appareil lit tout
        }
      }();

  /// Même clé que le script : minuscules, lettres et chiffres seulement.
  static String _key(String text) => text.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');

  /// L'enregistrement de cette phrase (chemin d'asset), ou null.
  static String? find(String text) {
    final f = _clips[_key(text)];
    return f == null ? null : 'assets/audio/voice/$f';
  }
}
