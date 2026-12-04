// Force la carte Mapbox à reprendre la taille de la fenêtre (web).
// Sur Android/iOS, ne fait rien.
export 'map_resize_stub.dart' if (dart.library.js_interop) 'map_resize_web.dart';
