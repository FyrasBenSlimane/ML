// PARTIE NAJD — photo de la lame → noyaux → 30 mesures WDBC (objectifs 3, 4, 5), dans le navigateur.
// Même algorithme que ml/najd/image_to_features.py (référence OpenCV) : gris flouté, double Otsu, ouverture,
// composantes connexes filtrées (aire, solidité), contour de chaque noyau, 10 mesures par noyau,
// moyenne / erreur-type / pire. Puis recalage Zenodo → WDBC et contrôle qualité (najd_vision_calib.dart).
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

part 'najd_vision_calib.dart';

/// Résultat de l'analyse d'une photo.
class Vision {
  Vision({required this.w, required this.h, required this.contours, required this.nuclei, required this.sharpness, this.raw, this.x, this.raison});
  final int w, h; // taille de l'image analysée (pixels)
  final List<List<(double, double)>> contours; // contours des noyaux retenus (pour les dessiner)
  final int nuclei;
  final double sharpness;
  final List<double>? raw; // 30 mesures avant recalage
  final List<double>? x; // 30 mesures recalées à l'échelle WDBC (null = inexploitable)
  final String? raison; // pourquoi l'image est inexploitable

  static const tLow = _VC.tLow, tHigh = _VC.tHigh;
}

/// Image PNG/JPEG → analyse. [mpp] = microns par pixel de la photo (0,25 pour un scanner 40x).
Future<Vision> analyseImage(Uint8List bytes, {double mpp = 0.25}) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final img = (await codec.getNextFrame()).image;
  final w0 = img.width, h0 = img.height;
  final full = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
  img.dispose();
  var f = math.max(1, (_VC.workMpp / mpp).round());
  f = math.max(f, (math.max(w0, h0) / f / _VC.maxSide).ceil() * f);
  // moyenne de blocs f x f (= cv2.resize INTER_AREA sur une image coupée à un multiple de f)
  final w = w0 ~/ f, h = h0 ~/ f;
  final rgba = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      for (var ch = 0; ch < 3; ch++) {
        var s = 0;
        for (var dy = 0; dy < f; dy++) {
          for (var dx = 0; dx < f; dx++) {
            s += full[((y * f + dy) * w0 + x * f + dx) * 4 + ch];
          }
        }
        rgba[(y * w + x) * 4 + ch] = (s / (f * f)).round();
      }
    }
  }
  return analyseRgba(rgba, w, h, mpp * f);
}

