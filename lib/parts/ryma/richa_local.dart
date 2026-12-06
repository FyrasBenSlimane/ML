import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'richa_engine_stub.dart' if (dart.library.js_interop) 'richa_engine_web.dart' as engine;

/// RYMA'S PART — Richa inside the app: the same reading as ml/ryma/richa_server.py (finder → the square around the
/// mass → Richa's eyes → where she looked), run by the app itself on the ONNX copies of her networks
/// (ml/ryma/export_richa_onnx.py, checked against Python on the demo set). No server: she cannot be offline.
/// Like the server on a computer without a graphics card, each network reads one view (richa_pipeline.FAST);
/// "where she looked" is averaged over the 3 networks.
class RichaLocal {
  RichaLocal._();

  static bool get supported => engine.supported;

  static const _finder = 'assets/ryma/richa_finder.onnx', _eyes = 'assets/ryma/richa_eyes.onnx';
  static const _h = 768, _w = 448; // finder letterbox (richa_finder.H, W)
  static const _crop = 384, _size = 352, _cam = 11; // richa_data.CROP, the eyes' window, their last feature map
  static const _context = 1.6, _mean = 0.449, _std = 0.226;

  /// Loads both networks (~87 MB, from the app's own files; the browser caches them). false = not possible here.
  static Future<bool> warmUp() async {
    if (!supported) return false;
    try {
      await engine.load(_finder);
      await engine.load(_eyes);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Same answer as POST /read of richa_server.py. point: the doctor's tap (0–1), or null → the finder decides.
  static Future<Map<String, dynamic>> read(Uint8List bytes, {ui.Offset? point}) async {
    final g = await _decode(bytes);
    double cx, cy, side;
    double? found;
    Float32List? heat;
    int pw = 0, ph = 0;
    if (point == null) {
      // ---- the finder: where is the mass? (richa_pipeline.locate)
      final s = math.min(_h / g.h, _w / g.w);
      pw = math.max(1, (g.w * s).round());
      ph = math.max(1, (g.h * s).round());
      final small = _round(_resize(g.px, g.w, g.h, _tab(g.w, pw, _Interp.area), _tab(g.h, ph, _Interp.area)));
      final x = Float32List(_h * _w)..fillRange(0, _h * _w, -_mean / _std);
      for (var y = 0; y < ph; y++) {
        for (var i = 0; i < pw; i++) {
          x[y * _w + i] = (small[y * pw + i] / 255 - _mean) / _std;
        }
      }
      await _breathe();
      final full = (await engine.run(_finder, x, [1, 1, _h, _w], ['heat']))['heat']!;
      heat = Float32List(ph * pw);
      for (var y = 0; y < ph; y++) {
        heat.setRange(y * pw, (y + 1) * pw, full, y * _w);
      }
      final (py, px) = _peak(heat, pw, ph);
      final top = heat[py * pw + px];
      final (bh, bw) = _blob(heat, pw, ph, py, px, math.max(0.3, 0.5 * top));
      cx = px / s;
      cy = py / s;
      side = _context * math.max(bh, bw) / s;
      found = top;
    } else {
      cx = point.dx * g.w;
      cy = point.dy * g.h;
      side = 0;
    }
    await _breathe();

    // ---- the square around it (richa_pipeline.square): at least 6 % of the height, black outside the image
    final sq = math.max(side, 0.06 * g.h).truncate();
    final x0 = (cx - sq / 2).truncate(), y0 = (cy - sq / 2).truncate();
    final patch = Float32List(sq * sq);
    for (var y = 0; y < sq; y++) {
      final r = y0 + y;
      if (r < 0 || r >= g.h) continue;
      for (var i = 0; i < sq; i++) {
        final c = x0 + i;
        if (c >= 0 && c < g.w) patch[y * sq + i] = g.px[r * g.w + c];
      }
    }
    final crop = _round(_resize(patch, sq, sq, _tab(sq, _crop, _Interp.area), _tab(sq, _crop, _Interp.area)));

    // ---- Richa's eyes on the centre window (richa_pipeline.words)
    const o = (_crop - _size) ~/ 2;
    final win = Float32List(_size * _size);
    for (var y = 0; y < _size; y++) {
      for (var i = 0; i < _size; i++) {
        win[y * _size + i] = (crop[(y + o) * _crop + i + o] / 255 - _mean) / _std;
      }
    }
    await _breathe();
    final out = await engine.run(_eyes, win, [1, 1, _size, _size], ['shape', 'margin', 'cams']);
    final shape = out['shape']!, margin = out['margin']!, cams = out['cams']!;
    const nets = 3, area = _cam * _cam;
    final ps = [for (var j = 0; j < 4; j++) (shape[j] + shape[4 + j] + shape[8 + j]) / nets];
    final pm = [for (var j = 0; j < 5; j++) (margin[j] + margin[5 + j] + margin[10 + j]) / nets];

    // ---- where she looked: Grad-CAM for each network's own margin word (= ReLU(W·f) for a pooled linear head)
    final cam = Float32List(_crop * _crop);
    final tab = _tab(_cam, _size, _Interp.cubic);
    for (var k = 0; k < nets; k++) {
      var t = 0;
      for (var j = 1; j < 5; j++) {
        if (margin[5 * k + j] > margin[5 * k + t]) t = j;
      }
      final m = Float32List(area);
      var top = 0.0;
      for (var i = 0; i < area; i++) {
        m[i] = math.max(0, cams[(k * 9 + 4 + t) * area + i]);
        top = math.max(top, m[i]);
      }
      for (var i = 0; i < area; i++) {
        m[i] /= top + 1e-8;
      }
      final big = _resize(m, _cam, _cam, tab, tab);
      for (var y = 0; y < _size; y++) {
        for (var i = 0; i < _size; i++) {
          cam[(y + o) * _crop + i + o] += big[y * _size + i].clamp(0.0, 1.0) / nets;
        }
      }
    }
    await _breathe();

    // ---- the pictures for the doctor (richa_server.read): the mammogram with the finder's heat + a circle,
    // and the square with where she looked
    const viewH = 900;
    final k = viewH / g.h;
    final vw = math.max(1, (g.w * k).round());
    final view = _round(_resize(g.px, g.w, g.h, _tab(g.w, vw, _Interp.area), _tab(g.h, viewH, _Interp.area)));
    Float32List? over;
    if (heat != null) {
      over = _resize(heat, pw, ph, _tab(pw, vw, _Interp.linear), _tab(ph, viewH, _Interp.linear));
      for (var i = 0; i < over.length; i++) {
        over[i] = over[i].clamp(0.0, 1.0) * 0.9;
      }
    }
    final mammo = await _png(_magma(view, over), vw, viewH,
        circle: (ui.Offset((cx * k).truncateToDouble(), (cy * k).truncateToDouble()), (sq * k / 2).truncateToDouble()));
    final cropPng = await _png(_magma(crop, cam), _crop, _crop);
    return {
      'mammogram': base64Encode(mammo),
      'crop': base64Encode(cropPng),
      'aspect': g.w / g.h,
      'center': [cx / g.w, cy / g.h],
      'size': sq / g.h,
      'finder': found,
      'by': point != null ? 'doctor' : 'finder',
      'p_shape': ps,
      'p_margin': pm,
      'config': 'v2_b3 · in-app',
    };
  }

  /// Lets the progress bar move between the heavy steps.
  static Future<void> _breathe() => Future<void>.delayed(Duration.zero);

  /// Any picture → 8-bit grey (OpenCV's weights), as floats 0–255.
  static Future<_Grey> _decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final img = (await codec.getNextFrame()).image;
    final w = img.width, h = img.height;
    final rgba = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
    img.dispose();
    codec.dispose();
    final px = Float32List(w * h);
    for (var i = 0; i < w * h; i++) {
      px[i] = (0.299 * rgba[4 * i] + 0.587 * rgba[4 * i + 1] + 0.114 * rgba[4 * i + 2]).roundToDouble();
    }
    return _Grey(w, h, px);
  }

  static Float32List _round(Float32List a) {
    for (var i = 0; i < a.length; i++) {
      a[i] = a[i].roundToDouble().clamp(0.0, 255.0);
    }
    return a;
  }

  /// For each output index along one axis: the (source index, weight) pairs, as OpenCV's cv2.resize computes them.
  static List<List<(int, double)>> _tab(int src, int dst, _Interp how) {
    final scale = src / dst;
    int clampI(int i) => i < 0 ? 0 : (i >= src ? src - 1 : i);
    if (how == _Interp.area && src >= dst) {
      // shrinking: the average of the source pixels each output pixel covers (fractional edges)
      return [
        for (var d = 0; d < dst; d++)
          [
            for (var s = (d * scale).floor(); s < math.min((d + 1) * scale, src.toDouble()); s++)
              if (math.min((d + 1) * scale, s + 1.0) - math.max(d * scale, s.toDouble()) > 1e-9)
                (s, (math.min((d + 1) * scale, s + 1.0) - math.max(d * scale, s.toDouble())) / scale),
          ],
      ];
    }
    if (how == _Interp.area) {
      // growing with INTER_AREA: OpenCV's linear variant (sharp steps between source pixels)
      return [
        for (var d = 0; d < dst; d++)
          () {
            final s = (d * scale).floor();
            var f = (d + 1) - (s + 1) * (dst / src);
            f = f <= 0 ? 0 : f - f.floor();
            return [(clampI(s), 1 - f), (clampI(s + 1), f)];
          }(),
      ];
    }
    return [
      for (var d = 0; d < dst; d++)
        () {
          final x = (d + 0.5) * scale - 0.5;
          final s = x.floor();
          final f = x - s;
          if (how == _Interp.linear) return [(clampI(s), 1 - f), (clampI(s + 1), f)];
          const a = -0.75; // OpenCV's bicubic
          double w(double t) {
            t = t.abs();
            return t <= 1 ? ((a + 2) * t - (a + 3)) * t * t + 1 : (t < 2 ? ((a * t - 5 * a) * t + 8 * a) * t - 4 * a : 0);
          }

          return [for (var j = -1; j <= 2; j++) (clampI(s + j), w(f - j))];
        }(),
    ];
  }

  /// Separable resize with the two tables: rows first, then columns.
  static Float32List _resize(Float32List a, int sw, int sh, List<List<(int, double)>> tx, List<List<(int, double)>> ty) {
    final dw = tx.length, dh = ty.length;
    final tmp = Float32List(sh * dw);
    for (var y = 0; y < sh; y++) {
      final row = y * sw;
      for (var x = 0; x < dw; x++) {
        var v = 0.0;
        for (final (s, w) in tx[x]) {
          v += a[row + s] * w;
        }
        tmp[y * dw + x] = v;
      }
    }
    final out = Float32List(dh * dw);
    for (var y = 0; y < dh; y++) {
      for (final (s, w) in ty[y]) {
        final src = s * dw, dst = y * dw;
        for (var x = 0; x < dw; x++) {
          out[dst + x] += tmp[src + x] * w;
        }
      }
    }
    return out;
  }

  /// (y, x) of the strongest blob: the maximum of the map blurred by a Gaussian of σ = 6 (richa_finder.peak).
  static (int, int) _peak(Float32List p, int w, int h) {
    const sigma = 6.0, n = 49; // OpenCV's kernel size for σ = 6 on float maps
    final k = [for (var i = 0; i < n; i++) math.exp(-math.pow(i - (n - 1) / 2, 2) / (2 * sigma * sigma))];
    final sum = k.reduce((a, b) => a + b);
    int reflect(int i, int len) {
      if (len == 1) return 0;
      while (i < 0 || i >= len) {
        i = i < 0 ? -i : 2 * len - 2 - i; // BORDER_REFLECT_101
      }
      return i;
    }

    final tx = [for (var x = 0; x < w; x++) [for (var j = 0; j < n; j++) (reflect(x + j - n ~/ 2, w), k[j] / sum)]];
    final ty = [for (var y = 0; y < h; y++) [for (var j = 0; j < n; j++) (reflect(y + j - n ~/ 2, h), k[j] / sum)]];
    final b = _resize(p, w, h, tx, ty);
    var best = 0;
    for (var i = 1; i < b.length; i++) {
      if (b[i] > b[best]) best = i;
    }
    return (best ~/ w, best % w);
  }

  /// Height and width of the region above `t` touching (py, px) (8 neighbours, like cv2.connectedComponents).
  static (int, int) _blob(Float32List p, int w, int h, int py, int px, double t) {
    if (p[py * w + px] <= t) return (1, 1);
    final seen = Uint8List(w * h)..[py * w + px] = 1;
    final todo = [py * w + px];
    var y0 = py, y1 = py, x0 = px, x1 = px;
    while (todo.isNotEmpty) {
      final i = todo.removeLast();
      final y = i ~/ w, x = i % w;
      y0 = math.min(y0, y);
      y1 = math.max(y1, y);
      x0 = math.min(x0, x);
      x1 = math.max(x1, x);
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final yy = y + dy, xx = x + dx;
          if (yy < 0 || yy >= h || xx < 0 || xx >= w) continue;
          final j = yy * w + xx;
          if (seen[j] == 0 && p[j] > t) {
            seen[j] = 1;
            todo.add(j);
          }
        }
      }
    }
    return (y1 - y0 + 1, x1 - x0 + 1);
  }

  /// Grey picture + a warm heat map on top (OpenCV's magma, weight 0.55 · heat), as RGBA.
  static Uint8List _magma(Float32List grey, Float32List? heat) {
    final out = Uint8List(grey.length * 4);
    for (var i = 0; i < grey.length; i++) {
      final g = grey[i];
      var r = g, gg = g, b = g;
      if (heat != null) {
        final c = (heat[i] * 255).truncate().clamp(0, 255) * 3;
        final a = 0.55 * heat[i];
        r = g * (1 - a) + _lut[c] * a;
        gg = g * (1 - a) + _lut[c + 1] * a;
        b = g * (1 - a) + _lut[c + 2] * a;
      }
      out[4 * i] = r.truncate();
      out[4 * i + 1] = gg.truncate();
      out[4 * i + 2] = b.truncate();
      out[4 * i + 3] = 255;
    }
    return out;
  }

  /// RGBA → PNG bytes, with an optional pink circle (the place of the mass).
  static Future<Uint8List> _png(Uint8List rgba, int w, int h, {(ui.Offset, double)? circle}) async {
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(rgba, w, h, ui.PixelFormat.rgba8888, done.complete);
    var img = await done.future;
    if (circle != null) {
      final rec = ui.PictureRecorder();
      ui.Canvas(rec)
        ..drawImage(img, ui.Offset.zero, ui.Paint())
        ..drawCircle(
            circle.$1,
            circle.$2,
            ui.Paint()
              ..style = ui.PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = const ui.Color(0xFFFF6EB4));
      final pic = rec.endRecording();
      final drawn = await pic.toImage(w, h);
      pic.dispose();
      img.dispose();
      img = drawn;
    }
    final png = (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    img.dispose();
    return png;
  }

  /// OpenCV's COLORMAP_MAGMA, 256 RGB entries.
  static final _lut = _hex(
      '00000401000501010601010802010902020b02020d03030f03031204041405041606051806051a07061c08071e090720'
      '0a08220b09240c09260d0a290e0b2b100b2d110c2f120d31130d34140e36150e38160f3b180f3d19103f1a10421c1044'
      '1d11471e114920114b21114e22115024125325125527125829115a2a115c2c115f2d11612f1163311165331067341069'
      '36106b38106c390f6e3b0f703d0f713f0f72400f74420f75440f764510774710784910784a10794c117a4e117b4f127b'
      '51127c52137c54137d56147d57157e59157e5a167e5c167f5d177f5f187f601880621980641a80651a80671b80681c81'
      '6a1c816b1d816d1d816e1e81701f81721f817320817521817621817822817922827b23827c23827e2482802582812581'
      '8326818426818627818827818928818b29818c29818e2a81902a81912b81932b80942c80962c80982d80992d809b2e7f'
      '9c2e7f9e2f7fa02f7fa1307ea3307ea5317ea6317da8327daa337dab337cad347cae347bb0357bb2357bb3367ab5367a'
      'b73779b83779ba3878bc3978bd3977bf3a77c03a76c23b75c43c75c53c74c73d73c83e73ca3e72cc3f71cd4071cf4070'
      'd0416fd2426fd3436ed5446dd6456cd8456cd9466bdb476adc4869de4968df4a68e04c67e24d66e34e65e44f64e55064'
      'e75263e85362e95462ea5661eb5760ec5860ed5a5fee5b5eef5d5ef05f5ef1605df2625df2645cf3655cf4675cf4695c'
      'f56b5cf66c5cf66e5cf7705cf7725cf8745cf8765cf9785df9795df97b5dfa7d5efa7f5efa815ffb835ffb8560fb8761'
      'fc8961fc8a62fc8c63fc8e64fc9065fd9266fd9467fd9668fd9869fd9a6afd9b6bfe9d6cfe9f6dfea16efea36ffea571'
      'fea772fea973feaa74feac76feae77feb078feb27afeb47bfeb67cfeb77efeb97ffebb81febd82febf84fec185fec287'
      'fec488fec68afec88cfeca8dfecc8ffecd90fecf92fed194fed395fed597fed799fed89afdda9cfddc9efddea0fde0a1'
      'fde2a3fde3a5fde5a7fde7a9fde9aafdebacfcecaefceeb0fcf0b2fcf2b4fcf4b6fcf6b8fcf7b9fcf9bbfcfbbdfcfdbf');

  static Uint8List _hex(String s) => Uint8List.fromList([for (var i = 0; i < s.length; i += 2) int.parse(s.substring(i, i + 2), radix: 16)]);
}

enum _Interp { area, linear, cubic }

class _Grey {
  _Grey(this.w, this.h, this.px);
  final int w, h;
  final Float32List px;
}
