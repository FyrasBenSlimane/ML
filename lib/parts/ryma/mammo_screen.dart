import 'package:flutter/material.dart';

import 'package:neuroscan/theme.dart';

import 'mass_glyph.dart';
import 'ryma_i18n.dart';
import 'ryma_widgets.dart';

/// RYMA'S PART — « Comprendre ma mammographie »: seven gentle illustrated cards, so the result is not a
/// scary mystery (what a mass is, its shape, its margin, its density, BI-RADS, the biopsy, the 3 colours).
class MammoScreen extends StatefulWidget {
  const MammoScreen({super.key});

  @override
  State<MammoScreen> createState() => _MammoScreenState();
}

class _MammoScreenState extends State<MammoScreen> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  static const _cards = 7;

  Widget _illustration(int i) => switch (i) {
        0 => const _Film(),
        1 => _Row([for (var s = 1; s <= 4; s++) (MassGlyph(shape: s, margin: 1, size: 64), 'shape$s')]),
        2 => _Row([for (var m = 1; m <= 5; m++) (MassGlyph(shape: 1, margin: m, size: 58), 'margin$m')]),
        3 => _Row([
            for (var d = 1; d <= 4; d++)
              (MassGlyph(shape: 2, margin: 1, size: 64, color: const Color(0xFFE2457F).withValues(alpha: [0.95, 0.7, 0.45, 0.2][d - 1])), 'density$d')
          ]),
        4 => const _Birads(),
        5 => const Center(child: Text('🧪🌸', style: TextStyle(fontSize: 64))),
        _ => const _Lights(),
      };

  void _go(int d) => _pages.animateToPage((_page + d).clamp(0, _cards - 1), duration: const Duration(milliseconds: 400), curve: Curves.easeOut);

  @override
  Widget build(BuildContext context) {
    return PinkyPage(
      titleKey: 'spotMammo',
      builder: (context) => Column(children: [
        SizedBox(
          height: 440,
          child: PageView.builder(
            controller: _pages,
            itemCount: _cards,
            onPageChanged: (p) => setState(() => _page = p),
            itemBuilder: (context, i) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: SoftCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(height: 180, width: double.infinity, child: _illustration(i)),
                  const SizedBox(height: 14),
                  Text(context.tr('c${i + 1}t'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: NsColors.ink)),
                  const SizedBox(height: 8),
                  Text(context.tr('c${i + 1}b'), style: const TextStyle(fontSize: 15.5, height: 1.45, color: NsColors.ink)),
                ]),
              ),
            ),
          ),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(onPressed: _page > 0 ? () => _go(-1) : null, icon: const Icon(Icons.chevron_left_rounded), color: NsColors.pink),
          for (var i = 0; i < _cards; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == _page ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(color: i == _page ? NsColors.pink : const Color(0xFFFFC4DC), borderRadius: BorderRadius.circular(8)),
            ),
          IconButton(onPressed: _page < _cards - 1 ? () => _go(1) : null, icon: const Icon(Icons.chevron_right_rounded), color: NsColors.pink),
        ]),
        Text('↔ ${context.tr('swipe')}', style: const TextStyle(color: NsColors.sub, fontSize: 12)),
      ]),
    );
  }
}

/// Glyphs with their localized names underneath.
class _Row extends StatelessWidget {
  const _Row(this.items);
  final List<(Widget, String)> items;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Wrap(spacing: 10, runSpacing: 8, alignment: WrapAlignment.center, children: [
        for (final (glyph, key) in items)
          Column(mainAxisSize: MainAxisSize.min, children: [
            glyph,
            const SizedBox(height: 4),
            Text(context.tr(key), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: NsColors.ink)),
          ]),
      ]),
    );
  }
}

/// A pastel "film" with one soft glowing mass.
class _Film extends StatelessWidget {
  const _Film();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 230,
        height: 170,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const RadialGradient(center: Alignment(-0.2, -0.1), radius: 1.0, colors: [Color(0xFFFFF4FA), Color(0xFFE9D9F7), Color(0xFFCDB8E8)]),
          border: Border.all(color: Colors.white, width: 3),
        ),
        child: const Stack(children: [
          Positioned(left: 120, top: 60, child: MassGlyph(shape: 2, margin: 1, size: 54, background: false)),
          Positioned(left: 20, top: 16, child: Text('✨', style: TextStyle(fontSize: 18))),
        ]),
      ),
    );
  }
}

class _Birads extends StatelessWidget {
  const _Birads();

  @override
  Widget build(BuildContext context) {
    const colors = [Color(0xFF8FD3B6), Color(0xFFA8E6CF), Color(0xFFFFD6A8), Color(0xFFFFB0A0), Color(0xFFF08AB8)];
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          for (var k = 1; k <= 5; k++)
            Container(
              width: 50,
              height: 50,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors[k - 1],
                border: Border.all(color: k == 4 ? NsColors.ink : Colors.white, width: k == 4 ? 3 : 2),
              ),
              child: Text('$k', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)),
            ),
        ]),
        const SizedBox(height: 8),
        const Text('4 → ? 🌫️', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: NsColors.ink)),
      ]),
    );
  }
}

class _Lights extends StatelessWidget {
  const _Lights();

  @override
  Widget build(BuildContext context) {
    const lights = [(Color(0xFF2F966E), 'zGreen'), (Color(0xFFDE8028), 'zOrange'), (Color(0xFFD9407A), 'zRed')];
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final (c, k) in lights)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(shape: BoxShape.circle, color: c, boxShadow: [BoxShadow(color: c.withValues(alpha: 0.5), blurRadius: 14)]),
              ),
              const SizedBox(width: 10),
              Text(context.tr(k), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: NsColors.ink)),
            ]),
          ),
      ]),
    );
  }
}
