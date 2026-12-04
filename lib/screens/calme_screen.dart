import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/fx3d.dart';

/// Planète Calme (bleue) : respiration guidée pour apaiser l'attente d'un examen ou d'un résultat.
/// Rythme 4 s inspiration · 4 s pause · 6 s expiration (expiration plus longue = effet apaisant).
class CalmeScreen extends StatefulWidget {
  const CalmeScreen({super.key});

  @override
  State<CalmeScreen> createState() => _CalmeScreenState();
}

class _CalmeScreenState extends State<CalmeScreen> with SingleTickerProviderStateMixin {
  static const _in = 4.0, _hold = 4.0, _out = 6.0;
  static const _cycle = _in + _hold + _out;
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 14000));
  bool _running = false;
  int _cycles = 0;
  String _lastPhase = '';

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && _running) {
        setState(() => _cycles++);
        _c.forward(from: 0);
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _running = !_running);
    if (_running) {
      _c.forward(from: 0);
    } else {
      _c.stop();
    }
  }

  (String, double, double) _phase(double t) {
    final s = t * _cycle;
    if (s < _in) return ('Inspire doucement…', s / _in, _in - s);
    if (s < _in + _hold) return ('Garde l’air…', 1.0, _in + _hold - s);
    return ('Expire lentement…', 1 - (s - _in - _hold) / _out, _cycle - s);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Aurora(
        base: const [Color(0xFFE8F0FF), Color(0xFFEDE4FF)],
        blobs: const [Color(0xFFC7D8FF), Color(0xFFD9C8FF), Color(0xFFBFE3FF), Color(0xFFE6DCFF)],
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
              child: Row(children: [
                IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded, color: NsColors.ink)),
                Image.asset('assets/images/planet_bleue.png', width: 52),
                const SizedBox(width: 10),
                const Text('Planète Calme', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: NsColors.ink)),
              ]),
            ),
            Expanded(
              child: Center(
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (context, _) {
                    final (label, k, left) = _running ? _phase(_c.value) : ('Touche le cercle pour commencer', 0.0, 0.0);
                    if (_running && label != _lastPhase) {
                      _lastPhase = label;
                      HapticFeedback.lightImpact();
                    }
                    final size = 150 + 140 * Curves.easeInOut.transform(k.clamp(0.0, 1.0));
                    return Column(mainAxisSize: MainAxisSize.min, children: [
                      GestureDetector(
                        onTap: _toggle,
                        child: MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: SizedBox(
                            width: 320,
                            height: 320,
                            child: Stack(alignment: Alignment.center, children: [
                              for (var r = 0; r < 3; r++)
                                Container(
                                  width: size + 30.0 * (r + 1),
                                  height: size + 30.0 * (r + 1),
                                  decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF7FA6F0).withOpacity(0.10 - 0.025 * r)),
                                ),
                              Transform.rotate(
                                angle: _c.value * 2 * math.pi * 0.3,
                                child: Image.asset('assets/images/planet_bleue.png', width: size, height: size),
                              ),
                            ]),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(label, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: NsColors.ink)),
                      const SizedBox(height: 6),
                      Text(_running ? '${left.ceil()} s' : 'inspire 4 s · garde 4 s · expire 6 s', style: const TextStyle(fontSize: 16, color: NsColors.sub)),
                      const SizedBox(height: 22),
                      Pill3D(
                        height: 52,
                        color: const Color(0xFF6E8FD8),
                        onTap: _toggle,
                        child: Text(_running ? 'Pause' : (_cycles == 0 ? 'Commencer' : 'Reprendre')),
                      ),
                      const SizedBox(height: 14),
                      Text(_cycles == 0 ? 'Quelques respirations suffisent à apaiser le corps.' : '$_cycles respiration${_cycles > 1 ? 's' : ''} · bravo 💙',
                          style: const TextStyle(color: NsColors.sub)),
                    ]);
                  },
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
