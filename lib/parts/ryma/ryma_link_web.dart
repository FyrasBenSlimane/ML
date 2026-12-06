import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('open')
external JSAny? _windowOpen(JSString url, JSString target);

bool open(String url) {
  try {
    _windowOpen(url.toJS, '_blank'.toJS);
    return true;
  } catch (_) {
    return false;
  }
}

/// A Blob + a hidden link with "download": the browser saves the file (a phone then offers its calendar app).
bool save(String name, String mime, String text) {
  try {
    final blob = (globalContext['Blob'] as JSFunction).callAsConstructor<JSObject>(
        [text.toJS].toJS, JSObject()..['type'] = '$mime;charset=utf-8'.toJS);
    final urls = globalContext['URL'] as JSObject;
    final href = urls.callMethod<JSString>('createObjectURL'.toJS, blob);
    final doc = globalContext['document'] as JSObject;
    final a = doc.callMethod<JSObject>('createElement'.toJS, 'a'.toJS)
      ..['href'] = href
      ..['download'] = name.toJS;
    (doc['body'] as JSObject).callMethod('appendChild'.toJS, a);
    a.callMethod('click'.toJS);
    a.callMethod('remove'.toJS);
    urls.callMethod('revokeObjectURL'.toJS, href);
    return true;
  } catch (_) {
    return false;
  }
}
