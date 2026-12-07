import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../widgets/space.dart';
import '../session.dart';
import 'package:neuroscan/parts/emna/intro_screen.dart';
import '../store.dart';
import '../widgets/uid_badge.dart';
import 'soin_screen.dart';
import '../widgets/fx3d.dart';
import 'package:neuroscan/parts/faycal/famille_screen.dart';
import 'package:neuroscan/parts/fyras/equilibre_screen.dart';
import 'package:neuroscan/parts/najd/tri_screen.dart';
import 'package:neuroscan/parts/ryma/pinky_floating_planet.dart';
import 'package:neuroscan/parts/ryma/pinky_home.dart';
import 'package:neuroscan/theme.dart';

/// Espace patiente : 6 planètes de même taille, une par membre du groupe (Emna, Fatma, Fayçal, Ryma, Naj, Fyras).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 800),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.6, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: child),
      ),
    ));
  }

  /// Boîte aux lettres : les messages envoyés par le médecin depuis la Caravane.
  void _openMessages(BuildContext context, PatientRecord me) {
    FullaStore.instance.markMessagesSeen(me.uid);
    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ClayCard(
            radius: 28,
            padding: const EdgeInsets.all(22),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                Icon(Icons.mail_rounded, color: NsColors.pink),
                SizedBox(width: 8),
                Text('Messages de ton médecin', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: NsColors.ink)),
              ]),
              const SizedBox(height: 14),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(children: [
                    for (final m in me.messages.reversed)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: const Color(0xFFFFF0F6), borderRadius: BorderRadius.circular(18)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(m.text, style: const TextStyle(fontSize: 15, height: 1.35, color: NsColors.ink)),
                          const SizedBox(height: 6),
                          Text(m.date, style: const TextStyle(fontSize: 11, color: NsColors.sub)),
                        ]),
                      ),
                  ]),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Fermer')),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SpaceBackground(
        child: SafeArea(
          child: ListenableBuilder(listenable: FullaStore.instance, builder: (context, _) => LayoutBuilder(builder: (context, box) {
            final me = FullaStore.instance.current;
            final unseen = me?.carePlan != null && !me!.carePlan!.seenByPatient;
            final wide = box.maxWidth > 760;
            // 6 planètes de même taille : une par membre du groupe
            // ordinateur : 2 rangées de planètes doivent tenir sous l'en-tête (et ses bandeaux) sans couper le haut
            final banners = (me != null && me.messages.isNotEmpty) || unseen ? 70.0 : 0.0;
            final size = wide
                ? math.min((box.maxWidth / 6.2).clamp(130.0, 210.0), ((box.maxHeight - 230 - banners) / 2.5).clamp(110.0, 210.0))
                : (box.maxWidth / 2.8).clamp(110.0, 170.0);
            final planets = [
              FloatingPlanet(
                image: 'assets/images/planet.png', size: size, glow: const Color(0xFFFF5FA2), spinSeconds: 18, floatPhase: 0,
                label: 'Planète Pétale', sublabel: 'Emna · mon formulaire',
                badge: (me?.unreadMessages ?? 0) > 0 ? '${me!.unreadMessages}' : null,
                onTap: () => _open(context, const IntroScreen()),
              ),
              FloatingPlanet(
                image: 'assets/images/planet_lilas.png', size: size, glow: const Color(0xFFB07CFF), spinSeconds: 26, floatPhase: 2,
                label: 'Planète Soin', sublabel: 'Fatma · mes questions, mon plan',
                badge: unseen ? '1' : null,
                onTap: () => _open(context, const SoinScreen()),
              ),
              FloatingPlanet(
                image: 'assets/images/planet_jardin.png', size: size, glow: const Color(0xFFD08BF0), spinSeconds: 28, floatPhase: 4,
                label: 'Planète Racines', sublabel: 'Fayçal · ma famille',
                onTap: () => _open(context, const FamilleScreen()),
              ),
              PinkyFloatingPlanet(size: size, floatPhase: 1, onTap: () => _open(context, const PinkyPromise())), // partie de Ryma : sa planète animée
              FloatingPlanet(
                image: 'assets/images/planet_bleue.png', size: size, glow: const Color(0xFF7FA6F0), spinSeconds: 34, floatPhase: 3,
                label: 'Planète Azur', sublabel: 'Najd · tri cytologie',
                onTap: () => _open(context, const TriScreen()),
              ),
              FloatingPlanet(
                image: 'assets/images/planet_menthe.png', size: size, glow: const Color(0xFF7FD6B0), spinSeconds: 30, floatPhase: 5,
                label: 'Planète Menthe', sublabel: 'Fyras · mon équilibre',
                onTap: () => _open(context, const EquilibreScreen()),
              ),
            ];
            return Column(children: [
              const SizedBox(height: 16),
              Stack(alignment: Alignment.center, children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Image.asset('assets/images/logo.png', width: 64),
                  const SizedBox(width: 8),
                  Text('Fulla', style: brandTitle(size: 40, color: const Color(0xFFFFB3D4), shadows: const [Shadow(color: Color(0xAAE2457F), blurRadius: 18), Shadow(color: Color(0xFF5A1E4A), offset: Offset(0, 3))])),
                ]),
                Positioned(
                  right: 12,
                  child: Pill3D(
                    height: 44,
                    color: const Color(0xFFBE4682),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    onTap: () => switchSession(context),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.swap_horiz_rounded, size: 20),
                      if (wide) ...[const SizedBox(width: 6), const Text('Changer de session')],
                    ]),
                  ),
                ),
              ]),
              // bonjour avec son prénom, quand on le connaît
              Text(me != null && me.firstName.isNotEmpty ? 'Bonjour ${me.firstName} 🌸  Choisis ta planète' : 'Choisis ta planète',
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: Color(0xFFF3DCEB))),
              // serveur éteint : on le dit clairement, rien n'est perdu
              if (FullaStore.instance.offlineDemo || !FullaStore.instance.online)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: NsColors.doubt.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(16)),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.cloud_off_rounded, color: Colors.white, size: 16),
                      SizedBox(width: 6),
                      Flexible(
                        child: Text('Hors ligne · tes réponses partiront dès le retour du réseau',
                            style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                    ]),
                  ),
                ),
              if (FullaStore.instance.currentUid != null)
                Padding(padding: const EdgeInsets.only(top: 8), child: UidBadge(uid: FullaStore.instance.currentUid!)),
              // message et plan de soin côte à côte : les 6 planètes gardent leur place
              Wrap(alignment: WrapAlignment.center, spacing: 12, children: [
              if (me != null && me.messages.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: GestureDetector(
                    onTap: () => _openMessages(context, me),
                    child: ClayCard(
                      radius: 26,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      shadow: Colors.black,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(me.unreadMessages > 0 ? Icons.mark_email_unread_rounded : Icons.mail_rounded, color: NsColors.pink, size: 30),
                        const SizedBox(width: 10),
                        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          Text(me.unreadMessages > 0 ? 'Nouveau message de ton médecin' : 'Messages de ton médecin',
                              style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
                          const Text('touche pour le lire', style: TextStyle(fontSize: 12, color: NsColors.sub)),
                        ]),
                        if (me.unreadMessages > 0) ...[
                          const SizedBox(width: 10),
                          CircleAvatar(radius: 11, backgroundColor: NsColors.pink, child: Text('${me.unreadMessages}', style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w800))),
                        ],
                      ]),
                    ),
                  ),
                ),
              if (unseen)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: GestureDetector(
                    onTap: () => _open(context, const SoinScreen()),
                    child: const ClayCard(
                      radius: 26,
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      shadow: Colors.black,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Flower3D(size: 36),
                        SizedBox(width: 10),
                        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          Text('Ton plan de soin est prêt', style: TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
                          Text('ton médecin t’attend pour en parler', style: TextStyle(fontSize: 12, color: NsColors.sub)),
                        ]),
                      ]),
                    ),
                  ),
                ),
              ]),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: wide ? 28 : 12,
                      runSpacing: wide ? 10 : 16,
                      children: [
                        for (var i = 0; i < planets.length; i++)
                          Padding(
                            // petite vague : une planète sur deux plus basse
                            padding: EdgeInsets.only(top: i.isOdd ? 40 : 0),
                            child: Reveal(
                              delay: 150 + 120 * i,
                              // téléphone : 2 colonnes régulières, les longues légendes passent sur deux lignes
                              child: wide ? planets[i] : SizedBox(width: (box.maxWidth - 36) / 2, child: Center(child: planets[i])),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ]);
          })),
        ),
      ),
    );
  }
}
