import 'dart:js_interop';
import 'dart:js_interop_unsafe';

bool _cssDone = false;

/// 1) Ajoute une règle CSS qui force le conteneur Mapbox à remplir
///    toute la zone que Flutter lui donne (sinon il garde sa taille de départ).
/// 2) Envoie un événement « resize » : Mapbox recalcule son canevas.
void triggerMapResize() {
  try {
    final doc = globalContext['document'] as JSObject;
    if (!_cssDone) {
      _cssDone = true;
      final style = doc.callMethod<JSObject>('createElement'.toJS, 'style'.toJS);
      style['textContent'] = ('flt-platform-view, flt-platform-view > div, .mapboxgl-map {'
              ' width: 100% !important; height: 100% !important; }'
              ' .mapboxgl-canvas-container, .mapboxgl-canvas { width: 100% !important; height: 100% !important; }')
          .toJS;
      final head = doc['head'] as JSObject;
      head.callMethod<JSAny?>('appendChild'.toJS, style);
    }
    final ctor = globalContext['Event'] as JSFunction;
    final evt = ctor.callAsConstructor<JSObject>('resize'.toJS);
    globalContext.callMethod<JSAny?>('dispatchEvent'.toJS, evt);
  } catch (_) {}
}
