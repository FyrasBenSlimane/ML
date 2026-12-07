import 'package:flutter/material.dart';

import 'package:neuroscan/parts/najd/tri_panel.dart';
import 'package:neuroscan/widgets/flat.dart';

/// PARTIE NAJD — Planète Azur : le banc de tri cytologie, ouvert depuis le menu des planètes.
class TriScreen extends StatelessWidget {
  const TriScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kPage,
        appBar: AppBar(backgroundColor: kPrune, foregroundColor: Colors.white, title: const Text('Planète Azur · Tri cytologie')),
        body: SafeArea(child: LayoutBuilder(builder: (_, box) => TriPanel(wide: box.maxWidth > 1000))),
      );
}
