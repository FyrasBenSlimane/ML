import 'package:flutter/material.dart';

import '../session.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/fx3d.dart';

/// Connexion / inscription avec choix du rôle.
/// Démo : n'importe quelle saisie est acceptée.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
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
      body: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth > 900;
        final left = _rolePicker(wide);
        final right = _form();
        if (wide) {
          return Row(children: [
            Expanded(
              flex: 11,
              child: Aurora(
                base: const [Color(0xFFFFE1EE), Color(0xFFE4D6FF)],
                blobs: const [Color(0xFFFFB8D6), Color(0xFFD3BDFF), Color(0xFFFFD3E6), Color(0xFFC9D8FF)],
                child: SafeArea(child: Center(child: SingleChildScrollView(child: left))),
              ),
            ),
            Expanded(
              flex: 9,
              child: Aurora(
                base: const [Color(0xFFFFF6FA), Color(0xFFF3E6FB)],
                child: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(40), child: Reveal(delay: 150, child: ClayCard(padding: const EdgeInsets.all(32), radius: 34, lift: false, child: right))))),
              ),
            ),
          ]);
        }
        return Aurora(
          base: const [Color(0xFFFFE1EE), Color(0xFFE4D6FF)],
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                left,
                const SizedBox(height: 16),
                ClayCard(padding: const EdgeInsets.all(22), radius: 28, child: right),
              ]),
            ),
          ),
        );
      }),
    );
  }

  Widget _rolePicker(bool wide) {
    return Padding(
      padding: EdgeInsets.all(wide ? 40 : 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Image.asset('assets/images/logo.png', width: 54),
            const SizedBox(width: 10),
            const Text('Fulla', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: NsColors.pink)),
          ]),
          const SizedBox(height: 22),
          const Text('Bienvenue 🌸', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: NsColors.ink, height: 1.1)),
          const SizedBox(height: 6),
          const Text('Le dépistage du cancer du sein, au plus près des femmes.\nChoisis ton espace :',
              style: TextStyle(fontSize: 15, color: NsColors.sub, height: 1.4)),
          const SizedBox(height: 22),
          for (var i = 0; i < _roles.length; i++)
            Reveal(
              delay: 80 * i,
              child: _RoleCard(
                title: _roles[i].$2,
                sub: _roles[i].$3,
                icon: _roles[i].$4,
                color: _roles[i].$5,
                selected: _role == _roles[i].$1,
                onTap: () => setState(() {
                  _role = _roles[i].$1;
                  _codeSent = false;
                }),
              ),
            ),
        ]),
      ),
    );
  }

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
        const SizedBox(height: 24),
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
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              backgroundColor: NsColors.ink,
              content: Text('🔊 Les explications seront lues à voix haute (bientôt).'),
            )),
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
          _field('Mot de passe', Icons.lock_rounded, obscure: true, controller: _pass),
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

  Widget _field(String hint, IconData icon, {bool obscure = false, TextInputType? keyboard, TextEditingController? controller}) => TextField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboard,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: Icon(icon, color: NsColors.pink),
          filled: true,
          fillColor: const Color(0xFFFFFBFD),
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: Color(0xFFF3D2E3))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: Color(0xFFF3D2E3), width: 2)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: NsColors.pink, width: 2)),
        ),
      );
}

/// Carte de rôle : tuile 3D colorée avec une icône, titre, sous-titre, coche quand elle est choisie.
class _RoleCard extends StatefulWidget {
  const _RoleCard({required this.title, required this.sub, required this.icon, required this.color, required this.selected, required this.onTap});
  final String title, sub;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_RoleCard> createState() => _RoleCardState();
}

class _RoleCardState extends State<_RoleCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.color;
    final on = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.fromLTRB(14, 14, 18, 14),
          transform: Matrix4.translationValues(on ? 8 : (_hover ? 4 : 0), 0, 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: on ? [Colors.white, lighten(c, 0.82)] : [Colors.white.withOpacity(0.85), Colors.white.withOpacity(0.6)],
            ),
            border: Border.all(color: on ? c : Colors.white, width: 2),
            boxShadow: [
              BoxShadow(color: c.withOpacity(on ? 0.35 : (_hover ? 0.22 : 0.12)), blurRadius: on ? 26 : 16, offset: const Offset(0, 10)),
            ],
          ),
          child: Row(children: [
            // tuile 3D
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [lighten(c, 0.3), darken(c, 0.12)]),
                boxShadow: [
                  BoxShadow(color: c.withOpacity(0.45), blurRadius: 12, offset: const Offset(0, 6)),
                  BoxShadow(color: darken(c, 0.3), offset: const Offset(0, 3)),
                ],
              ),
              child: Stack(alignment: Alignment.center, children: [
                Positioned(
                  top: 6,
                  left: 8,
                  right: 8,
                  child: Container(height: 16, decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: Colors.white.withOpacity(0.28))),
                ),
                Icon(widget.icon, color: Colors.white, size: 32),
              ]),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: NsColors.ink)),
                const SizedBox(height: 2),
                Text(widget.sub, style: const TextStyle(fontSize: 13, color: NsColors.sub)),
              ]),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? c : Colors.transparent,
                border: Border.all(color: on ? c : const Color(0xFFD9C8E4), width: 2),
              ),
              child: on ? const Icon(Icons.check_rounded, color: Colors.white, size: 18) : null,
            ),
          ]),
        ),
      ),
    );
  }
}
