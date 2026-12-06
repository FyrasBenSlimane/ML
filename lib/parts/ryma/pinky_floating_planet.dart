import 'dart:math';

import 'package:flutter/material.dart';

import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/fx3d.dart' show darken;

import 'pinky_planet.dart';
import 'ryma_i18n.dart';

/// RYMA'S PART — her own animated planet among Fulla's six (home_screen.dart), in the same style as the team's
/// FloatingPlanet: it floats, grows under the finger, glows, and carries the white label pill underneath.
/// The planet body fills the same square as the others; its ribbons, butterflies and glitter spill around it.
class PinkyFloatingPlanet extends StatefulWidget {
  const PinkyFloatingPlanet({super.key, required this.size, this.floatPhase = 0, this.onTap});
  final double size;
  final double floatPhase;
  final VoidCallback? onTap;

  @override
  State<PinkyFloatingPlanet> createState() => _PinkyFloatingPlanetState();
}

class _PinkyFloatingPlanetState extends State<PinkyFloatingPlanet> with SingleTickerProviderStateMixin {
  static const _glow = Color(0xFFFF8FC7);
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  bool _hover = false, _down = false;

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return RymaLocalized(
      builder: (context) => Semantics(
        button: true,
        label: context.tr('planet'),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            onTapDown: (_) => setState(() => _down = true),
            onTapCancel: () => setState(() => _down = false),
            onTapUp: (_) {
              setState(() => _down = false);
              widget.onTap?.call();
            },
            child: AnimatedBuilder(
              animation: _float,
              builder: (context, child) =>
                  Transform.translate(offset: Offset(0, sin(_float.value * 2 * pi + widget.floatPhase) * 10), child: child),
              child: AnimatedScale(
                scale: _down ? 0.92 : (_hover ? 1.1 : 1.0),
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: s,
                    height: s,
                    decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                      BoxShadow(color: _glow.withValues(alpha: _hover ? 0.85 : 0.55), blurRadius: _hover ? 70 : 45, spreadRadius: _hover ? 10 : 4),
                    ]),
                    // the painted planet fills ~60 % of its square: 1.5 × → the body matches the other planets
                    child: OverflowBox(maxWidth: s * 1.5, maxHeight: s * 1.5, child: PinkyPlanet(size: s * 1.5, turnSeconds: 30)),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                          begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color.lerp(Colors.white, _glow, 0.22)!]),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: [
                        BoxShadow(color: _glow.withValues(alpha: 0.55), blurRadius: 18, offset: const Offset(0, 8)),
                        BoxShadow(color: darken(_glow, 0.3), offset: const Offset(0, 4)),
                      ],
                    ),
                    child: Column(children: [
                      Text(context.tr('planet'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: NsColors.ink)),
                      Text(context.tr('planetSub'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: NsColors.sub)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
