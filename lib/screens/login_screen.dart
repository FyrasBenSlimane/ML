import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../session.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/effects.dart';
import '../widgets/fx3d.dart';
import '../widgets/theme_toggle.dart';

/// Premier écran : logo Fulla + connexion / inscription, avec choix du rôle (patiente, agente ou médecin).
/// Patiente : téléphone + code secret à 4 chiffres. Agente / médecin : e-mail + mot de passe (compte créé tout de suite).
/// Les erreurs s'affichent sous le champ concerné ; si le serveur est éteint, on entre en mode démo hors ligne.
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
  String _lang = 'Arabe tunisien';
  final _phone = TextEditingController();
  final _first = TextEditingController();
  final _village = TextEditingController();
  final _pin = TextEditingController();
  final _pin2 = TextEditingController();
  final _name = TextEditingController();
  final _service = TextEditingController();
  final _ident = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  bool _busy = false;

  /// Erreur par champ (clé = nom du champ), et erreur générale (serveur, compte bloqué…).
  Map<String, String> _err = {};
  String? _general;

  /// Le numéro n'a pas encore d'espace : on propose de le créer.
  bool _unknownPhone = false;

  @override
  void dispose() {
    _float.dispose();
    _petals.dispose();
    for (final c in [_phone, _first, _village, _pin, _pin2, _name, _service, _ident, _pass, _pass2]) {
      c.dispose();
    }
    super.dispose();
  }

  static const _roles = [
    (Role.patiente, 'Patiente', 'mon espace santé', Icons.favorite_rounded, Color(0xFFFF5FA2)),
    (Role.agente, 'Agente', 'je visite les villages', Icons.volunteer_activism_rounded, Color(0xFF2FA58A)),
    (Role.medecin, 'Médecin', 'je décide et j’oriente', Icons.medical_services_rounded, Color(0xFF6E8FD8)),
  ];

  static const _langs = ['Arabe tunisien', 'Français'];

  // couleurs du jour / de la nuit (FullaTheme) : texte, champs, pastilles
  static bool get _night => FullaTheme.dark;
  static Color get _ink => _night ? const Color(0xFFF6EEFB) : NsColors.ink;
  static Color get _sub => _night ? const Color(0xFFBFAFD0) : NsColors.sub;
  static Color get _fill => _night ? const Color(0xFF2A1F3D) : const Color(0xFFFFFBFD);
  static Color get _edge => _night ? const Color(0xFF45345C) : const Color(0xFFF3D2E3);

  void _mode({bool? signup, Role? role}) => setState(() {
        _signup = signup ?? _signup;
        _role = role ?? _role;
        _err = {};
        _general = null;
        _unknownPhone = false;
      });

  static int _digits(String s) => s.replaceAll(RegExp(r'[^0-9]'), '').length;

  /// Un code trop facile à deviner (0000, 1111, 1234, 4321…) est refusé à l'inscription.
  static bool _easyPin(String p) => RegExp(r'^(\d)\1{3}$').hasMatch(p) || '0123456789'.contains(p) || '9876543210'.contains(p);

  /// Vérifie les champs avant d'appeler le serveur. Renvoie les erreurs par champ.
  Map<String, String> _check() {
    final e = <String, String>{};
    if (_role == Role.patiente) {
      if (_signup && _first.text.trim().isEmpty) e['first'] = 'Écris ton prénom.';
      if (_digits(_phone.text) < 8) e['phone'] = 'Écris ton numéro de téléphone (8 chiffres).';
      if (!RegExp(r'^\d{4}$').hasMatch(_pin.text)) {
        e['pin'] = 'Le code secret a 4 chiffres.';
      } else if (_signup && _easyPin(_pin.text)) {
        e['pin'] = 'Trop facile à deviner : choisis un autre code.';
      }
      if (_signup && e['pin'] == null && _pin2.text != _pin.text) e['pin2'] = 'Les deux codes ne sont pas pareils.';
      if (_signup && !_consent) e['consent'] = 'Coche la case pour continuer.';
    } else {
      if (_signup && _name.text.trim().isEmpty) e['name'] = 'Écris votre nom et prénom.';
      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_ident.text.trim())) e['ident'] = 'Écris une adresse e-mail valide.';
      if (_signup ? _pass.text.length < 8 : _pass.text.isEmpty) {
        e['pass'] = _signup ? 'Au moins 8 caractères.' : 'Écris votre mot de passe.';
      }
      if (_signup && e['pass'] == null && _pass2.text != _pass.text) e['pass2'] = 'Les deux mots de passe ne sont pas pareils.';
    }
    return e;
  }

  Future<void> _submit() async {
    if (_busy) return;
    final e = _check();
    setState(() {
      _err = e;
      _general = null;
      _unknownPhone = false;
    });
    if (e.isNotEmpty) return;
    setState(() => _busy = true);
    final store = FullaStore.instance;
    final role = _role == Role.agente ? 'agente' : 'medecin';
    (String, String)? fail;
    if (_role == Role.patiente) {
      fail = _signup
          ? await store.signupPatient(_phone.text.trim(),
              firstName: _first.text.trim(), village: _village.text.trim(), language: _lang, pin: _pin.text)
          : await store.loginPatientPin(_phone.text.trim(), _pin.text);
    } else if (_signup) {
      fail = await store.signupStaff(
          role: role, email: _ident.text.trim(), password: _pass.text, name: _name.text.trim(), service: _service.text.trim());
    } else {
      final msg = await store.loginStaff(_ident.text.trim(), _pass.text, role);
      if (msg != null) fail = ('wrong', msg);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (fail != null) {
      final (code, msg) = fail;
      setState(() {
        switch (code) {
          case 'unknown':
            _err = {'phone': msg};
            _unknownPhone = true;
          case 'wrong' when _role == Role.patiente:
            _err = {'pin': msg};
            _pin.clear();
          case 'wrong':
            _err = {'pass': msg};
          case 'exists' when _role == Role.patiente:
            _err = {'phone': msg};
          case 'exists':
            _err = {'ident': msg};
          default:
            _general = msg;
        }
      });
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    if (store.offlineDemo) {
      messenger.showSnackBar(const SnackBar(
        backgroundColor: NsColors.doubt,
        duration: Duration(seconds: 6),
        content: Text('Serveur Fulla injoignable · mode démo hors ligne. Les réponses seront envoyées dès son retour.'),
      ));
    } else if (store.pinJustSet) {
      messenger.showSnackBar(const SnackBar(backgroundColor: NsColors.ok, content: Text('Ton code secret est enregistré 🔒 Garde-le pour toi.')));
    }
    openSession(context, _role);
  }

  void _forgotPin() => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Code secret oublié ?'),
          content: const Text(
              'Pas de souci 💗 Demande à ton médecin ou à ton agente de santé : ils peuvent remettre ton code à zéro '
              'depuis leur espace. Ensuite, connecte-toi avec ton numéro et choisis un nouveau code.',
              style: TextStyle(height: 1.45)),
          actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('D’accord'))],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final night = _night;
    return FullaDarkScope(
      child: Scaffold(
      body: Aurora(
        base: night ? const [Color(0xFF1E1030), Color(0xFF161A38)] : const [Color(0xFFFFE6F1), Color(0xFFF1E3FF)],
        blobs: night
            ? const [Color(0xFF5E2A6E), Color(0xFF2E2F7A), Color(0xFF6A2B55), Color(0xFF3B2A6E)]
            : const [Color(0xFFFFB8D6), Color(0xFFD3BDFF), Color(0xFFFFD3E6), Color(0xFFFFC4E0)],
        child: Stack(children: [
          // pétales qui tombent doucement
          Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: PetalsPainter(_petals, opacity: 0.45)))),
          Positioned.fill(
            child: SafeArea(
              child: LayoutBuilder(builder: (context, box) {
                final wide = box.maxWidth > 900;
                final card = Reveal(
                  delay: 250,
                  child: ClayCard(
                      padding: EdgeInsets.all(wide ? 32 : 20),
                      radius: 34,
                      lift: false,
                      top: night ? const Color(0xFF261B38) : Colors.white,
                      bottom: night ? const Color(0xFF1D152C) : const Color(0xFFFBE9F3),
                      shadow: night ? Colors.black : const Color(0xFF78285F),
                      borderColor: night ? const Color(0xFF3A2C4D) : null,
                      child: AutofillGroup(child: _form())),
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
          // lune / soleil : mode sombre ou clair (gardé pour la prochaine fois)
          PositionedDirectional(
            top: MediaQuery.paddingOf(context).top + 8,
            end: 8,
            child: Container(
              decoration: BoxDecoration(shape: BoxShape.circle, color: (night ? Colors.black : Colors.white).withValues(alpha: 0.35)),
              child: ThemeToggle(color: night ? const Color(0xFFFFD27A) : const Color(0xFF8A5BC9)),
            ),
          ),
        ]),
      ),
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
              color: _night ? const Color(0xFFFF8CC0) : const Color(0xFFE0337A),
              shadows: _night
                  ? const [Shadow(color: Color(0x99E2457F), blurRadius: 18)]
                  : const [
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

  /// Choix du rôle dans la carte : trois pastilles.
  Widget _roleSwitch() => Row(children: [
        for (var i = 0; i < _roles.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              button: true,
              selected: _role == _roles[i].$1,
              label: _roles[i].$2,
              child: GestureDetector(
                onTap: () => _mode(role: _roles[i].$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    color: _role == _roles[i].$1 ? _roles[i].$5 : _fill,
                    border: Border.all(color: _role == _roles[i].$1 ? _roles[i].$5 : _edge, width: 2),
                    boxShadow: _role == _roles[i].$1 ? [BoxShadow(color: _roles[i].$5.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 6))] : const [],
                  ),
                  child: Column(children: [
                    Icon(_roles[i].$4, color: _role == _roles[i].$1 ? Colors.white : _roles[i].$5, size: 24),
                    const SizedBox(height: 4),
                    Text(_roles[i].$2,
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: _role == _roles[i].$1 ? Colors.white : _ink)),
                    Text(_roles[i].$3,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: TextStyle(fontSize: 10.5, height: 1.2, color: _role == _roles[i].$1 ? Colors.white.withValues(alpha: 0.9) : _sub)),
                  ]),
                ),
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
          decoration: _night
              ? BoxDecoration(color: const Color(0xFF1A1328), borderRadius: BorderRadius.circular(30), border: Border.all(color: _edge))
              : insetDecoration(color: const Color(0xFFFBE3EE)),
          child: Row(children: [
            _tab('Se connecter', !_signup, () => _mode(signup: false)),
            _tab('Créer un compte', _signup, () => _mode(signup: true)),
          ]),
        ),
        const SizedBox(height: 18),
        _roleSwitch(),
        const SizedBox(height: 20),
        Text(
          switch (_role) {
            Role.patiente => _signup ? 'Bienvenue parmi nous' : 'Bon retour !',
            Role.agente => _signup ? 'Nouveau compte agente' : 'Espace agente de santé',
            Role.medecin => _signup ? 'Nouveau compte médecin' : 'Espace médecin',
          },
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: _ink),
        ),
        const SizedBox(height: 4),
        Text(
          isPatient
              ? (_signup ? 'Choisis un code secret à 4 chiffres : il protège ton espace.' : 'Ton numéro et ton code secret à 4 chiffres.')
              : (_signup ? 'Votre compte est prêt tout de suite.' : 'Connectez-vous avec votre e-mail.'),
          style: TextStyle(fontSize: 14, color: _sub),
        ),
        const SizedBox(height: 20),
        if (isPatient) ..._patientFields() else ..._staffFields(),
        if (_general != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: _night ? const Color(0xFF3A1F33) : const Color(0xFFFFEEF3),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: NsColors.alert.withValues(alpha: 0.4))),
            child: Row(children: [
              const Icon(Icons.error_outline_rounded, color: NsColors.alert),
              const SizedBox(width: 10),
              Expanded(child: Text(_general!, style: TextStyle(color: _ink, fontSize: 13.5, height: 1.35))),
            ]),
          ),
        ],
        const SizedBox(height: 20),
        Pill3D(
          width: double.infinity,
          height: 58,
          onTap: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
              : Text(_signup ? (isPatient ? 'Créer mon espace' : 'Créer mon compte') : 'Entrer', style: const TextStyle(fontSize: 17)),
        ),
        const SizedBox(height: 14),
        Text(
            isPatient
                ? 'Ton code secret reste à toi : personne d’autre ne le voit, même pas le médecin.'
                : 'Comptes de démo : medecin@fulla.tn · agente@fulla.tn · mot de passe fulla2026',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: _sub)),
      ]),
    );
  }

  List<Widget> _patientFields() => [
        if (_signup) ...[
          _field('first', 'Prénom', Icons.person_rounded, controller: _first, autofill: AutofillHints.givenName),
          const SizedBox(height: 12),
        ],
        _field('phone', 'Numéro de téléphone', Icons.phone_rounded,
            keyboard: TextInputType.phone,
            controller: _phone,
            autofill: AutofillHints.telephoneNumber,
            format: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]'))]),
        if (_unknownPhone)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => _mode(signup: true),
              icon: const Icon(Icons.add_circle_rounded, color: NsColors.pink),
              label: const Text('Créer mon espace avec ce numéro', style: TextStyle(color: NsColors.pink, fontWeight: FontWeight.w800)),
            ),
          ),
        if (_signup) ...[
          const SizedBox(height: 12),
          _field('village', 'Village (facultatif)', Icons.home_rounded, controller: _village, autofill: AutofillHints.addressCity),
          const SizedBox(height: 12),
          _langPicker(),
        ],
        const SizedBox(height: 12),
        _field('pin', _signup ? 'Choisis ton code secret (4 chiffres)' : 'Code secret (4 chiffres)', Icons.lock_rounded,
            controller: _pin, pin: true, last: !_signup),
        if (_signup) ...[
          const SizedBox(height: 12),
          _field('pin2', 'Écris-le encore une fois', Icons.lock_outline_rounded, controller: _pin2, pin: true, last: true),
          const SizedBox(height: 4),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: NsColors.pink,
            value: _consent,
            onChanged: (v) => setState(() {
              _consent = v ?? false;
              _err.remove('consent');
            }),
            title: Text('J’accepte que mes réponses soient lues par un médecin.', style: TextStyle(fontSize: 13, color: _ink)),
            subtitle: _err['consent'] == null ? null : Text(_err['consent']!, style: const TextStyle(color: NsColors.alert, fontSize: 12)),
          ),
        ] else
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(onPressed: _forgotPin, child: Text('Code secret oublié ?', style: TextStyle(color: _sub))),
          ),
      ];

  /// La langue dans laquelle la patiente préfère qu'on lui parle (gardée dans sa fiche).
  Widget _langPicker() => Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.translate_rounded, color: NsColors.pink, size: 20),
          const SizedBox(width: 8),
          Text('Langue', style: TextStyle(color: _sub, fontWeight: FontWeight.w700)),
        ]),
        for (final l in _langs)
          ChoiceChip(
            label: Text(l),
            selected: _lang == l,
            selectedColor: _night ? const Color(0xFF5A2A4E) : NsColors.pinkSoft,
            onSelected: (_) => setState(() => _lang = l),
          ),
      ]);

  List<Widget> _staffFields() => [
        if (_signup) ...[
          _field('name', 'Nom et prénom', Icons.badge_rounded, controller: _name, autofill: AutofillHints.name),
          const SizedBox(height: 12),
          _field('service', _role == Role.medecin ? 'Service / hôpital' : 'Centre de santé', Icons.local_hospital_rounded, controller: _service),
          const SizedBox(height: 12),
        ],
        _field('ident', 'E-mail', Icons.mail_rounded, keyboard: TextInputType.emailAddress, controller: _ident, autofill: AutofillHints.email),
        const SizedBox(height: 12),
        _field('pass', _signup ? 'Mot de passe (8 caractères ou plus)' : 'Mot de passe', Icons.lock_rounded,
            obscure: !_showPass,
            controller: _pass,
            autofill: _signup ? AutofillHints.newPassword : AutofillHints.password,
            last: !_signup,
            suffix: IconButton(
                tooltip: _showPass ? 'Cacher' : 'Afficher',
                icon: Icon(_showPass ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: _sub),
                onPressed: () => setState(() => _showPass = !_showPass))),
        if (_signup) ...[
          const SizedBox(height: 12),
          _field('pass2', 'Écrivez-le encore une fois', Icons.lock_outline_rounded,
              obscure: !_showPass, controller: _pass2, autofill: AutofillHints.newPassword, last: true),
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
                    gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: _night ? const [Color(0xFF3D2A55), Color(0xFF33244A)] : const [Colors.white, Color(0xFFFFEEF6)]),
                    boxShadow: const [BoxShadow(color: Color(0x40E2457F), blurRadius: 12, offset: Offset(0, 5))],
                  )
                : const BoxDecoration(),
            child: Text(label, textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w700, color: on ? (_night ? const Color(0xFFFF8CC0) : NsColors.pink) : _sub)),
          ),
        ),
      );

  /// Un champ du formulaire. [key] relie le champ à son message d'erreur ; [pin] = 4 chiffres cachés ;
  /// [last] = Entrée valide le formulaire.
  Widget _field(String key, String hint, IconData icon,
      {bool obscure = false,
      bool pin = false,
      bool last = false,
      TextInputType? keyboard,
      required TextEditingController controller,
      String? autofill,
      List<TextInputFormatter>? format,
      Widget? suffix}) {
    final error = _err[key];
    return TextField(
      controller: controller,
      obscureText: obscure || pin,
      keyboardType: pin ? TextInputType.number : keyboard,
      textInputAction: last ? TextInputAction.done : TextInputAction.next,
      onSubmitted: last ? (_) => _submit() : null,
      onChanged: error == null ? null : (_) => setState(() => _err.remove(key)),
      autofillHints: autofill == null ? null : [autofill],
      inputFormatters: pin ? [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)] : format,
      style: pin ? const TextStyle(letterSpacing: 8, fontWeight: FontWeight.w800) : null,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: pin ? const TextStyle(letterSpacing: 0, fontWeight: FontWeight.w400) : null,
        errorText: error,
        errorMaxLines: 2,
        prefixIcon: Icon(icon, color: error == null ? NsColors.pink : NsColors.alert),
        suffixIcon: suffix,
        filled: true,
        fillColor: _fill,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: _edge)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: _edge, width: 2)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: NsColors.pink, width: 2)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: NsColors.alert, width: 2)),
        focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: NsColors.alert, width: 2)),
      ),
    );
  }
}
