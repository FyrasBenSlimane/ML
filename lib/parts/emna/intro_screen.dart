import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:geolocator/geolocator.dart' as geo;
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' hide Size;

import 'package:neuroscan/theme.dart';
import 'package:neuroscan/main.dart' show kMapboxToken;
import 'package:neuroscan/utils/map_resize.dart';
import 'package:neuroscan/widgets/effects.dart';
import 'package:neuroscan/widgets/flower_planet.dart';
import 'package:neuroscan/parts/emna/questionnaire_screen.dart';
import 'package:neuroscan/store.dart' show FullaStore;
import 'package:neuroscan/widgets/fx3d.dart' show Pill3D, ClayCard;
import 'package:neuroscan/widgets/chat_kit.dart' show TalkingAvatar;

/// Intro façon Snap Map :
/// planète de fleurs → globe Mapbox → plongeon sur la position GPS →
/// avatar + décorations roses → le bus rose fleuri vient la chercher.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

enum _Phase { planet, globe, flying, arrived, bus, done }

class _IntroScreenState extends State<IntroScreen> with TickerProviderStateMixin {
  MapboxMap? _map;
  _Phase _phase = _Phase.planet;
  double _lat = kFallbackLat, _lon = kFallbackLon;
  bool _realGps = false;

  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 12))..repeat();
  late final AnimationController _twinkle = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  late final AnimationController _planetFade = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  late final AnimationController _petals = AnimationController(vsync: this, duration: const Duration(seconds: 20))..repeat();
  late final AnimationController _drop = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final AnimationController _bus = AnimationController(vsync: this, duration: const Duration(seconds: 12));
  late final AnimationController _decor = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  // gerbe de pétales du bouton « Discuter avec Emna »
  late final AnimationController _btnBurst = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));

  // Fraises, champignons, fleurs, cœurs autour de toi (décalages en pixels depuis le centre)
  static final List<(double, double, String, double)> _decoItems = () {
    final rnd = Random(8);
    const kinds = ['fraise', 'champi', 'fleur', 'coeur', 'fraise', 'fleur'];
    final out = <(double, double, String, double)>[];
    while (out.length < 22) {
      final dx = (rnd.nextDouble() - 0.5) * 2 * 520;
      final dy = (rnd.nextDouble() - 0.5) * 2 * 380;
      if (dx.abs() < 170 && dy.abs() < 200) continue; // pas sur l'avatar
      out.add((dx, dy, kinds[rnd.nextInt(kinds.length)], rnd.nextDouble() * 0.7));
    }
    return out;
  }();

  bool _started = false;
  bool _skipped = false;
  /// true quand Mapbox a vraiment chargé sa carte ; sinon on montre la carte dessinée.
  bool _styleLoaded = false;
  bool get _hasToken => kMapboxToken.isNotEmpty;
  ui.Size? _lastSize;

  @override
  void initState() {
    super.initState();
    // Secours : si le style Mapbox ne se charge pas (token, réseau, web), l'intro démarre quand même.
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted && !_started) {
        _started = true;
        unawaited(_runIntro());
      }
    });
  }

  /// Bouton « Passer » : on va directement à la fin (formulaire avec Emna).
  void _skip() {
    _skipped = true;
    _bus.stop();
    if (mounted) setState(() => _phase = _Phase.done);
  }

  /// Une étape de carte qui ne répond pas ne bloque jamais l'intro.
  Future<void> _safe(Future<void>? f, int ms) async {
    if (f == null) return;
    try {
      await f.timeout(Duration(milliseconds: ms));
    } catch (_) {}
  }

  bool get _stop => !mounted || _skipped;

  /// Redimensionne la carte plusieurs fois (le canevas web garde parfois sa taille de départ).
  void _fixMapSize() {
    for (final ms in [0, 200, 600, 1500, 3000]) {
      Future.delayed(Duration(milliseconds: ms), () { if (mounted) triggerMapResize(); });
    }
  }

  @override
  void dispose() {
    for (final c in [_spin, _twinkle, _planetFade, _pulse, _petals, _drop, _bus, _decor, _btnBurst]) {
      c.dispose();
    }
    super.dispose();
  }

  // ---------------------------------------------------------------- GPS
  Future<void> _locate() async {
    try {
      if (!await geo.Geolocator.isLocationServiceEnabled()) return;
      var perm = await geo.Geolocator.checkPermission();
      if (perm == geo.LocationPermission.denied) perm = await geo.Geolocator.requestPermission();
      if (perm == geo.LocationPermission.denied || perm == geo.LocationPermission.deniedForever) return;
      final p = await geo.Geolocator.getCurrentPosition(
        locationSettings: const geo.LocationSettings(accuracy: geo.LocationAccuracy.high, timeLimit: Duration(seconds: 8)),
      );
      _lat = p.latitude;
      _lon = p.longitude;
      _realGps = true;
    } catch (_) {
      // on garde la position d'exemple (Tunis)
    }
  }

  // ---------------------------------------------------------------- Carte
  Future<void> _onMapCreated(MapboxMap map) async {
    _map = map;
    _fixMapSize();
    try {
      await map.gestures.updateSettings(GesturesSettings(
        rotateEnabled: false, scrollEnabled: false, pinchToZoomEnabled: false, pitchEnabled: false, doubleTapToZoomInEnabled: false,
      ));
      await map.scaleBar.updateSettings(ScaleBarSettings(enabled: false));
    } catch (_) {
      // certains réglages n'existent pas encore sur le web
    }
  }

  Future<void> _onStyleLoaded(StyleLoadedEventData _) async {
    if (mounted) setState(() => _styleLoaded = true);
    try {
      await _map?.style.setProjection(StyleProjection(name: StyleProjectionName.globe));
    } catch (_) {
      // le style Standard est déjà en globe aux faibles zooms
    }
    _fixMapSize();
    if (!_started) {
      _started = true;
      unawaited(_runIntro());
    }
  }

  CameraOptions _cam(double lat, double lon, double zoom, {double pitch = 0}) =>
      CameraOptions(center: Point(coordinates: Position(lon, lat)), zoom: zoom, pitch: pitch, bearing: 0);

  Future<void> _wait(int ms) => Future.delayed(Duration(milliseconds: ms));

  Future<void> _runIntro() async {
    final gps = _locate().timeout(const Duration(seconds: 10), onTimeout: () {}); // en parallèle de la planète

    // 1) La planète tourne 4 s, pendant que le globe se tourne vers l'Afrique du Nord
    unawaited(_safe(_map?.easeTo(_cam(30, 5, 1.4), MapAnimationOptions(duration: 5500)), 7000));
    await _wait(4000);
    if (_stop) return;

    // 2) La planète se dissout dans la Terre
    await _planetFade.forward();
    if (_stop) return;
    setState(() => _phase = _Phase.globe);
    await gps;
    await _wait(500);
    if (_stop) return;

    // 3) Plongeon vers la position
    setState(() => _phase = _Phase.flying);
    await _safe(_map?.flyTo(_cam(_lat, _lon, 15, pitch: 40), MapAnimationOptions(duration: 6000)), 7000);
    await _wait(_map == null ? 1500 : 6200);
    if (_stop) return;

    // 4) Arrivée : avatar, ondes, décorations
    setState(() => _phase = _Phase.arrived);
    HapticFeedback.mediumImpact();
    await _drop.forward();
    _decor.forward();
    await _wait(3000);
    if (_stop) return;

    // 5) Le bus rose arrive, l'agente monte, le bus part vers les zones rurales
    setState(() => _phase = _Phase.bus);
    final busRun = _bus.forward();
    await _wait(4800);
    if (_stop) return;
    unawaited(_safe(_map?.easeTo(_cam(_lat, _lon, 11.5, pitch: 30), MapAnimationOptions(duration: 5500)), 7000));
    try {
      await busRun.orCancel;
    } on TickerCanceled {
      return;
    }
    if (!_stop) setState(() => _phase = _Phase.done);
  }

  // ---------------------------------------------------------------- UI
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final cx = w / 2, cy = h / 2;
        final showMe = _phase.index >= _Phase.arrived.index;
        final size = ui.Size(w, h);
        if (_lastSize != size) {
          _lastSize = size;
          _fixMapSize();
        }
        return Stack(fit: StackFit.expand, children: [
          // La vraie carte (globe au départ) — forcée en plein écran
          if (_hasToken)
            Positioned.fill(
              child: SizedBox(
                width: w,
                height: h,
                child: MapWidget(
                  key: const ValueKey('map'),
                  styleUri: MapboxStyles.STANDARD,
                  viewport: CameraViewportState(center: Point(coordinates: Position(-45, 15)), zoom: 0.9),
                  onMapCreated: _onMapCreated,
                  onStyleLoadedListener: _onStyleLoaded,
                ),
              ),
            ),
          // Carte dessinée de secours : pas de token, pas de réseau, ou Mapbox qui ne charge pas
          if (!_styleLoaded && _phase != _Phase.planet)
            Positioned.fill(
              child: AnimatedScale(
                duration: const Duration(seconds: 5),
                curve: Curves.easeInOutCubic,
                scale: _phase == _Phase.globe ? 0.55 : 1.0,
                child: CustomPaint(painter: _PastelMapPainter()),
              ),
            ),

          // Pétales roses après l'arrivée
          if (showMe) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: PetalsPainter(_petals)))),

          // Décorations roses
          if (showMe) _decorLayer(cx, cy),

          // Ondes + avatar au centre (la caméra est centrée sur la position)
          if (showMe)
            Positioned(left: cx - 150, top: cy - 40, width: 300, height: 80, child: CustomPaint(painter: RipplePainter(_pulse))),
          if (showMe) _avatar(cx, cy),
          if (_phase == _Phase.arrived)
            Positioned(left: 0, right: 0, top: cy - 250, child: const Center(child: PinkBubble(title: 'Tu es ici !', subtitle: 'la caravane arrive…'))),

          // Le bus rose fleuri
          if (_phase == _Phase.bus || _phase == _Phase.done) _busLayer(w, cx, cy),

          // Panneau du haut
          if (_phase.index >= _Phase.globe.index) _hud(),

          // Planète de fleurs (au-dessus de tout au début)
          if (_phase == _Phase.planet)
            Positioned.fill(child: FadeTransition(
              opacity: ReverseAnimation(_planetFade),
              child: ScaleTransition(
                scale: Tween(begin: 1.0, end: 1.08).animate(_planetFade),
                child: FlowerPlanet(spin: _spin, twinkle: _twinkle, size: min(w, h) * 0.6),
              ),
            )),
          if (_phase == _Phase.planet)
            Positioned(
              top: 70, left: 0, right: 0,
              child: Column(children: [
                Text('Fulla', style: brandTitle(size: 42, color: const Color(0xFFFF78B4))),
                SizedBox(height: 6),
                Text('ta mission commence là où tu es', style: TextStyle(fontSize: 16, color: Color(0xFFFFDCEB))),
              ]),
            ),

          // Passer l'intro à tout moment
          if (_phase != _Phase.done)
            Positioned(
              right: 16,
              bottom: 24,
              child: Pill3D(
                height: 46,
                color: NsColors.violet,
                onTap: _skip,
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('Passer', style: TextStyle(fontSize: 15)),
                  SizedBox(width: 6),
                  Icon(Icons.skip_next_rounded),
                ]),
              ),
            ),

          // Fin de l'intro
          if (_phase == _Phase.done) _endCard(),
        ]);
      }),
    );
  }

  Widget _decorLayer(double cx, double cy) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: Listenable.merge([_decor, _petals, _bus]),
        builder: (context, _) {
          // elles disparaissent quand le bus repart et que la carte dézoome
          final away = ((_bus.value - 0.40) / 0.15).clamp(0.0, 1.0);
          return Stack(children: [
            for (final (dx, dy, kind, delay) in _decoItems)
              Builder(builder: (context) {
                final g = ((_decor.value - delay / 1.8) / 0.35).clamp(0.0, 1.0);
                final scale = Curves.elasticOut.transform(g);
                final bob = sin(_petals.value * 2 * pi * 6 + dx) * 4;
                return Positioned(
                  left: cx + dx - 28,
                  top: cy + dy - 64 + bob,
                  child: Opacity(
                    opacity: (1 - away),
                    child: Transform.scale(scale: scale, alignment: Alignment.bottomCenter,
                        child: Image.asset('assets/images/$kind.png', width: 56)),
                  ),
                );
              }),
          ]);
        },
      ),
    );
  }

  Widget _avatar(double cx, double cy) {
    const hgt = 150.0;
    return AnimatedBuilder(
      animation: Listenable.merge([_drop, _bus]),
      builder: (context, _) {
        final drop = Curves.bounceOut.transform(_drop.value);
        // pendant le bus : l'agente glisse vers la porte et disparaît
        final board = Curves.easeInOut.transform(((_bus.value - 0.25) / 0.10).clamp(0.0, 1.0));
        final dx = -110 * board;
        return Positioned(
          left: cx - 45 + dx,
          top: cy - hgt + 8 - (1 - drop) * 400,
          child: Opacity(
            opacity: (1 - board).clamp(0.0, 1.0),
            child: Image.asset('assets/images/avatar.png', height: hgt),
          ),
        );
      },
    );
  }

  Widget _busLayer(double w, double cx, double cy) {
    const busW = 230.0;
    return AnimatedBuilder(
      animation: _bus,
      builder: (context, _) {
        final v = _bus.value;
        final stopX = cx - 120 - busW / 2;
        double x;
        bool leaving = v > 0.40;
        if (v < 0.25) {
          x = -busW + (stopX + busW) * Curves.easeOut.transform(v / 0.25);
        } else if (!leaving) {
          x = stopX;
        } else {
          x = stopX - (stopX + busW + 40) * Curves.easeIn.transform(((v - 0.40) / 0.45).clamp(0.0, 1.0));
        }
        final moving = v < 0.25 || (v > 0.40 && v < 0.85);
        final bob = moving ? sin(v * 200) * 2 : 0.0;
        return Stack(children: [
          Positioned(
            left: x,
            top: cy - 120 + bob,
            child: Image.asset(leaving ? 'assets/images/bus_gauche.png' : 'assets/images/bus_droite.png', width: busW),
          ),
          if (v > 0.33 && v < 0.85)
            Positioned(left: x - 20, top: cy - 185, child: const PinkBubble(title: 'En route pour la caravane !')),
        ]);
      },
    );
  }

  Widget _hud() {
    final coord = '${_lat.toStringAsFixed(3)}° N · ${_lon.toStringAsFixed(3)}° E';
    return Positioned(
      top: MediaQuery.of(context).padding.top + 12,
      left: 12,
      right: 12,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.93),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: NsColors.pink, width: 2),
        ),
        child: Row(children: [
          Text('Fulla', style: brandTitle(size: 24)),
          const Spacer(),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(_phase == _Phase.bus ? 'Direction : zones rurales' : coord,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: NsColors.ink)),
            Text(_realGps ? 'position GPS' : 'position d’exemple (GPS indisponible)',
                style: const TextStyle(fontSize: 11, color: NsColors.sub)),
          ]),
        ]),
      ),
    );
  }

  Widget _endCard() {
    return Positioned.fill(
      child: Container(
        color: const Color(0xB0280A28),
        alignment: Alignment.center,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('La mission commence…', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: Colors.white)),
          const SizedBox(height: 8),
          const Text('dépistage au plus près des femmes', style: TextStyle(fontSize: 15, color: Color(0xFFFFC8E1))),
          const SizedBox(height: 24),
          // Section formulaire
          ListenableBuilder(
            listenable: FullaStore.instance,
            builder: (context, _) {
              final done = FullaStore.instance.current?.answers != null;
              final card = ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: ClayCard(
                radius: 30,
                padding: const EdgeInsets.all(22),
                shadow: Colors.black,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  // 1 · Emna salue : petit balancement + bulle « Coucou ! »
                  SizedBox(
                    width: double.infinity,
                    height: 110,
                    child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                      AnimatedBuilder(
                        animation: _pulse,
                        builder: (context, child) => Transform.rotate(angle: sin(_pulse.value * 2 * pi) * 0.07, alignment: Alignment.bottomCenter, child: child),
                        child: const TalkingAvatar(persona: kEmnaPersona, talking: true, size: 84),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        child: AnimatedBuilder(
                          animation: _pulse,
                          builder: (context, child) => Transform.translate(offset: Offset(0, sin(_pulse.value * 2 * pi) * 3), child: child),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: const BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16), bottomRight: Radius.circular(16), bottomLeft: Radius.circular(4)),
                              border: Border.all(color: NsColors.pinkSoft, width: 2),
                              boxShadow: [BoxShadow(color: NsColors.pink.withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 4))],
                            ),
                            child: Text(done ? 'Re-coucou ! 🌸' : 'Coucou ! On y va\nensemble ? 💗',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: NsColors.pink)),
                          ),
                        ),
                      ),
                    ]),
                  ),
                  Text(done ? 'Ton formulaire est envoyé' : 'Mon formulaire',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: NsColors.ink)),
                  const SizedBox(height: 6),
                  Text(
                    done
                        ? 'Le médecin a reçu tes réponses. Emna peut t’aider à les modifier si quelque chose a changé.'
                        : 'Emna te pose quelques petites questions, comme une discussion. Tes réponses partent au médecin avec ton code.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: NsColors.sub),
                  ),
                  const SizedBox(height: 16),
                  // 4 · bouton qui respire + gerbe de pétales au clic
                  AnimatedBuilder(
                    animation: _pulse,
                    builder: (context, child) => Transform.scale(scale: 1 + 0.035 * sin(_pulse.value * 2 * pi), child: child),
                    child: CustomPaint(
                      foregroundPainter: _ButtonPetals(_btnBurst),
                      child: Pill3D(
                        width: double.infinity,
                        onTap: () {
                          if (_btnBurst.isAnimating) return;
                          _btnBurst.forward(from: 0);
                          Future.delayed(const Duration(milliseconds: 380), () {
                            if (mounted) Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuestionnaireScreen()));
                          });
                        },
                        child: Text(done ? 'Modifier avec Emna 💬' : 'Discuter avec Emna 💬', style: const TextStyle(fontSize: 17)),
                      ),
                    ),
                  ),
                ]),
              ),
              );
              return Stack(clipBehavior: Clip.none, children: [
                card,
                // 7 · fleurs-stickers dans les coins
                Positioned(left: -14, top: -14, child: Transform.rotate(angle: -0.35, child: Image.asset('assets/images/fleur.png', width: 46))),
                Positioned(right: -12, top: -16, child: Transform.rotate(angle: 0.4, child: Image.asset('assets/images/fleur.png', width: 38))),
              ]);
            },
          ),
          const SizedBox(height: 18),
          Pill3D(
            color: NsColors.violet,
            onTap: () => Navigator.of(context).pop(),
            child: const Text('Retour aux planètes', style: TextStyle(fontSize: 16)),
          ),
        ]),
        ),
      ),
    );
  }
}

