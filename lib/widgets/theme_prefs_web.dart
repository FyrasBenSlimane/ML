import 'dart:js_interop';
import 'dart:js_interop_unsafe';

const _key = 'fulla.theme';

JSObject? get _storage {
  try {
    return globalContext['localStorage'] as JSObject?;
  } catch (_) {
    return null; // navigation privée, stockage bloqué
  }
}

String? readThemeMode() {
  try {
    return _storage?.callMethod<JSString?>('getItem'.toJS, _key.toJS)?.toDart;
  } catch (_) {
    return null;
  }
}

void saveThemeMode(String mode) {
  try {
    _storage?.callMethod('setItem'.toJS, _key.toJS, mode.toJS);
  } catch (_) {}
}
