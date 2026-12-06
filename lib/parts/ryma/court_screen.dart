import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/fx3d.dart' show celebrate;

import 'ryma_i18n.dart';
import 'ryma_widgets.dart';

/// RYMA'S PART — « Le Tribunal du Jardin »: the paper we replicated is on trial in the gazebo.
/// Eight charges, each checked against the paper's own tables and re-run in code
/// (ml/ryma/Fulla_ryma_paper_trial.ipynb); the verdict stamps them one by one.
class CourtScreen extends StatefulWidget {
  const CourtScreen({super.key});

  @override
  State<CourtScreen> createState() => _CourtScreenState();
}

class _CourtScreenState extends State<CourtScreen> {
  int _stamped = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _verdict() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 450), (t) {
      setState(() => _stamped++);
      if (_stamped >= 8) {
        t.cancel();
        celebrate(context);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return PinkyPage(
      titleKey: 'spotCourt',
      maxWidth: 820,
      builder: (context) => Column(children: [
        RichaSays(text: context.tr('courtQuinze'), voice: 'courtQuinze'),
        SoftCard(
          tint: const Color(0xFFFFF4FA),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('⚖️ ${context.tr('accused')}', style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.sub)),
            const SizedBox(height: 6),
            Text(context.tr('claim'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: NsColors.ink)),
            const SizedBox(height: 6),
            Text(context.tr('claimB'), style: const TextStyle(color: NsColors.ink, height: 1.4)),
          ]),
        ),
        for (var i = 1; i <= 8; i++) _Charge(n: i, stamped: _stamped >= i, plausible: i == 7),
        if (_stamped == 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _prune, shape: const StadiumBorder(), padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16)),
              onPressed: _verdict,
              child: Text(context.tr('giveVerdict'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
          ),
        AnimatedOpacity(
          opacity: _stamped >= 8 ? 1 : 0,
          duration: const Duration(milliseconds: 600),
          child: SoftCard(
            tint: const Color(0xFFEFFAF4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SectionTitle('🌸 ${context.tr('instead')}'),
              Text(context.tr('insteadB'), style: const TextStyle(fontSize: 15, height: 1.45, color: NsColors.ink)),
            ]),
          ),
        ),
      ]),
    );
  }
}

const _prune = Color(0xFF3B1E4A);

class _Charge extends StatelessWidget {
  const _Charge({required this.n, required this.stamped, required this.plausible});
  final int n;
  final bool stamped, plausible;

  @override
  Widget build(BuildContext context) {
    final stampColor = plausible ? const Color(0xFF8A5BC9) : const Color(0xFFD9407A);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Stack(clipBehavior: Clip.none, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFFE3EF)),
            child: Text('$n', style: const TextStyle(fontWeight: FontWeight.w900, color: NsColors.pink)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 96),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.tr('ch${n}t'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900, color: NsColors.ink)),
                const SizedBox(height: 4),
                Text(context.tr('ch${n}e'), style: const TextStyle(fontSize: 14, height: 1.4, color: NsColors.ink)),
              ]),
            ),
          ),
        ]),
        PositionedDirectional(
          end: 0,
          top: 4,
          child: AnimatedScale(
            scale: stamped ? 1 : 2.4,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutBack,
            child: AnimatedOpacity(
              opacity: stamped ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: Transform.rotate(
                angle: -math.pi / 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(border: Border.all(color: stampColor, width: 2.5), borderRadius: BorderRadius.circular(8)),
                  child: Text(context.tr(plausible ? 'plausible' : 'proven'),
                      style: TextStyle(color: stampColor, fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 13)),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