/// Carte pastel dessinée (rues, lac, parcs) : remplace Mapbox quand il ne se charge pas.
class _PastelMapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, ui.Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFBEFF3));
    final rnd = Random(21);
    // parcs
    final park = Paint()..color = const Color(0xFFD5EEDB);
    for (var i = 0; i < 9; i++) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(rnd.nextDouble() * w, rnd.nextDouble() * h, 60 + rnd.nextDouble() * 140, 40 + rnd.nextDouble() * 90), const Radius.circular(30)),
          park);
    }
    // mer et lac
    final water = Paint()..color = const Color(0xFFBFDDF3);
    canvas.drawPath(
        Path()
          ..moveTo(w * 0.55, 0)
          ..quadraticBezierTo(w * 0.62, h * 0.18, w * 0.78, h * 0.22)
          ..quadraticBezierTo(w * 0.95, h * 0.26, w, h * 0.42)
          ..lineTo(w, 0)
          ..close(),
        water);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.72, h * 0.62), width: w * 0.22, height: h * 0.2), water);
    // rues : fines (blanches) puis grands axes (jaune pâle)
    void road(Offset a, Offset b, Offset c, double width, Color col) {
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(b.dx, b.dy, c.dx, c.dy);
      canvas.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width + 3
        ..color = const Color(0xFFEBD3DE));
      canvas.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..color = col);
    }

    for (var i = 0; i < 26; i++) {
      final y = rnd.nextDouble() * h, x = rnd.nextDouble() * w;
      if (i.isEven) {
        road(Offset(-20, y), Offset(w * 0.5, y + (rnd.nextDouble() - 0.5) * 160), Offset(w + 20, y + (rnd.nextDouble() - 0.5) * 120), 4, Colors.white);
      } else {
        road(Offset(x, -20), Offset(x + (rnd.nextDouble() - 0.5) * 160, h * 0.5), Offset(x + (rnd.nextDouble() - 0.5) * 120, h + 20), 4, Colors.white);
      }
    }
    road(Offset(-20, h * 0.35), Offset(w * 0.45, h * 0.55), Offset(w + 20, h * 0.8), 9, const Color(0xFFFFE7A8));
    road(Offset(w * 0.3, -20), Offset(w * 0.38, h * 0.5), Offset(w * 0.25, h + 20), 9, const Color(0xFFFFE7A8));
    // petits points roses (quartiers)
    final dot = Paint()..color = const Color(0xFFF7C6DA);
    for (var i = 0; i < 40; i++) {
      canvas.drawCircle(Offset(rnd.nextDouble() * w, rnd.nextDouble() * h), 3 + rnd.nextDouble() * 4, dot);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Pétales qui jaillissent du bouton « Discuter avec Emna ».
class _ButtonPetals extends CustomPainter {
  _ButtonPetals(this.t) : super(repaint: t);
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    if (v == 0 || v == 1) return;
    final c = size.center(Offset.zero);
    final paint = Paint();
    const cols = [Color(0xFFFF8FC2), Colors.white, Color(0xFFFFC2E0), Color(0xFFE2457F)];
    for (var i = 0; i < 18; i++) {
      final a = i * 2 * pi / 18 + (i.isEven ? 0.15 : -0.1);
      final d = (40 + size.width * 0.35) * Curves.easeOutCubic.transform(v);
      final pos = c + Offset(cos(a) * d, sin(a) * d * 0.55 + v * v * 30);
      paint.color = cols[i % cols.length].withOpacity((1 - v) * 0.95);
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(a + v * 4);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 13 * (1 - v * 0.4), height: 8 * (1 - v * 0.4)), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ButtonPetals old) => false;
}
