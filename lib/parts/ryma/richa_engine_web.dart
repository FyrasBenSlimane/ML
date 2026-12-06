import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

/// Web engine for Richa inside the app: onnxruntime-web 1.20.1 (Microsoft, MIT licence), shipped in assets/ryma/
/// (ort.wasm.min.mjs + ort-wasm-simd-threaded.{mjs,wasm}) — nothing is fetched from the internet.
const supported = true;

JSObject? _ort;
final _sessions = <String, JSObject>{};

String _url(String asset) => Uri.base.resolve(ui_web.assetManager.getAssetUrl(asset)).toString();

Future<JSObject> _engine() async {
  if (_ort != null) return _ort!;
  final ort = await importModule(_url('assets/ryma/ort.wasm.min.mjs').toJS).toDart;
  final wasm = (ort['env'] as JSObject)['wasm'] as JSObject;
  final js = _url('assets/ryma/ort.wasm.min.mjs');
  wasm['wasmPaths'] = js.substring(0, js.lastIndexOf('/') + 1).toJS;
  wasm['numThreads'] = 1.toJS; // several threads need special server headers: one thread works everywhere
  return _ort = ort;
}

/// Loads a model once (the browser keeps the file in its cache for the next visit).
Future<void> load(String asset) async {
  if (_sessions.containsKey(asset)) return;
  final ort = await _engine();
  final create = (ort['InferenceSession'] as JSObject).callMethod<JSPromise<JSObject>>('create'.toJS, _url(asset).toJS);
  _sessions[asset] = await create.toDart;
}

/// Runs a model on one float32 input called x; returns its outputs by name.
Future<Map<String, Float32List>> run(String asset, Float32List x, List<int> dims, List<String> outputs) async {
  await load(asset);
  final ort = _ort!;
  final tensor = (ort['Tensor'] as JSFunction).callAsConstructor<JSObject>('float32'.toJS, x.toJS, dims.map((d) => d.toJS).toList().toJS);
  final feeds = JSObject()..['x'] = tensor;
  final res = await _sessions[asset]!.callMethod<JSPromise<JSObject>>('run'.toJS, feeds).toDart;
  return {for (final o in outputs) o: ((res[o] as JSObject)['data'] as JSFloat32Array).toDart};
}
