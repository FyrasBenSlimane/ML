import 'package:flutter/material.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

import 'screens/login_screen.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets/theme_toggle.dart';
import 'widgets/voice_clips.dart';

/// Le jeton Mapbox est passé au lancement, jamais écrit dans le code :
/// flutter run --dart-define=MAPBOX_ACCESS_TOKEN=pk.xxxxx
const String kMapboxToken = String.fromEnvironment('MAPBOX_ACCESS_TOKEN');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MapboxOptions.setAccessToken(kMapboxToken);
  FullaStore.instance.startSync(); // base MySQL (XAMPP) via l'API PHP
  VoiceClips.load(); // phrases des assistantes enregistrées avec une voix naturelle
  loadThemeMode(); // clair / sombre : le dernier choix, sinon comme le téléphone
  runApp(const FullaApp());
}

class FullaApp extends StatefulWidget {
  const FullaApp({super.key});

  @override
  State<FullaApp> createState() => _FullaAppState();
}

/// Le thème de l'app reste clair (les parties de chacune gardent leurs couleurs) ; quand le mode clair / sombre
/// change (bouton ou réglage du téléphone), tout est redessiné pour que les écrans prêts suivent.
class _FullaAppState extends State<FullaApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FullaTheme.mode.addListener(_redrawAll);
  }

  @override
  void dispose() {
    FullaTheme.mode.removeListener(_redrawAll);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => _redrawAll();

  /// Reconstruit chaque élément (même les widgets const), car les couleurs sombres sont lues au moment du build.
  void _redrawAll() {
    void mark(Element e) {
      e.markNeedsBuild();
      e.visitChildren(mark);
    }

    if (mounted) (context as Element).visitChildren(mark);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fulla',
      debugShowCheckedModeBanner: false,
      theme: FullaTheme.material(dark: false),
      home: kMapboxToken.isEmpty ? const _MissingToken() : const LoginScreen(),
    );
  }
}

class _MissingToken extends StatelessWidget {
  const _MissingToken();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Jeton Mapbox manquant.\n\nLance l’app avec :\n'
            '--dart-define=MAPBOX_ACCESS_TOKEN=pk.xxxxx',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
