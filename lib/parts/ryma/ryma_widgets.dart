import 'package:flutter/material.dart';

import 'richa.dart';
import 'richa_voice.dart';
import 'ryma_i18n.dart';
import 'ryma_music.dart';
import 'ryma_ui.dart';

/// RYMA'S PART — shared pieces of the Pinky Promise pages (patient side), built on the design system (ryma_ui.dart):
/// the page frame, its top bar, buttons, cards, Richa's little speech and the soft page transition.

/// A patient page: drifting pastel background, top bar, scrollable centred column.
/// [embedded] = shown inside a tab of the home (no back button, a large title instead).
class PinkyPage extends StatelessWidget {
  const PinkyPage({super.key, required this.titleKey, required this.builder, this.maxWidth = 680, this.embedded = false, this.trailing});
  final String titleKey;
  final WidgetBuilder builder;
  final double maxWidth;
  final bool embedded;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final body = RymaLocalized(
      builder: (context) => Column(children: [
        PinkyTopBar(title: context.tr(titleKey), back: !embedded, trailing: trailing),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16, 4, 16, embedded ? 120 : 40),
            child: Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: Builder(builder: builder))),
          ),
        ),
      ]),
    );
    if (embedded) return SafeArea(bottom: false, child: body);
    return Scaffold(backgroundColor: Colors.transparent, body: RymaBackground(child: SafeArea(child: body)));
  }
}

/// [back] · title · (trailing) · music · language.
class PinkyTopBar extends StatelessWidget {
  const PinkyTopBar({super.key, required this.title, this.back = true, this.trailing});
  final String title;
  final bool back;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(back ? 10 : 20, 10, 12, 6),
      child: Row(children: [
        if (back) ...[
          GlassButton(
            tooltip: context.tr('back'),
            icon: Directionality.of(context) == TextDirection.rtl ? Icons.arrow_forward_ios_rounded : Icons.arrow_back_ios_new_rounded,
            onTap: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: back ? RymaText.title : RymaText.display),
          ),
        ),
        if (trailing != null) ...[trailing!, const SizedBox(width: 8)],
        if (RymaMusic.supported) ...[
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
        ],
        const LangButton(),
      ]),
    );
  }
}

/// A round frosted icon button.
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
        excludeSemantics: true,
        child: Material(
          color: Colors.white.withValues(alpha: 0.8),
          shape: CircleBorder(side: BorderSide(color: glow ? RymaColors.rose.withValues(alpha: 0.5) : Colors.white)),
          shadowColor: RymaColors.rose.withValues(alpha: 0.3),
          elevation: glow ? 6 : 1.5,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox.square(dimension: 42, child: Icon(icon, size: 19, color: glow ? RymaColors.rose : RymaColors.ink)),
          ),
        ),
      ),
    );
  }
}

/// The language as a compact globe button with a menu (FR · EN · عربي).
class LangButton extends StatelessWidget {
  const LangButton({super.key});

  static const _labels = {RymaLang.fr: 'Français', RymaLang.en: 'English', RymaLang.ar: 'العربية'};
  static const _short = {RymaLang.fr: 'FR', RymaLang.en: 'EN', RymaLang.ar: 'ع'};

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<RymaLang>(
      valueListenable: rymaLang,
      builder: (context, lang, _) => PopupMenuButton<RymaLang>(
        tooltip: context.tr('language'),
        initialValue: lang,
        onSelected: (l) => rymaLang.value = l,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        itemBuilder: (_) => [
          for (final l in RymaLang.values)
            PopupMenuItem(value: l, child: Row(children: [Text(_labels[l]!), if (l == lang) ...[const Spacer(), const Icon(Icons.check_rounded, size: 18, color: RymaColors.rose)]])),
        ],
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(21),
            border: Border.all(color: Colors.white),
            boxShadow: [BoxShadow(color: RymaColors.rose.withValues(alpha: 0.12), blurRadius: 6, offset: const Offset(0, 2))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.language_rounded, size: 18, color: RymaColors.ink),
            const SizedBox(width: 6),
            Text(_short[lang]!, style: const TextStyle(fontWeight: FontWeight.w800, color: RymaColors.ink)),
          ]),
        ),
      ),
    );
  }
}

/// A soft card (kept for the older pages; same look as GlassCard).
class SoftCard extends StatelessWidget {
  const SoftCard({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.tint = Colors.white});
  final Widget child;
  final EdgeInsets padding;
  final Color tint;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: double.infinity, child: GlassCard(padding: padding, color: tint == Colors.white ? null : tint.withValues(alpha: 0.9), child: child));
}

/// Richa with a little speech bubble beside her. With [voice] (a RichaVoice line), she says it once when the bubble
/// appears and again when she is tapped; her mouth moves while she talks.
class RichaSays extends StatefulWidget {
  const RichaSays({super.key, required this.text, this.size = 92, this.voice});
  final String text;
  final double size;
  final String? voice;

  @override
  State<RichaSays> createState() => _RichaSaysState();
}

class _RichaSaysState extends State<RichaSays> {
  @override
  void initState() {
    super.initState();
    _say();
  }

  @override
  void didUpdateWidget(RichaSays old) {
    super.didUpdateWidget(old);
    if (old.voice != widget.voice) _say(); // a new line (e.g. every gate now open)
  }

  @override
  void dispose() {
    if (widget.voice != null && RichaVoice.speaking.value == widget.voice) RichaVoice.stop();
    super.dispose();
  }

  void _say() {
    final v = widget.voice;
    if (v != null) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? RichaVoice.say(v) : null);
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.text, size = widget.size;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        GestureDetector(
          onTap: widget.voice == null ? null : () => RichaVoice.say(widget.voice!),
          child: ValueListenableBuilder<String?>(
            valueListenable: RichaVoice.speaking,
            builder: (context, line, _) => Richa(size: size, talking: line != null && line == widget.voice),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              borderRadius: const BorderRadiusDirectional.only(
                topStart: Radius.circular(6), topEnd: Radius.circular(20), bottomEnd: Radius.circular(20), bottomStart: Radius.circular(20),
              ).resolve(Directionality.of(context)),
              boxShadow: [BoxShadow(color: const Color(0xFF8A4FB0).withValues(alpha: 0.08), blurRadius: 20, offset: const Offset(0, 8))],
            ),
            child: Text(text, style: RymaText.body.copyWith(fontWeight: FontWeight.w600)),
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
        child: Semantics(header: true, child: Text(text, style: RymaText.headline)),
      );
}

/// A soft fade-and-rise route between the pages.
Route<void> softRoute(Widget page) => PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 380),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (_, a, _, child) {
        final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: c,
          child: SlideTransition(position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(c), child: child),
        );
      },
    );