/// Cœur de l'analyse, sur des pixels RGBA déjà à l'échelle de travail ([um] microns par pixel). Testable sans UI.
Vision analyseRgba(Uint8List rgba, int w, int h, double um) {
  final n = w * h;
  final gray = Uint8List(n);
  for (var i = 0; i < n; i++) {
    final v = 0.299 * rgba[4 * i] + 0.587 * rgba[4 * i + 1] + 0.114 * rgba[4 * i + 2];
    gray[i] = v.floor().clamp(0, 255); // comme astype(uint8) du Python : tronqué
  }
  final blur = _boxBlur5(gray, w, h);
  final t1 = _otsu(blur, (v) => true);
  final t2 = blur.where((v) => v < t1).length > 50 ? _otsu(blur, (v) => v < t1) : t1;
  var mask = Uint8List(n);
  for (var i = 0; i < n; i++) {
    mask[i] = blur[i] < t2 ? 1 : 0;
  }
  mask = _dilate(_dilate(_erode(_erode(mask, w, h), w, h), w, h), w, h); // ouverture, 2 itérations

  final lab = Int32List(n);
  final lo = _VC.areaUm2.$1 / (um * um), hi = _VC.areaUm2.$2 / (um * um);
  final feats = <List<double>>[];
  final contours = <List<(double, double)>>[];
  var label = 0;
  final stack = <int>[];
  for (var s = 0; s < n; s++) {
    if (mask[s] == 0 || lab[s] != 0) continue;
    label++;
    final pix = <int>[];
    var x0 = w, y0 = h, x1 = 0, y1 = 0;
    stack.add(s);
    lab[s] = label;
    while (stack.isNotEmpty) {
      final p = stack.removeLast();
      pix.add(p);
      final px = p % w, py = p ~/ w;
      x0 = math.min(x0, px);
      x1 = math.max(x1, px);
      y0 = math.min(y0, py);
      y1 = math.max(y1, py);
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final qx = px + dx, qy = py + dy;
          if (qx < 0 || qy < 0 || qx >= w || qy >= h) continue;
          final q = qy * w + qx;
          if (mask[q] == 1 && lab[q] == 0) {
            lab[q] = label;
            stack.add(q);
          }
        }
      }
    }
    final a = pix.length;
    if (a < lo || x0 == 0 || y0 == 0 || x1 >= w - 1 || y1 >= h - 1) continue;
    // découpe du composant dans sa boîte ; un amas (pas assez convexe ou trop grand) est séparé en noyaux
    final cw = x1 - x0 + 1, ch = y1 - y0 + 1;
    final crop = Uint8List(cw * ch);
    for (final p in pix) {
      crop[(p ~/ w - y0) * cw + (p % w - x0)] = 1;
    }
    final whole = _shape(crop, cw, ch);
    final pieces = whole.solidity >= _VC.solidity && whole.area <= hi ? [crop] : _split(crop, cw, ch);
    for (final piece in pieces) {
      final sh = identical(piece, crop) ? whole : _shape(piece, cw, ch);
      if (sh.area < lo || sh.area > hi || sh.solidity < _VC.solidity) continue;
      final c = [for (final (x, y) in sh.contour) (x + x0, y + y0)];
      final px = [for (var i = 0; i < piece.length; i++) if (piece[i] == 1) (i ~/ cw + y0) * w + (i % cw + x0)];
      feats.add(_nucleus(c, sh.hull, sh.hullArea, px, gray, sh.area, um));
      contours.add(c);
    }
  }
  final sharp = _laplacianVar(gray, w, h);
  String? raison;
  List<double>? raw, x;
  if (feats.length < 3) {
    raison = 'presque aucun noyau trouvé (${feats.length})';
  } else {
    raw = _aggregate(feats);
    if (feats.length < _VC.minNuclei) {
      raison = 'trop peu de noyaux (${feats.length}, il en faut ${_VC.minNuclei})';
    } else if (sharp < _VC.minSharpness) {
      raison = 'image floue';
    } else {
      x = [for (var i = 0; i < 30; i++) _VC.a[i] * raw[i] + _VC.b[i]];
    }
  }
  return Vision(w: w, h: h, contours: contours, nuclei: feats.length, sharpness: sharp, raw: raw, x: x, raison: raison);
}

// ------------------------------------------------------------------ mesures (mêmes formules que le Python)
List<double> _nucleus(List<(double, double)> c, List<int> hull, double hullArea, List<int> pix, Uint8List gray, int areaPx, double um) {
  final k = c.length;
  var mx = 0.0, my = 0.0;
  for (final (x, y) in c) {
    mx += x;
    my += y;
  }
  mx /= k;
  my /= k;
  final d = [for (final (x, y) in c) math.sqrt((x - mx) * (x - mx) + (y - my) * (y - my))];
  final radius = d.reduce((a, b) => a + b) / k;
  var gm = 0.0;
  for (final p in pix) {
    gm += gray[p];
  }
  gm /= pix.length;
  var gv = 0.0;
  for (final p in pix) {
    gv += (gray[p] - gm) * (gray[p] - gm);
  }
  final texture = math.sqrt(gv / pix.length);
  final perimeter = _closedLength(c, 1);
  final area = areaPx.toDouble();
  var sm = 0.0;
  for (var i = 0; i < k; i++) {
    sm += (d[i] - (d[(i - 1 + k) % k] + d[(i + 1) % k]) / 2).abs();
  }
  final smooth = sm / k / radius;
  final compact = perimeter * perimeter / (4 * math.pi * area) - 1.0;
  final concavity = (hullArea - area) / hullArea;
  var concavePts = 0;
  if (k > 8) {
    for (var j = 0; j < hull.length; j++) {
      final i0 = hull[j], i1 = hull[(j + 1) % hull.length];
      final (ax, ay) = c[i0];
      final (bx, by) = c[i1];
      final len = math.sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay));
      if (len == 0) continue;
      var depth = 0.0;
      for (var i = (i0 + 1) % k; i != i1; i = (i + 1) % k) {
        final (px, py) = c[i];
        depth = math.max(depth, ((bx - ax) * (ay - py) - (ax - px) * (by - ay)).abs() / len);
      }
      if (depth > 0.1 * radius) concavePts++;
    }
  }
  final half = k ~/ 2;
  var sym = 0.0;
  for (var i = 0; i < half; i++) {
    sym += (d[i] - d[half + i]).abs();
  }
  final symmetry = half > 0 ? sym / half / (2 * radius) : 0.0;
  final steps = [for (final s in [1, 2, 4, 8]) if (k ~/ s >= 4) s];
  var fractal = 0.0;
  if (steps.length >= 2) {
    final xs = [for (final s in steps) math.log(s)], ys = [for (final s in steps) math.log(_closedLength(c, s))];
    final xm = xs.reduce((a, b) => a + b) / xs.length, ym = ys.reduce((a, b) => a + b) / ys.length;
    var num = 0.0, den = 0.0;
    for (var i = 0; i < xs.length; i++) {
      num += (xs[i] - xm) * (ys[i] - ym);
      den += (xs[i] - xm) * (xs[i] - xm);
    }
    fractal = -num / den;
  }
  return [radius * um, texture, perimeter * um, area * um * um, smooth, compact, concavity, concavePts / math.max(perimeter * um, 1e-9), symmetry, fractal];
}

