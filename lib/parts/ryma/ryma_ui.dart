import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:neuroscan/theme.dart';

import 'ryma_fx.dart';

/// RYMA'S PART — the Pinky Promise design system (patient side, "soft modern"): colour tokens, type scale and the
/// building blocks every page is made of. Pastel and magical, but calm: one accent gradient, generous spacing,
/// frosted surfaces, real icons, motion that respects "reduce motion".
abstract final class RymaColors {
  // day (pearly pastel) / night ("night garden": deep plum and indigo, glowing colours) — FullaTheme decides
  static bool get _n => FullaTheme.dark;
  static Color get ink => _n ? const Color(0xFFF6EEFB) : const Color(0xFF2B1B36);
  static Color get sub => _n ? const Color(0xFFBFAFD0) : const Color(0xFF7B6A88);
  static Color get faint => _n ? const Color(0xFF7D6C90) : const Color(0xFFB3A6BD);
  static Color get line => _n ? const Color(0xFF3A2C4D) : const Color(0xFFF0E6F2);
  static Color get surface => _n ? const Color(0xFF231A33) : const Color(0xFFFFFFFF);
  static Color get rose => _n ? const Color(0xFFFF7DB8) : const Color(0xFFEC5F9F);
  static Color get roseSoft => _n ? const Color(0xFF41233F) : const Color(0xFFFFE6F1);
  static Color get lilac => _n ? const Color(0xFFB7A2FF) : const Color(0xFF9B7FF0);
  static Color get lilacSoft => _n ? const Color(0xFF2E2652) : const Color(0xFFEFEAFF);
  static Color get sky => _n ? const Color(0xFF82CFF7) : const Color(0xFF5DB8EC);
  static Color get skySoft => _n ? const Color(0xFF1C3247) : const Color(0xFFE5F4FD);
  static Color get mint => _n ? const Color(0xFF63D6AB) : const Color(0xFF3FB98E);
  static Color get mintSoft => _n ? const Color(0xFF1B3A33) : const Color(0xFFE2F6EE);
  static Color get peach => _n ? const Color(0xFFFFB38A) : const Color(0xFFFF9F6B);
  static Color get peachSoft => _n ? const Color(0xFF3E2A26) : const Color(0xFFFFEEE3);
  static Color get gold => _n ? const Color(0xFFFFCF66) : const Color(0xFFF5B83D);
  static const accent = LinearGradient(colors: [Color(0xFFF472B6), Color(0xFFA78BFA)], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static const flame = LinearGradient(colors: [Color(0xFFFFB45E), Color(0xFFFF5E9C)], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static LinearGradient get hero => _n
      ? const LinearGradient(
          colors: [Color(0xFF3A1F4E), Color(0xFF2A2258), Color(0xFF16304A)], stops: [0, 0.55, 1], begin: Alignment.topLeft, end: Alignment.bottomRight)
      : const LinearGradient(
          colors: [Color(0xFFFFD9EA), Color(0xFFE9E0FF), Color(0xFFD9EEFF)], stops: [0, 0.55, 1], begin: Alignment.topLeft, end: Alignment.bottomRight);

  /// Card surface (frosted), its edge and its shadow.
  static Color get card => _n ? const Color(0xFF231A33).withValues(alpha: 0.86) : Colors.white.withValues(alpha: 0.88);
  static Color get cardEdge => _n ? Colors.white.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.9);
  static Color get shadow => _n ? Colors.black.withValues(alpha: 0.35) : const Color(0xFF8A4FB0).withValues(alpha: 0.08);

  /// Frosted controls (tab bar, round buttons, pills) and their edge.
  static Color get glass => _n ? const Color(0xFF2C2142).withValues(alpha: 0.88) : Colors.white.withValues(alpha: 0.8);
  static Color get glassEdge => _n ? Colors.white.withValues(alpha: 0.1) : Colors.white;
}

abstract final class RymaText {
  static TextStyle get display => TextStyle(fontSize: 28, height: 1.15, fontWeight: FontWeight.w800, letterSpacing: -0.6, color: RymaColors.ink);
  static TextStyle get title => TextStyle(fontSize: 20, height: 1.25, fontWeight: FontWeight.w800, letterSpacing: -0.3, color: RymaColors.ink);
  static TextStyle get headline => TextStyle(fontSize: 16.5, height: 1.3, fontWeight: FontWeight.w700, letterSpacing: -0.1, color: RymaColors.ink);
  static TextStyle get body => TextStyle(fontSize: 15, height: 1.45, fontWeight: FontWeight.w500, color: RymaColors.ink);
  static TextStyle get caption => TextStyle(fontSize: 12.5, height: 1.35, fontWeight: FontWeight.w600, color: RymaColors.sub);
  static TextStyle get overline => TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: RymaColors.sub);
}

