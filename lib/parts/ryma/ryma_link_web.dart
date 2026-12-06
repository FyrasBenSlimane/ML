import 'dart:js_interop';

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
