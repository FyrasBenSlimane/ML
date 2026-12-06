import 'dart:typed_data';

/// Phones and desktop: no in-app engine yet → the reading room uses a server (this PC, a link) or the saved readings.
const supported = false;

Future<void> load(String asset) async => throw UnsupportedError('Richa inside the app: web only for now');

Future<Map<String, Float32List>> run(String asset, Float32List x, List<int> dims, List<String> outputs) async =>
    throw UnsupportedError('Richa inside the app: web only for now');
