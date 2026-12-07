import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:neuroscan/parts/najd/najd_model.dart';
import 'package:neuroscan/parts/najd/najd_vision.dart';

/// La version Dart (navigateur) suit la référence OpenCV (ml/najd/image_to_features.py) :
/// même patch Zenodo C2, mêmes noyaux, mêmes 30 mesures (à quelques % près : tracé du contour différent).
void main() {
  test('Dart = Python OpenCV sur un patch Zenodo C2', () {
    const base = 'test/fixtures/najd_c2';
    final ref = jsonDecode(File('$base.json').readAsStringSync()) as Map<String, dynamic>;
    final rgba = Uint8List.fromList(gzip.decode(File('$base.rgba.gz').readAsBytesSync()));
    final v = analyseRgba(rgba, ref['w'] as int, ref['h'] as int, (ref['um'] as num).toDouble());

    expect(v.nuclei, closeTo(ref['nuclei'] as int, 2));
    expect(v.sharpness, closeTo((ref['sharpness'] as num).toDouble(), 0.5));
    final raw = (ref['raw'] as List).cast<num>();
    // moyennes (rayon, texture, périmètre, aire, …) : à 8 % près
    for (var i = 0; i < 10; i++) {
      expect(v.raw![i], closeTo(raw[i].toDouble(), 0.08 * raw[i].abs() + 1e-3), reason: NajdModel.features[i]);
    }
    expect(v.x, isNotNull); // assez de noyaux, image nette : exploitable
    final p = NajdModel.pMalin(v.x!);
    expect(p, lessThan(Vision.tLow)); // le Python le met en vert (p = 0,0014) : même verdict
  });

  test('image vide ou presque : non exploitable', () {
    final rgba = Uint8List(64 * 64 * 4)..fillRange(0, 64 * 64 * 4, 230);
    final v = analyseRgba(rgba, 64, 64, 0.25);
    expect(v.x, isNull);
    expect(v.raison, isNotNull);
  });
}