/// The page background: a pearly gradient with three soft colour blobs that drift very slowly, and a few sparkles.
class RymaBackground extends StatefulWidget {
  const RymaBackground({super.key, required this.child});
  final Widget child;

  @override
  State<RymaBackground> createState() => _RymaBackgroundState();
}

class _RymaBackgroundState extends State<RymaBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(minutes: 10));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    still ? _clock.stop() : (_clock.isAnimating ? null : _clock.repeat());
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FullaDarkScope(
      child: Stack(children: [
        Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _BlobPainter(_clock, FullaTheme.dark)))),
        widget.child,
      ]),
    );
  }
}

class _BlobPainter extends CustomPainter {
  _BlobPainter(this.clock, this.night) : super(repaint: clock);
  final Animation<double> clock;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value * 600;
    // day: pearly pastel · night: a deep plum sky with glowing colour clouds and more stars
    final sky = night ? [hexColor(0x1A1029), hexColor(0x1B1636), hexColor(0x0F1A2C)] : [hexColor(0xFFF7FB), hexColor(0xF7F2FF), hexColor(0xF0F8FF)];
    canvas.drawRect(Offset.zero & size, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(size.width, size.height), sky, const [0, 0.5, 1]));
    final r = math.max(size.width, size.height) * 0.45;
    final blobs = night
        ? [(0.1, 0.05, 0x6B2A63, 0.0), (0.95, 0.3, 0x3B2C86, 2.0), (0.3, 0.95, 0x17486E, 4.0)]
        : [(0.1, 0.05, 0xFFC9E2, 0.0), (0.95, 0.3, 0xDCD0FF, 2.0), (0.3, 0.95, 0xCDEBFF, 4.0)];
    for (final (cx, cy, col, ph) in blobs) {
      final c = Offset(size.width * (cx + 0.05 * math.sin(t * 0.05 + ph)), size.height * (cy + 0.04 * math.cos(t * 0.04 + ph)));
      canvas.drawCircle(c, r, Paint()..shader = ui.Gradient.radial(c, r, [hexColor(col).withValues(alpha: night ? 0.55 : 0.75), hexColor(col).withValues(alpha: 0)]));
    }
    for (var k = 0; k < (night ? 22 : 9); k++) {
      final p = Offset(size.width * ((k * 0.137 + 0.06) % 1), size.height * ((k * 0.291 + 0.1) % 1));
      final tw = 0.5 + 0.5 * math.sin(t * 1.4 + k * 1.9);
      drawStar(canvas, p, 3.5 * tw + 1, Paint()..color = Colors.white.withValues(alpha: 0.9 * tw), angle: t * 0.2 + k);
    }
  }

  @override
  bool shouldRepaint(covariant _BlobPainter old) => old.night != night;
}

/// A card: white surface, large radius, a whisper of shadow. [onTap] adds a soft press effect.
class GlassCard extends StatelessWidget {
  const GlassCard({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.onTap, this.gradient, this.color, this.margin = const EdgeInsets.only(bottom: 14), this.semanticLabel});
  final Widget child;
  final EdgeInsetsGeometry padding, margin;
  final VoidCallback? onTap;
  final Gradient? gradient;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(24);
    Widget card = Container(
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? RymaColors.card) : null,
        gradient: gradient,
        borderRadius: r,
        border: Border.all(color: RymaColors.cardEdge),
        boxShadow: [BoxShadow(color: RymaColors.shadow, blurRadius: 30, offset: const Offset(0, 12))],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(borderRadius: r, onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
    if (semanticLabel != null) card = Semantics(label: semanticLabel, button: onTap != null, child: card);
    return Padding(padding: margin, child: card);
  }
}

/// "TITLE ······ action" above a group of cards.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
        child: Row(children: [
          Expanded(child: Semantics(header: true, child: Text(title, style: RymaText.title))),
          if (action != null) TextButton(onPressed: onAction, style: TextButton.styleFrom(foregroundColor: RymaColors.rose), child: Text(action!)),
        ]),
      );
}

