// PARTIE NAJD — copie de ryma_pick_web.dart.
import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

@JS('document')
external _Document get _document;

extension type _Document._(JSObject _) implements JSObject {
  external _Input createElement(String tag);
}

extension type _Input._(JSObject _) implements JSObject {
  external set type(String v);
  external set accept(String v);
  external _FileList? get files;
  external void click();
  external set onchange(JSFunction? f);
  external set oncancel(JSFunction? f);
}

extension type _FileList._(JSObject _) implements JSObject {
  external int get length;
  external _File? item(int i);
}

extension type _File._(JSObject _) implements JSObject {
  external String get name;
  external JSPromise<JSArrayBuffer> arrayBuffer();
}

const supported = true;

Future<(String, Uint8List)?> pick() {
  final done = Completer<(String, Uint8List)?>();
  final input = _document.createElement('input')
    ..type = 'file'
    ..accept = 'image/*';
  input.onchange = ((JSAny _) {
    final f = (input.files?.length ?? 0) > 0 ? input.files!.item(0) : null;
    if (f == null) {
      done.complete(null);
      return;
    }
    f.arrayBuffer().toDart.then((b) => done.complete((f.name, b.toDart.asUint8List())), onError: (Object _) => done.complete(null));
  }).toJS;
  input.oncancel = ((JSAny _) {
    if (!done.isCompleted) done.complete(null);
  }).toJS;
  input.click();
  return done.future;
}