/// Longueur du contour fermé en ne gardant qu'un point sur [step] (comme c[::step] + retour au premier point).
double _closedLength(List<(double, double)> c, int step) {
  final pts = [for (var i = 0; i < c.length; i += step) c[i], c.first];
  var s = 0.0;
  for (var i = 1; i < pts.length; i++) {
    final dx = pts[i].$1 - pts[i - 1].$1, dy = pts[i].$2 - pts[i - 1].$2;
    s += math.sqrt(dx * dx + dy * dy);
  }
  return s;
}

/// Moyenne, erreur-type (écart-type n-1 / √n) et pire (moyenne des 3 plus grandes) de chaque mesure.
List<double> _aggregate(List<List<double>> f) {
  final n = f.length;
  final mean = <double>[], se = <double>[], worst = <double>[];
  for (var j = 0; j < 10; j++) {
    final col = [for (final r in f) r[j]]..sort();
    final m = col.reduce((a, b) => a + b) / n;
    var v = 0.0;
    for (final x in col) {
      v += (x - m) * (x - m);
    }
    mean.add(m);
    se.add(math.sqrt(v / (n - 1)) / math.sqrt(n));
    worst.add(col.sublist(n - 3).reduce((a, b) => a + b) / 3);
  }
  return [...mean, ...se, ...worst];
}

// ------------------------------------------------------------------ traitement d'image (équivalents OpenCV)
int _reflect(int i, int n) => i < 0 ? -i : (i >= n ? 2 * n - 2 - i : i); // BORDER_REFLECT_101

/// cv2.blur(gray, (5, 5)).
Uint8List _boxBlur5(Uint8List g, int w, int h) {
  final tmp = Float64List(w * h), out = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var s = 0;
      for (var k = -2; k <= 2; k++) {
        s += g[y * w + _reflect(x + k, w)];
      }
      tmp[y * w + x] = s.toDouble();
    }
  }
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var s = 0.0;
      for (var k = -2; k <= 2; k++) {
        s += tmp[_reflect(y + k, h) * w + x];
      }
      out[y * w + x] = (s / 25).round();
    }
  }
  return out;
}

int _otsu(Uint8List v, bool Function(int) keep) {
  final hist = Float64List(256);
  var tot = 0;
  for (final x in v) {
    if (keep(x)) {
      hist[x]++;
      tot++;
    }
  }
  if (tot == 0) return 128;
  var omega = 0.0, mu = 0.0, muT = 0.0;
  for (var i = 0; i < 256; i++) {
    muT += i * hist[i] / tot;
  }
  var best = -1.0, t = 0;
  for (var i = 0; i < 256; i++) {
    omega += hist[i] / tot;
    mu += i * hist[i] / tot;
    final den = omega * (1 - omega);
    if (den <= 0) continue;
    final s = (muT * omega - mu) * (muT * omega - mu) / den;
    if (s > best) {
      best = s;
      t = i;
    }
  }
  return t;
}

// élément structurant 3x3 « ellipse » d'OpenCV = croix
const _cross = [(0, -1), (-1, 0), (0, 0), (1, 0), (0, 1)];

Uint8List _erode(Uint8List m, int w, int h) {
  final o = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var v = 1;
      for (final (dx, dy) in _cross) {
        final qx = x + dx, qy = y + dy;
        if (qx >= 0 && qy >= 0 && qx < w && qy < h && m[qy * w + qx] == 0) {
          v = 0; // hors de l'image : ne ronge pas (comme OpenCV)
          break;
        }
      }
      o[y * w + x] = v;
    }
  }
  return o;
}

