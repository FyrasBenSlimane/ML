import 'package:flutter/material.dart';

import '../theme.dart';
import 'fx3d.dart';

/// Badge réutilisable : « Mon code : FUL-XXXX ».
class UidBadge extends StatelessWidget {
  const UidBadge({super.key, required this.uid, this.dark = true});
  final String uid;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final row = Row(mainAxisSize: MainAxisSize.min, children: [
      Orb(color: NsColors.pink, size: 18),
      const SizedBox(width: 8),
      Text('Mon code : $uid', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1, color: dark ? Colors.white : NsColors.pink)),
    ]);
    if (dark) return GlassPanel(radius: 22, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), child: row);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color(0xFFFFE6F1)]),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [BoxShadow(color: Color(0x33E2457F), blurRadius: 12, offset: Offset(0, 5))],
      ),
      child: row,
    );
  }
}
