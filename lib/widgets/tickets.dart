import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/palette.dart';
import '../theme/text_styles.dart';
import 'app_scope.dart';
import 'paper.dart';

/// Shared bits for the hub and menu screens (phase 6): art images with the
/// test guard, paper tickets with a soft lift shadow, the bean pouch, the
/// drawn tick, dashed rules and the screen top bar.

/// Steel of the ticket rails (art colour sampled from pass_bg.png).
const Color kRailSteel = Color(0xFFC9BB9D);

/// The counter strip at the foot of the pass wall (from pass_bg.png).
const Color kCounter = Color(0xFFC5BCAB);

/// Night Service ticket and page: navy night sky (GDD §3.2 "navy ticket").
const Color kNavy = Color(0xFF1D2A3E);

/// "1,240" — thousands with commas.
String formatBeans(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

const List<String> kWeekdays = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
];
const List<String> kMonths = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August',
  'September', 'October', 'November', 'December'
];

/// An image from assets/art. Tests (grain off) get an empty box or [fallback].
class ArtImage extends StatelessWidget {
  const ArtImage(this.file,
      {super.key, this.width, this.height, this.fit = BoxFit.contain, this.alignment = Alignment.center,
      this.fallback});

  final String file;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    if (!PaperBackground.grain) return fallback ?? SizedBox(width: width, height: height);
    return Image.asset(
      'assets/art/$file',
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      excludeFromSemantics: true,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => fallback ?? SizedBox(width: width, height: height),
    );
  }
}

/// Wraps a tappable paper object: lifts 4 dp on press (off under reduce
/// motion), plays the tap sound through [onTap]'s caller.
class LiftTap extends StatefulWidget {
  const LiftTap({super.key, required this.child, this.onTap, required this.label, this.hint});

  final Widget child;
  final VoidCallback? onTap;
  final String label;
  final String? hint;

  @override
  State<LiftTap> createState() => _LiftTapState();
}

class _LiftTapState extends State<LiftTap> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final still = AppScope.reduceMotion(context);
    final enabled = widget.onTap != null;
    return Semantics(
      container: true,
      button: enabled,
      enabled: enabled,
      label: widget.label,
      hint: widget.hint,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: () => _set(false),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: still ? Duration.zero : const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(0, _down && !still ? -4 : 0, 0),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Sways a hanging ticket ±2° around its clip (2.4 s loop). Static under
/// reduce motion.
class Sway extends StatefulWidget {
  const Sway({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<Sway> createState() => _SwayState();
}

class _SwayState extends State<Sway> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(Sway old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final run = widget.enabled && !AppScope.reduceMotion(context);
    if (run && !_c.isAnimating) {
      _c.repeat();
    } else if (!run && _c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) => Transform.rotate(
        angle: math.sin(_c.value * 2 * math.pi) * 2 * math.pi / 180,
        alignment: Alignment.topCenter,
        child: child,
      ),
    );
  }
}

/// A slip of paper: plain top, zig-zag torn bottom, a single soft 8 dp blur
/// under it (lifted paper). [image] fills it (kraft backs).
class TicketPaper extends StatelessWidget {
  const TicketPaper({
    super.key,
    required this.child,
    this.color = Palette.paper,
    this.image,
    this.padding = const EdgeInsets.fromLTRB(10, 18, 10, 14),
    this.tooth = 5,
  });

  final Widget child;
  final Color color;
  final String? image;
  final EdgeInsets padding;
  final double tooth;

  @override
  Widget build(BuildContext context) {
    final clipper = TornEdgeClipper(tooth: tooth);
    return CustomPaint(
      painter: _ShadowPainter(clipper),
      child: ClipPath(
        clipper: clipper,
        child: DecoratedBox(
          decoration: BoxDecoration(color: color),
          child: Stack(children: [
            if (image != null) Positioned.fill(child: ArtImage(image!, fit: BoxFit.cover)),
            Padding(padding: padding, child: child),
          ]),
        ),
      ),
    );
  }
}

class _ShadowPainter extends CustomPainter {
  _ShadowPainter(this.clipper);
  final TornEdgeClipper clipper;

  @override
  void paint(Canvas canvas, Size size) {
    final path = clipper.getClip(size).shift(const Offset(0, 3));
    canvas.drawPath(
        path,
        Paint()
          ..color = Palette.night.withValues(alpha: 0.22)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
  }

  @override
  bool shouldRepaint(_ShadowPainter old) => false;
}

/// The steel clip that holds a ticket on the rail.
class RailClip extends StatelessWidget {
  const RailClip({super.key, this.width = 40});
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: width * 2 / 3,
        child: ArtImage('clip.png',
            width: width, height: width * 2 / 3, fallback: CustomPaint(painter: _ClipPainter())),
      );
}

class _ClipPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.1, 0, size.width * 0.8, size.height * 0.55), const Radius.circular(4));
    canvas.drawRRect(r, Paint()..color = kRailSteel);
    canvas.drawRRect(r, Paint()
      ..color = Palette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5);
  }

  @override
  bool shouldRepaint(_ClipPainter old) => false;
}

/// A steel ticket rail drawn across the wall.
class RailBar extends StatelessWidget {
  const RailBar({super.key, this.height = 12});
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: const DecoratedBox(
          decoration: BoxDecoration(
            color: kRailSteel,
            border: Border.symmetric(horizontal: BorderSide(color: Palette.ink, width: 1.5)),
          ),
        ),
      );
}

