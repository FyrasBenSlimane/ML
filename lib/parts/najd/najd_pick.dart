import 'dart:typed_data';

import 'najd_pick_stub.dart' if (dart.library.js_interop) 'najd_pick_web.dart' as impl;

/// PARTIE NAJD — choisir une photo de lame (web : le sélecteur de fichiers du navigateur, sans paquet).
/// Copie du sélecteur de Ryma (ryma_pick) pour ne pas dépendre de son dossier.
bool get canPickImage => impl.supported;

Future<(String, Uint8List)?> pickImage() => impl.pick();
