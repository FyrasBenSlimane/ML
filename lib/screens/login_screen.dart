import 'dart:math';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../session.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/effects.dart';
import '../widgets/fx3d.dart';
import '../widgets/speech.dart';

/// Premier écran : logo Fulla + connexion / inscription, avec choix du rôle (patiente ou médecin).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with TickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  late final AnimationController _petals = AnimationController(vsync: this, duration: const Duration(seconds: 20))..repeat();
  bool _showPass = false;
  Role _role = Role.patiente;
  bool _signup = false;
  bool _consent = false;
  bool _codeSent = false;
  String _lang = 'Arabe tunisien';
  final _phone = TextEditingController();
  final _first = TextEditingController();
  final _village = TextEditingController();
  final _ident = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _float.dispose();
    _petals.dispose();
    stopSpeaking();
    _phone.dispose();
    _first.dispose();
    _village.dispose();
    _ident.dispose();
    _pass.dispose();
    super.dispose();
  }

  static const _roles = [
    (Role.patiente, 'Patiente', 'je remplis mon formulaire moi-même', Icons.favorite_rounded, Color(0xFFFF5FA2)),
    (Role.medecin, 'Médecin', 'je décide et j’oriente', Icons.medical_services_rounded, Color(0xFF6E8FD8)),
  ];

  Future<void> _submit() async {
    if (_busy) return;
    if (_signup && _role != Role.patiente) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        backgroundColor: NsColors.ink,
        content: Text('Demande envoyée · votre compte sera créé par l’hôpital.'),
      ));
      setState(() => _signup = false);
      return;
    }
    if (_signup && !_consent) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        backgroundColor: NsColors.pink,
        content: Text('Coche la case d’accord pour continuer.'),
      ));
      return;
    }
    if (_role == Role.patiente) {
      if (_phone.text.replaceAll(RegExp(r'[^0-9]'), '').length < 6) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          backgroundColor: NsColors.pink,
          content: Text('Écris ton numéro de téléphone (au moins 6 chiffres).'),
        ));
        return;
      }
      FullaStore.instance.loginPatient(
        _phone.text,
        firstName: _signup ? _first.text.trim() : null,
        village: _signup ? _village.text.trim() : null,
        language: _signup ? _lang : null,
      );
    } else {
      // agente / médecin : vérification dans la base (table users)
      setState(() => _busy = true);
      final err = await FullaStore.instance.loginStaff(_ident.text.trim(), _pass.text, _role == Role.agente ? 'agente' : 'medecin');
      if (!mounted) return;
      setState(() => _busy = false);
      if (err != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: NsColors.pink, content: Text(err)));
        return;
      }
    }
    if (!mounted) return;
    openSession(context, _role);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Aurora(
        base: const [Color(0xFFFFE6F1), Color(0xFFF1E3FF)],
        blobs: const [Color(0xFFFFB8D6), Color(0xFFD3BDFF), Color(0xFFFFD3E6), Color(0xFFFFC4E0)],
        child: Stack(children: [
          // pétales qui tombent doucement
          Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: PetalsPainter(_petals, opacity: 0.45)))),
          Positioned.fill(
            child: SafeArea(
            child: LayoutBuilder(builder: (context, box) {
              final wide = box.maxWidth > 900;
              final card = Reveal(
                delay: 250,
                child: ClayCard(padding: EdgeInsets.all(wide ? 32 : 22), radius: 34, lift: false, child: _form()),
              );
              if (wide) {
                return Row(children: [
                  Expanded(flex: 11, child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(40), child: _hero(true)))),
                  Expanded(flex: 9, child: Center(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 32, 48, 32), child: card))),
                ]);
              }
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(children: [_hero(false), const SizedBox(height: 18), card]),
                  ),
                ),
              );
            }),
          ),
          ),
        ]),
      ),
    );
  }

  /// Le logo Fulla qui flotte, avec un halo, et la phrase d'accueil.
  Widget _hero(bool wide) {
    final logoW = wide ? 400.0 : 240.0;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Reveal(
          child: SizedBox(
            width: logoW * 1.15,
            height: logoW * 0.82,
            child: Stack(alignment: Alignment.center, children: [
              // halo rose derrière le cœur
              Container(
                width: logoW * 1.1,
                height: logoW * 0.8,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [Color(0x66FF8CC0), Color(0x00FF8CC0)]),
                ),
              ),
              AnimatedBuilder(
                animation: _float,
                builder: (context, child) => Transform.translate(
                  offset: Offset(0, sin(_float.value * 2 * pi) * 9),
                  child: Transform.rotate(angle: sin(_float.value * 2 * pi) * 0.025, child: child),
                ),
                child: Image.asset('assets/images/logo.png', width: logoW),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 6),
        Reveal(
          delay: 120,
          // même style d'écriture que le logo : script arrondi, rose, liseré blanc
          child: Text(
            'Le dépistage du cancer du sein,\nau plus près des femmes.',
            textAlign: TextAlign.center,
            style: GoogleFonts.pacifico(
              fontSize: wide ? 30 : 22,
              height: 1.45,
              color: const Color(0xFFE0337A),
              shadows: const [
                Shadow(color: Colors.white, offset: Offset(0, 2), blurRadius: 0),
                Shadow(color: Colors.white, offset: Offset(0, -1), blurRadius: 0),
                Shadow(color: Color(0x66C2185B), offset: Offset(0, 4), blurRadius: 8),
              ],
            ),
          ),
        ),
      ]),
    );
  }

  /// Choix du rôle dans la carte : deux pastilles.
  Widget _roleSwitch() => Row(children: [
        for (var i = 0; i < _roles.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                _role = _roles[i].$1;
                _codeSent = false;
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  color: _role == _roles[i].$1 ? _roles[i].$5 : Colors.white,
                  border: Border.all(color: _role == _roles[i].$1 ? _roles[i].$5 : const Color(0xFFF0D6E4), width: 2),
                  boxShadow: _role == _roles[i].$1 ? [BoxShadow(color: _roles[i].$5.withOpacity(0.35), blurRadius: 14, offset: const Offset(0, 6))] : const [],
                ),
                child: Column(children: [
                  Icon(_roles[i].$4, color: _role == _roles[i].$1 ? Colors.white : _roles[i].$5, size: 26),
                  const SizedBox(height: 4),
                  Text(_roles[i].$2,
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: _role == _roles[i].$1 ? Colors.white : NsColors.ink)),
                  Text(_roles[i].$3,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11, color: _role == _roles[i].$1 ? Colors.white.withOpacity(0.9) : NsColors.sub)),
                ]),
              ),
            ),
          ),
        ],
      ]);

  Widget _form() {
    final isPatient = _role == Role.patiente;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        // onglets
        Container(
          padding: const EdgeInsets.all(5),
          decoration: insetDecoration(color: const Color(0xFFFBE3EE)),
          child: Row(children: [
            _tab('Se connecter', !_signup, () => setState(() => _signup = false)),
            _tab('Créer un compte', _signup, () => setState(() => _signup = true)),
          ]),
        ),
        const SizedBox(height: 18),
        _roleSwitch(),
        const SizedBox(height: 20),
        Text(
          switch (_role) {
            Role.patiente => _signup ? 'Bienvenue parmi nous' : 'Bon retour !',
            Role.agente => _signup ? 'Demande d’accès agente' : 'Espace agente de santé',
            Role.medecin => _signup ? 'Demande d’accès médecin' : 'Espace médecin',
          },
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: NsColors.ink),
        ),
        const SizedBox(height: 4),
        Text(
          isPatient
              ? 'Pas besoin de mot de passe. Ton numéro te donne ton code Fulla.'
              : (_signup ? 'Les comptes sont créés par l’hôpital après vérification.' : 'Connecte-toi avec ton identifiant.'),
          style: const TextStyle(fontSize: 14, color: NsColors.sub),
        ),
        const SizedBox(height: 20),
        if (isPatient) ..._patientFields() else ..._staffFields(),
        const SizedBox(height: 20),
        Pill3D(
          width: double.infinity,
          height: 58,
          onTap: _submit,
          child: Text(
            _signup ? (isPatient ? 'Créer mon espace' : 'Envoyer la demande') : 'Entrer',
            style: const TextStyle(fontSize: 17),
          ),
        ),
        if (isPatient) ...[
          const SizedBox(height: 10),
          Pill3D(
            width: double.infinity,
            height: 50,
            color: const Color(0xFFF59AC4),
            // voix naturelle enregistrée (assets/audio/voice, ml/ryma/make_fulla_voice.py) ; sinon la voix du navigateur
            onTap: () async {
              final signup = _signup;
              if (await playVoice(signup ? 'assets/audio/voice/login_signup.mp3' : 'assets/audio/voice/login_back.mp3')) return;
              speakNow(cleanForSpeech(signup
                  ? 'Bienvenue sur Fulla. Écris ton prénom, ton numéro de téléphone et ton village, coche la case d’accord, puis touche Créer mon espace. Ton numéro te donne ton code Fulla, sans mot de passe.'
                  : 'Bon retour sur Fulla. Écris ton numéro de téléphone, puis touche Entrer.'));
            },
            child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.volume_up_rounded),
              SizedBox(width: 8),
              Text('Écouter les explications'),
            ]),
          ),
        ],
        const SizedBox(height: 14),
        Text(isPatient ? 'Tes données sont gardées dans la base Fulla, liées à ton code.' : 'Compte de démo : medecin@fulla.tn · mot de passe fulla2026',
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: NsColors.sub)),
      ]),
    );
  }

  List<Widget> _patientFields() => [
        if (_signup) ...[
          _field('Prénom', Icons.person_rounded, controller: _first),
          const SizedBox(height: 12),
        ],
        Row(children: [
          Expanded(child: _field('Numéro de téléphone', Icons.phone_rounded, keyboard: TextInputType.phone, controller: _phone)),
          if (!_signup) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: () => setState(() => _codeSent = true),
              child: Text(_codeSent ? 'Renvoyer' : 'Recevoir le code', style: const TextStyle(color: NsColors.pink, fontWeight: FontWeight.w700)),
            ),
          ],
        ]),
        if (!_signup && _codeSent) ...[
          const SizedBox(height: 12),
          _field('Code reçu par SMS', Icons.sms_rounded, keyboard: TextInputType.number),
        ],
        if (_signup) ...[
          const SizedBox(height: 12),
          _field('Village', Icons.home_rounded, controller: _village),
          const SizedBox(height: 8),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: NsColors.pink,
            value: _consent,
            onChanged: (v) => setState(() => _consent = v ?? false),
            title: const Text('J’accepte que mes réponses soient lues par un médecin.', style: TextStyle(fontSize: 13, color: NsColors.ink)),
          ),
        ],
      ];

  List<Widget> _staffFields() => [
        if (_signup) ...[
          _field('Nom et prénom', Icons.badge_rounded),
          const SizedBox(height: 12),
          _field(_role == Role.medecin ? 'Service / hôpital' : 'Centre de santé', Icons.local_hospital_rounded),
          const SizedBox(height: 12),
          _field('E-mail professionnel', Icons.mail_rounded, keyboard: TextInputType.emailAddress),
        ] else ...[
          _field('Identifiant ou e-mail', Icons.person_rounded, keyboard: TextInputType.emailAddress, controller: _ident),
          const SizedBox(height: 12),
          _field('Mot de passe', Icons.lock_rounded, obscure: !_showPass, controller: _pass,
              suffix: IconButton(icon: Icon(_showPass ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: NsColors.sub), onPressed: () => setState(() => _showPass = !_showPass))),
        ],
      ];

  Widget _tab(String label, bool on, VoidCallback tap) => Expanded(
        child: GestureDetector(
          onTap: tap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: on
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color(0xFFFFEEF6)]),
                    boxShadow: const [BoxShadow(color: Color(0x40E2457F), blurRadius: 12, offset: Offset(0, 5))],
                  )
                : const BoxDecoration(),
            child: Text(label, textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w700, color: on ? NsColors.pink : NsColors.sub)),
          ),
        ),
      );

  Widget _field(String hint, IconData icon, {bool obscure = false, TextInputType? keyboard, TextEditingController? controller, Widget? suffix}) => TextField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboard,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: Icon(icon, color: NsColors.pink),
          suffixIcon: suffix,
          filled: true,
          fillColor: const Color(0xFFFFFBFD),
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: Color(0xFFF3D2E3))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: Color(0xFFF3D2E3), width: 2)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: NsColors.pink, width: 2)),
        ),
      );
}
