import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Client de l'API PHP de Fulla (XAMPP).
/// Adresse modifiable au lancement : --dart-define=FULLA_API=http://192.168.1.10/fulla_api/api.php
/// Si le serveur ne répond pas (hors ligne), les envois sont gardés en file d'attente
/// et renvoyés automatiquement dès que la connexion revient.
class Api {
  Api._();

  static const base = String.fromEnvironment('FULLA_API', defaultValue: 'http://localhost/fulla_api/api.php');
  static const _timeout = Duration(seconds: 4);

  static bool online = false;
  static final List<(String, Map<String, dynamic>)> _queue = [];
  static int get pending => _queue.length;

  static Uri _uri(String action, [Map<String, String>? q]) {
    final u = Uri.parse(base);
    return u.replace(queryParameters: {...u.queryParameters, 'action': action, ...?q});
  }

  static Map<String, dynamic>? _decode(http.Response r) {
    try {
      final d = jsonDecode(utf8.decode(r.bodyBytes));
      return d is Map<String, dynamic> ? d : null;
    } catch (_) {
      return null;
    }
  }

  /// Lecture (GET). Renvoie null si le serveur est injoignable.
  static Future<Map<String, dynamic>?> get(String action, [Map<String, String>? q]) async {
    try {
      final r = await http.get(_uri(action, q)).timeout(_timeout);
      online = true;
      return _decode(r);
    } catch (_) {
      online = false;
      return null;
    }
  }

  /// Envoi immédiat (POST) — renvoie la réponse, ou null si hors ligne.
  static Future<Map<String, dynamic>?> post(String action, Map<String, dynamic> body) async {
    try {
      final r = await http
          .post(_uri(action), headers: const {'Content-Type': 'application/json'}, body: jsonEncode(body))
          .timeout(_timeout);
      online = true;
      return _decode(r);
    } catch (_) {
      online = false;
      return null;
    }
  }

  /// Envoi « quoi qu'il arrive » : si hors ligne, l'envoi attend dans la file.
  static Future<void> send(String action, Map<String, dynamic> body) async {
    await flush();
    final r = await post(action, body);
    if (r == null) _queue.add((action, body));
  }

  /// Renvoie les envois en attente, dans l'ordre.
  static Future<void> flush() async {
    while (_queue.isNotEmpty) {
      final (action, body) = _queue.first;
      final r = await post(action, body);
      if (r == null) return; // toujours hors ligne
      _queue.removeAt(0);
    }
  }
}
