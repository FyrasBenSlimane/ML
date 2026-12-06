import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

import 'screens/login_screen.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets/voice_clips.dart';

/// Le jeton Mapbox est passé au lancement, jamais écrit dans le code :
/// flutter run --dart-define=MAPBOX_ACCESS_TOKEN=pk.xxxxx
const String kMapboxToken = String.fromEnvironment('MAPBOX_ACCESS_TOKEN');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MapboxOptions.setAccessToken(kMapboxToken);
  FullaStore.instance.startSync(); // base MySQL (XAMPP) via l'API PHP
  VoiceClips.load(); // phrases des assistantes enregistrées avec une voix naturelle
  runApp(const FullaApp());
}

class FullaApp extends StatelessWidget {
  const FullaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fulla',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: NsColors.pink,
        fontFamily: GoogleFonts.nunito().fontFamily,
      ),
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