/// Drawn tick (leaf) — success is a ✓ shape, never colour alone.
class InkTick extends StatelessWidget {
  const InkTick({super.key, this.size = 16, this.color = Palette.leaf});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _TickPainter(color));
}

class _TickPainter extends CustomPainter {
  _TickPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final p = Path()
      ..moveTo(w * 0.12, w * 0.55)
      ..lineTo(w * 0.40, w * 0.80)
      ..lineTo(w * 0.90, w * 0.18);
    canvas.drawPath(
        p,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.16
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_TickPainter old) => old.color != color;
}

/// Text followed by a drawn tick ("Served today ✓").
class TickedText extends StatelessWidget {
  const TickedText(this.text, {super.key, required this.style, this.tick = Palette.leaf});
  final String text;
  final TextStyle style;
  final Color tick;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$text ✓',
        excludeSemantics: true,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: Text(text, style: style, maxLines: 2)),
          const SizedBox(width: 4),
          InkTick(size: (style.fontSize ?? 14) + 2, color: tick),
        ]),
      );
}

/// Bean icon + number (tabular).
class BeanAmount extends StatelessWidget {
  const BeanAmount(this.amount, {super.key, this.style = TextStyles.label, this.suffix = '', this.iconSize = 18});
  final int amount;
  final TextStyle style;
  final String suffix;
  final double iconSize;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        InkIcon('bean', size: iconSize, color: style.color),
        const SizedBox(width: 4),
        Flexible(
          child: Text('${formatBeans(amount)}$suffix',
              maxLines: 1, overflow: TextOverflow.fade, softWrap: false, style: TextStyles.tabular(style)),
        ),
      ]);
}

/// The kraft bean pouch that shows the pocket.
class BeanPouch extends StatelessWidget {
  const BeanPouch({super.key, required this.beans});
  final int beans;

  @override
  Widget build(BuildContext context) {
    final text = '${formatBeans(beans)} beans';
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: ClipPath(
        clipper: const TornEdgeClipper(tooth: 4, bottom: false),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 8),
          decoration: const BoxDecoration(
            color: Palette.kraft,
            border: Border(bottom: BorderSide(color: Palette.kraftDeep, width: 2)),
          ),
          child: BeanAmount(beans,
              suffix: ' beans',
              iconSize: 20,
              style: TextStyles.label.copyWith(color: Palette.night, fontSize: 15, fontWeight: FontWeight.w800)),
        ),
      ),
    );
  }
}

/// Printed dashed rule (receipt / chalk).
class DashedRule extends StatelessWidget {
  const DashedRule({super.key, this.color = Palette.ink, this.dash = 5, this.gap = 4, this.thickness = 1.5});
  final Color color;
  final double dash;
  final double gap;
  final double thickness;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(double.infinity, thickness),
        painter: _DashPainter(color, dash, gap, thickness),
      );
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color, this.dash, this.gap, this.thickness);
  final Color color;
  final double dash;
  final double gap;
  final double thickness;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = thickness;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + dash, size.width), y), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// Back tab + printed title (+ optional trailing), tintable for dark pages.
class SheetTopBar extends StatelessWidget {
  const SheetTopBar({
    super.key,
    required this.title,
    this.backLabel = 'Back to Home',
    this.ink = Palette.ink,
    this.trailing,
  });

  final String title;
  final String backLabel;
  final Color ink;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 20, 8),
      child: Row(children: [
        Semantics(
          button: true,
          label: backLabel,
          excludeSemantics: true,
          child: InkWell(
            onTap: () {
              if (isTopRoute(context)) Navigator.of(context).maybePop();
            },
            child: SizedBox.square(
              dimension: 48,
              child: Center(child: InkIcon('back', size: 26, color: ink == Palette.ink ? null : ink)),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: PrintedTitle(title, style: TextStyles.title.copyWith(color: ink)),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ]),
    );
  }
}

/// Disabled state: night text on a paper chip with a written reason.
class PaperChip extends StatelessWidget {
  const PaperChip(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: Palette.paper, borderRadius: BorderRadius.circular(2)),
        child: Text(text,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: TextStyles.label.copyWith(color: Palette.night, fontWeight: FontWeight.w600)),
      );
}

/// A compact tomato stamp for list rows (label ≥ 18 sp ExtraBold on tomato).
class MiniStamp extends StatefulWidget {
  const MiniStamp({super.key, required this.label, required this.onPressed, this.semanticLabel});
  final String label;
  final VoidCallback onPressed;
  final String? semanticLabel;

  @override
  State<MiniStamp> createState() => _MiniStampState();
}

class _MiniStampState extends State<MiniStamp> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: widget.semanticLabel ?? widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 64),
          child: Center(
            widthFactor: 1,
            child: AnimatedScale(
              scale: _down ? 0.97 : 1,
              duration: AppScope.reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 90),
              child: Stack(children: [
                Positioned.fill(
                  child: Transform.translate(
                    offset: _down ? Offset.zero : Palette.misregister,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: Palette.ink, width: 2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(color: Palette.tomato, borderRadius: BorderRadius.circular(2)),
                  child: Text(widget.label,
                      maxLines: 1,
                      style: const TextStyle(
                          fontFamily: 'Bricolage',
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          height: 1.15,
                          color: Palette.paper)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