/// The main call to action: a gradient pill that sinks a little when pressed.
class PrimaryButton extends StatefulWidget {
  const PrimaryButton({super.key, required this.label, required this.onTap, this.icon, this.expand = false, this.gradient = RymaColors.accent});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool expand;
  final Gradient gradient;

  @override
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: on,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: on ? (_) => setState(() => _down = true) : null,
        onTapUp: on ? (_) => setState(() => _down = false) : null,
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.96 : 1,
          duration: const Duration(milliseconds: 120),
          child: Opacity(
            opacity: on ? 1 : 0.5,
            child: Container(
              width: widget.expand ? double.infinity : null,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
              decoration: BoxDecoration(
                gradient: widget.gradient,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [BoxShadow(color: RymaColors.rose.withValues(alpha: 0.3), blurRadius: 18, offset: const Offset(0, 8))],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                if (widget.icon != null) ...[Icon(widget.icon, color: Colors.white, size: 20), const SizedBox(width: 8)],
                Flexible(child: Text(widget.label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15.5))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A quiet secondary button.
class SoftButton extends StatelessWidget {
  const SoftButton({super.key, required this.label, required this.onTap, this.icon, this.color});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? color; // null → the rose of the current mode

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? RymaColors.rose;
    return TextButton.icon(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: color,
          backgroundColor: color.withValues(alpha: 0.1),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 18),
        // (the weight goes on the Text, not on textStyle: a button textStyle replaces the font family)
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
      );
  }
}

class IconTile extends StatelessWidget {
  const IconTile({super.key, this.icon, this.emoji, this.color, this.size = 44});
  final IconData? icon;
  final String? emoji;
  final Color? color; // null → the rose of the current mode
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? RymaColors.rose;
    return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(size * 0.32)),
        child: emoji != null ? Text(emoji!, style: TextStyle(fontSize: size * 0.48)) : Icon(icon, color: color, size: size * 0.5),
      );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill(this.text, {super.key, this.color, this.icon});
  final String text;
  final Color? color; // null → the rose of the current mode
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? RymaColors.rose;
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 4)],
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12))),
        ]),
      );
  }
}

class SoftProgress extends StatelessWidget {
  const SoftProgress({super.key, required this.value, this.height = 10, this.gradient = RymaColors.accent});
  final double value;
  final double height;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: Container(
          height: height,
          color: RymaColors.line,
          alignment: AlignmentDirectional.centerStart,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: value.clamp(0.0, 1.0)),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => FractionallySizedBox(
              widthFactor: v,
              heightFactor: 1, // (the aligned parent loosens the height: without this the bar collapses to 0)
              child: DecoratedBox(decoration: BoxDecoration(gradient: gradient, borderRadius: BorderRadius.circular(height))),
            ),
          ),
        ),
      );
}

/// The streak ring: a gradient arc that fills up (animated), with anything in the middle.
class StreakRing extends StatelessWidget {
  const StreakRing({super.key, required this.value, required this.child, this.size = 128, this.stroke = 12});
  final double value;
  final Widget child;
  final double size, stroke;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: value.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 1100),
          curve: Curves.easeOutCubic,
          builder: (context, v, c) => CustomPaint(painter: _RingPainter(v, stroke), child: c),
          child: Center(child: child),
        ),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.stroke);
  final double v, stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset(stroke / 2, stroke / 2) & Size(size.width - stroke, size.height - stroke);
    canvas.drawArc(rect, 0, 2 * math.pi, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = FullaTheme.dark ? Colors.white.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.7));
    if (v <= 0) return;
    canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * v,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..shader = ui.Gradient.sweep(rect.center, [hexColor(0xFFB45E), hexColor(0xFF5E9C), hexColor(0xA78BFA), hexColor(0xFFB45E)], const [0, 0.45, 0.8, 1],
              TileMode.clamp, -math.pi / 2, 3 * math.pi / 2));
    // a sparkle at the tip of the arc
    final a = -math.pi / 2 + 2 * math.pi * v;
    drawStar(canvas, rect.center + Offset(math.cos(a), math.sin(a)) * rect.width / 2, stroke * 0.55, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.v != v;
}
