import 'package:flutter/material.dart';

import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/fx3d.dart' show Aurora;

import 'quinze.dart';
import 'ryma_i18n.dart';
import 'ryma_music.dart';

/// RYMA'S PART — shared pieces of the Pinky Promise pages (patient side):
/// top bar, frosted glass buttons, soft cards, Quinze's little speech, and the page frame.

/// A patient page: pastel aurora background (Fulla's shared kit), top bar, scrollable body, centred column.
class PinkyPage extends StatelessWidget {
  const PinkyPage({super.key, required this.titleKey, required this.builder, this.maxWidth = 720});
  final String titleKey;
  final WidgetBuilder builder;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Aurora(
        child: SafeArea(
          child: RymaLocalized(
            builder: (context) => Column(children: [
              PinkyTopBar(title: context.tr(titleKey)),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  child: Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: Builder(builder: builder))),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Back button · title · music · language pills.
class PinkyTopBar extends StatelessWidget {
  const PinkyTopBar({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 520;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(children: [
        GlassButton(
          tooltip: context.tr('back'),
          icon: Directionality.of(context) == TextDirection.rtl ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded,
          onTap: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: narrow
              ? const SizedBox()
              : Text(title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: NsColors.ink, shadows: [
                    Shadow(color: Colors.white, blurRadius: 12),
                  ])),
        ),
        if (RymaMusic.supported)
          ValueListenableBuilder<bool>(
            valueListenable: RymaMusic.playing,
            builder: (context, on, _) => GlassButton(
              tooltip: context.tr('music'),
              icon: on ? Icons.music_note_rounded : Icons.music_off_rounded,
              glow: on,
              onTap: RymaMusic.toggle,
            ),
          ),
        const SizedBox(width: 8),
        const LangSwitcher(dark: true),
      ]),
    );
  }
}

class GlassButton extends StatelessWidget {
  const GlassButton({super.key, required this.icon, required this.onTap, required this.tooltip, this.glow = false});
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.55),
              border: Border.all(color: Colors.white.withValues(alpha: 0.9), width: 1.5),
              boxShadow: [BoxShadow(color: const Color(0xFFFF8FC2).withValues(alpha: glow ? 0.8 : 0.3), blurRadius: glow ? 18 : 8)],
            ),
            child: Icon(icon, color: NsColors.pink),
          ),
        ),
      ),
    );
  }
}

/// A soft frosted card for the patient pages.
class SoftCard extends StatelessWidget {
  const SoftCard({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.tint = Colors.white});
  final Widget child;
  final EdgeInsets padding;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: padding,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: [BoxShadow(color: const Color(0xFFE2457F).withValues(alpha: 0.12), blurRadius: 22, offset: const Offset(0, 8))],
      ),
      child: child,
    );
  }
}

/// Quinze with a little speech bubble beside her.
class QuinzeSays extends StatelessWidget {
  const QuinzeSays({super.key, required this.text, this.size = 84});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Quinze(size: size),
        const SizedBox(width: 6),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFFFC4DC), width: 1.5),
            ),
            child: Text(text, style: const TextStyle(fontSize: 14.5, height: 1.35, color: NsColors.ink, fontWeight: FontWeight.w600)),
          ),
        ),
      ]),
    );
  }
}

/// Section title inside a card.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: NsColors.ink)),
      );
}

/// A soft fade route between the pages of the garden.
Route<void> softRoute(Widget page) => PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (_, a, _, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOut)), child: child),
      ),
    );
