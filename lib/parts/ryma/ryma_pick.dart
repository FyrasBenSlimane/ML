import 'dart:typed_data';

import 'ryma_pick_stub.dart' if (dart.library.js_interop) 'ryma_pick_web.dart' as impl;

/// RYMA'S PART — lets the patient choose a picture of her mammogram (web: the browser's own file chooser, no extra
/// package). Returns (file name, bytes), or null if she cancelled or the platform cannot pick yet.
/// TODO(integration): on mobile, use the team's chosen picker (e.g. image_picker) once the group agrees.
bool get canPickImage => impl.supported;

Future<(String, Uint8List)?> pickImage() => impl.pick();