Uint8List _dilate(Uint8List m, int w, int h) {
  final o = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var v = 0;
      for (final (dx, dy) in _cross) {
        final qx = x + dx, qy = y + dy;
        if (qx >= 0 && qy >= 0 && qx < w && qy < h && m[qy * w + qx] == 1) {
          v = 1;
          break;
        }
      }
      o[y * w + x] = v;
    }
  }
  return o;
}

/// Forme d'un masque découpé : contour, aire (pixels), enveloppe convexe, solidité.
({List<(double, double)> contour, int area, List<int> hull, double hullArea, double solidity}) _shape(Uint8List m, int w, int h) {
  var start = -1, area = 0;
  for (var i = 0; i < m.length; i++) {
    if (m[i] == 1) {
      area++;
      if (start < 0) start = i;
    }
  }
  final c = _trace(m, w, h, start);
  final hull = _hullIdx(c);
  final hullArea = math.max(_area([for (final i in hull) c[i]]), 1.0);
  return (contour: c, area: area, hull: hull, hullArea: hullArea, solidity: area / hullArea);
}

/// Contour extérieur (suivi de Moore, 8-voisins) du masque, depuis [start] (premier pixel en balayage).
List<(double, double)> _trace(Uint8List m, int w, int h, int start) {
  bool on(int x, int y) => x >= 0 && y >= 0 && x < w && y < h && m[y * w + x] == 1;
  const dirs = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)];
  final sx = start % w, sy = start ~/ w;
  final out = <(double, double)>[(sx.toDouble(), sy.toDouble())];
  var x = sx, y = sy, dir = 7; // on arrive « par le haut »
  for (var guard = 0; guard < 400000; guard++) {
    var found = false;
    for (var k = 0; k < 8; k++) {
      final d = (dir + 6 + k) % 8; // repart 90° à gauche de la dernière direction
      final nx = x + dirs[d].$1, ny = y + dirs[d].$2;
      if (on(nx, ny)) {
        x = nx;
        y = ny;
        dir = d;
        found = true;
        break;
      }
    }
    if (!found || (x == sx && y == sy)) break;
    out.add((x.toDouble(), y.toDouble()));
  }
  return out;
}

/// Distance au fond (chanfrein 1 / √2, deux passes ; hors du masque = fond), comme le Python.
Float64List _chamfer(Uint8List m, int w, int h) {
  final pw = w + 2, ph = h + 2, r2 = math.sqrt(2);
  final d = Float64List(pw * ph);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (m[y * w + x] == 1) d[(y + 1) * pw + x + 1] = 1e9;
    }
  }
  for (var y = 1; y < ph - 1; y++) {
    for (var x = 1; x < pw - 1; x++) {
      final i = y * pw + x;
      if (d[i] == 0) continue;
      d[i] = [d[i], d[i - 1] + 1, d[i - pw] + 1, d[i - pw - 1] + r2, d[i - pw + 1] + r2].reduce(math.min);
    }
  }
  for (var y = ph - 2; y >= 1; y--) {
    for (var x = pw - 2; x >= 1; x--) {
      final i = y * pw + x;
      if (d[i] == 0) continue;
      d[i] = [d[i], d[i + 1] + 1, d[i + pw] + 1, d[i + pw + 1] + r2, d[i + pw - 1] + r2].reduce(math.min);
    }
  }
  final out = Float64List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      out[y * w + x] = d[(y + 1) * pw + x + 1];
    }
  }
  return out;
}

