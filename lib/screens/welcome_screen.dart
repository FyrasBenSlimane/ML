import 'dart:math';

import 'package:flutter/material.dart';

import '../widgets/effects.dart';
import '../widgets/space.dart';
import 'login_screen.dart';
import 'package:neuroscan/theme.dart';

/// Première page : « Welcome to Fulla ».
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with TickerProviderStateMixin {
  late final AnimationController _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..forward();
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();
  late final AnimationController _petals = AnimationController(vsync: this, duration: const Duration(seconds: 20))..repeat();

  @override
  void dispose() {
    _in.dispose();
    _loop.dispose();
    _petals.dispose();
    super.dispose();
  }

  Animation<double> _step(double a, double b, [Curve c = Curves.easeOutBack]) =>
      CurvedAnimation(parent: _in, curve: Interval(a, b, curve: c));

  void _go() {
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 900),
      pageBuilder: (_, __, ___) => const LoginScreen(),
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 1.15, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOut)), child: child),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SpaceBackground(
        child: Stack(children: [
          Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: PetalsPainter(_petals, opacity: 0.7)))),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                // Logo qui flotte et pulse doucement
                ScaleTransition(
                  scale: _step(0.0, 0.45),
                  child: AnimatedBuilder(
                    animation: _loop,
                    builder: (context, child) => Transform.translate(
                      offset: Offset(0, sin(_loop.value * 2 * pi) * 8),
                      child: Transform.rotate(angle: sin(_loop.value * 2 * pi) * 0.04, child: child),
                    ),
                    child: Image.asset('assets/images/logo.png', width: 260),
                  ),
                ),
                const SizedBox(height: 8),
                FadeTransition(
                  opacity: _step(0.3, 0.6, Curves.easeOut),
                  child: const Text('Welcome to', style: TextStyle(fontSize: 22, color: Color(0xFFFFC8E1), letterSpacing: 3)),
                ),
                ScaleTransition(
                  scale: _step(0.4, 0.75),
                  child: ShaderMask(
                    shaderCallback: (r) => const LinearGradient(colors: [Color(0xFFFF8CC0), Color(0xFFFFFFFF), Color(0xFFD8A8FF)]).createShader(r),
                    child: const Text('Fulla', style: TextStyle(fontSize: 72, fontWeight: FontWeight.w900, color: Colors.white, height: 1.1)),
                  ),
                ),
                const SizedBox(height: 10),
                FadeTransition(
                  opacity: _step(0.6, 0.85, Curves.easeOut),
                  child: const Text(
                    'le dépistage qui voyage jusqu’à toi',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 17, color: Color(0xFFF3DCEB)),
                  ),
                ),
                const SizedBox(height: 40),
                ScaleTransition(
                  scale: _step(0.75, 1.0),
                  child: AnimatedBuilder(
                    animation: _loop,
                    builder: (context, child) => Transform.scale(scale: 1 + 0.04 * sin(_loop.value * 2 * pi * 2), child: child),
                    child: _PinkButton(label: 'Commencer l’aventure', onTap: _go),
                  ),
                ),
                const SizedBox(height: 18),
                FadeTransition(
                  opacity: _step(0.85, 1.0, Curves.easeOut),
                  child: const Text('touche l’écran pour faire pleuvoir des cœurs', style: TextStyle(fontSize: 12, color: Color(0x99FFFFFF))),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _PinkButton extends StatelessWidget {
  const _PinkButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(40),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(40),
            gradient: const LinearGradient(colors: [Color(0xFFFF6FA8), NsColors.pink, Color(0xFFB85BE0)]),
            border: Border.all(color: Colors.white.withOpacity(0.55), width: 2),
            boxShadow: const [
              BoxShadow(color: Color(0x88FF6FA8), blurRadius: 30, spreadRadius: 2, offset: Offset(0, 10)),
              BoxShadow(color: Color(0xFF8A2F6A), offset: Offset(0, 6)),
            ],
          ),
          child: Text(label, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white, shadows: [Shadow(color: Color(0xFF8A2F6A), offset: Offset(0, 2))])),
        ),
      ),
    );
  }
}