/// Sépare des noyaux collés : cœurs = distance ≥ moitié du max, puis chaque cœur regagne ses pixels
/// du plus profond au plus proche du bord (même ordre que le heapq du Python : -distance, y, x).
List<Uint8List> _split(Uint8List m, int w, int h) {
  final d = _chamfer(m, w, h);
  final mx = d.reduce(math.max);
  final core = Uint8List(w * h);
  for (var i = 0; i < core.length; i++) {
    core[i] = d[i] >= 0.5 * mx ? 1 : 0;
  }
  final lab = Int32List(w * h);
  var n = 0;
  for (var s = 0; s < core.length; s++) {
    if (core[s] == 0 || lab[s] != 0) continue;
    n++;
    final st = [s];
    lab[s] = n;
    while (st.isNotEmpty) {
      final p = st.removeLast();
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final qx = p % w + dx, qy = p ~/ w + dy;
          if (qx < 0 || qy < 0 || qx >= w || qy >= h) continue;
          final q = qy * w + qx;
          if (core[q] == 1 && lab[q] == 0) {
            lab[q] = n;
            st.add(q);
          }
        }
      }
    }
  }
  if (n < 2) return [m];
  final heap = _Heap((a, b) => d[a] != d[b] ? d[b].compareTo(d[a]) : a.compareTo(b)); // index = y*w+x : (y, x) croissants
  for (var i = 0; i < lab.length; i++) {
    if (lab[i] != 0) heap.push(i);
  }
  while (heap.isNotEmpty) {
    final p = heap.pop();
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        final qx = p % w + dx, qy = p ~/ w + dy;
        if (qx < 0 || qy < 0 || qx >= w || qy >= h) continue;
        final q = qy * w + qx;
        if (m[q] == 1 && lab[q] == 0) {
          lab[q] = lab[p];
          heap.push(q);
        }
      }
    }
  }
  return [
    for (var k = 1; k <= n; k++) Uint8List.fromList([for (final l in lab) l == k ? 1 : 0]),
  ];
}

/// Tas binaire minimal (file de priorité).
class _Heap {
  _Heap(this.cmp);
  final int Function(int, int) cmp;
  final _a = <int>[];
  bool get isNotEmpty => _a.isNotEmpty;
  void push(int v) {
    _a.add(v);
    var i = _a.length - 1;
    while (i > 0) {
      final p = (i - 1) >> 1;
      if (cmp(_a[i], _a[p]) >= 0) break;
      final t = _a[i];
      _a[i] = _a[p];
      _a[p] = t;
      i = p;
    }
  }

  int pop() {
    final top = _a.first, last = _a.removeLast();
    if (_a.isNotEmpty) {
      _a[0] = last;
      var i = 0;
      while (true) {
        final l = 2 * i + 1, r = l + 1;
        var m = i;
        if (l < _a.length && cmp(_a[l], _a[m]) < 0) m = l;
        if (r < _a.length && cmp(_a[r], _a[m]) < 0) m = r;
        if (m == i) break;
        final t = _a[i];
        _a[i] = _a[m];
        _a[m] = t;
        i = m;
      }
    }
    return top;
  }
}

/// Indices (dans l'ordre du contour) des sommets de l'enveloppe convexe (chaîne monotone).
List<int> _hullIdx(List<(double, double)> c) {
  final idx = List<int>.generate(c.length, (i) => i)..sort((a, b) => c[a].$1 != c[b].$1 ? c[a].$1.compareTo(c[b].$1) : c[a].$2.compareTo(c[b].$2));
  double cross(int o, int a, int b) => (c[a].$1 - c[o].$1) * (c[b].$2 - c[o].$2) - (c[a].$2 - c[o].$2) * (c[b].$1 - c[o].$1);
  final lower = <int>[], upper = <int>[];
  for (final i in idx) {
    while (lower.length >= 2 && cross(lower[lower.length - 2], lower.last, i) <= 0) {
      lower.removeLast();
    }
    lower.add(i);
  }
  for (final i in idx.reversed) {
    while (upper.length >= 2 && cross(upper[upper.length - 2], upper.last, i) <= 0) {
      upper.removeLast();
    }
    upper.add(i);
  }
  return ({...lower, ...upper}.toList())..sort();
}

double _area(List<(double, double)> p) {
  var s = 0.0;
  for (var i = 0; i < p.length; i++) {
    final (x0, y0) = p[i];
    final (x1, y1) = p[(i + 1) % p.length];
    s += x0 * y1 - x1 * y0;
  }
  return s.abs() / 2;
}

/// Variance du laplacien (netteté), noyau [[0,1,0],[1,-4,1],[0,1,0]] comme cv2.Laplacian.
double _laplacianVar(Uint8List g, int w, int h) {
  var s = 0.0, s2 = 0.0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final v = g[_reflect(y - 1, h) * w + x] + g[_reflect(y + 1, h) * w + x] + g[y * w + _reflect(x - 1, w)] + g[y * w + _reflect(x + 1, w)] - 4 * g[y * w + x];
      s += v;
      s2 += v * v;
    }
  }
  final n = w * h, m = s / n;
  return s2 / n - m * m;
}
