import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../theme/palette.dart';
import '../theme/text_styles.dart';
import 'app_scope.dart';

/// True while [context]'s route is the top route. Navigation taps check it so
/// a double tap never pushes a screen twice or pops two screens.
bool isTopRoute(BuildContext context) => ModalRoute.of(context)?.isCurrent ?? true;

/// Cream paper with tiled grain (DESIGN_LANGUAGE "World").
class PaperBackground extends StatelessWidget {
  const PaperBackground({super.key, required this.child, this.color = Palette.paper});

  final Widget child;
  final Color color;

  /// Tests turn off asset images.
  static bool grain = true;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        image: grain
            ? const DecorationImage(
                image: AssetImage('assets/art/grain.png'),
                repeat: ImageRepeat.repeat,
                opacity: 0.07,
                colorFilter: ColorFilter.mode(Palette.ink, BlendMode.modulate),
              )
            : null,
      ),
      child: child,
    );
  }
}

/// Text printed in two inks: a tomato pass offset (2,2) under the main ink.
class PrintedTitle extends StatelessWidget {
  const PrintedTitle(this.text,
      {super.key, this.style = TextStyles.title, this.textAlign, this.shadow = Palette.tomato});

  final String text;
  final TextStyle style;
  final TextAlign? textAlign;
  final Color shadow;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      label: text,
      excludeSemantics: true,
      child: Stack(children: [
        Transform.translate(
          offset: const Offset(2, 2),
          child: Text(text, style: style.copyWith(color: shadow), textAlign: textAlign),
        ),
        Text(text, style: style, textAlign: textAlign),
      ]),
    );
  }
}

/// Primary action: a tomato ink stamp with a misregistered teal key line.
/// Pressing lands the stamp (moves into register, scales 0.97).
class StampButton extends StatefulWidget {
  const StampButton({super.key, required this.label, required this.onPressed, this.expand = false});

  final String label;
  final VoidCallback? onPressed;
  final bool expand;

  @override
  State<StampButton> createState() => _StampButtonState();
}

class _StampButtonState extends State<StampButton> {
  bool _down = false;

  void _press() {
    Sound.play(Sfx.tap);
    Haptics.selection();
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final fill = enabled ? Palette.tomato : Palette.kraft;
    final text = Text(
      widget.label,
      textAlign: TextAlign.center,
      maxLines: 2,
      style: TextStyles.label.copyWith(
          color: enabled ? Palette.paper : Palette.kraftDeep, fontSize: 16, fontWeight: FontWeight.w800),
    );
    final offset = _down ? Offset.zero : Palette.misregister;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTap: enabled ? _press : null,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: AppScope.reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 90),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: 52, minWidth: widget.expand ? double.infinity : 140),
            child: Stack(fit: StackFit.passthrough, children: [
              Positioned.fill(
                child: Transform.translate(
                  offset: offset,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: enabled ? Palette.ink : Palette.kraftDeep, width: 2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(2)),
                alignment: widget.expand ? Alignment.center : null,
                child: widget.expand ? text : Align(widthFactor: 1, heightFactor: 1, child: text),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Secondary action: a printed menu line with an underline. ≥ 48 dp high.
class PrintedLink extends StatelessWidget {
  const PrintedLink({super.key, required this.label, required this.onPressed, this.color = Palette.ink});

  final String label;
  final VoidCallback? onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final c = enabled ? color : Palette.kraftDeep;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onPressed == null
            ? null
            : () {
                Sound.play(Sfx.tap);
                Haptics.selection();
                onPressed!();
              },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyles.label.copyWith(
                color: c,
                fontSize: 16,
                decoration: enabled ? TextDecoration.underline : null,
                decorationColor: c,
                decorationThickness: 2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paper tab switch: ON = tomato tab right with "ON", OFF = kraft tab left.
class PaperToggle extends StatelessWidget {
  const PaperToggle({super.key, required this.label, required this.value, required this.onChanged});

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: () {
          onChanged(!value);
          // After the change, so turning Sound effects off is silent.
          Sound.play(Sfx.tap);
          Haptics.selection();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyles.body.copyWith(fontWeight: FontWeight.w600))),
            const SizedBox(width: 12),
            SizedBox(
              width: 92,
              height: 40,
              child: Stack(children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Palette.kraft.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                AnimatedAlign(
                  duration: AppScope.reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    width: 52,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: value ? Palette.tomato : Palette.kraft,
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: const BoxDecoration(color: Palette.paper, shape: BoxShape.circle),
                      ),
                      Text(value ? 'ON' : 'OFF',
                          style: TextStyles.small.copyWith(
                              color: value ? Palette.paper : Palette.night, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Saucer stamp: earned = tomato disc with paper ring + teal key line;
/// not earned = dotted inkSoft circle.
class SaucerStamp extends StatelessWidget {
  const SaucerStamp({super.key, required this.earned, this.size = 22});

  final bool earned;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _SaucerPainter(earned),
      );
}

class _SaucerPainter extends CustomPainter {
  _SaucerPainter(this.earned);
  final bool earned;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1.5;
    if (earned) {
      canvas.drawCircle(c, r, Paint()..color = Palette.tomato);
      canvas.drawCircle(c, r * 0.55, Paint()
        ..color = Palette.paper
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.14);
      canvas.drawCircle(c + Palette.misregister, r, Paint()
        ..color = Palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5);
    } else {
      final p = Paint()
        ..color = Palette.inkSoft
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      const dashes = 12;
      for (var i = 0; i < dashes; i++) {
        final a = i * 2 * math.pi / dashes;
        canvas.drawArc(Rect.fromCircle(center: c, radius: r), a, math.pi / dashes, false, p);
      }
    }
  }

  @override
  bool shouldRepaint(_SaucerPainter old) => old.earned != earned;
}

/// Clips a child with a zig-zag torn/perforated bottom (or top) edge.
class TornEdgeClipper extends CustomClipper<Path> {
  const TornEdgeClipper({this.tooth = 6, this.bottom = true});
  final double tooth;
  final bool bottom;

  @override
  Path getClip(Size size) {
    final p = Path();
    final n = (size.width / (tooth * 2)).ceil();
    final w = size.width / n;
    if (bottom) {
      p.moveTo(0, 0);
      p.lineTo(size.width, 0);
      p.lineTo(size.width, size.height - tooth);
      for (var i = n; i > 0; i--) {
        p.lineTo(i * w - w / 2, size.height);
        p.lineTo((i - 1) * w, size.height - tooth);
      }
    } else {
      p.moveTo(0, tooth);
      for (var i = 0; i < n; i++) {
        p.lineTo(i * w + w / 2, 0);
        p.lineTo((i + 1) * w, tooth);
      }
      p.lineTo(size.width, size.height);
      p.lineTo(0, size.height);
    }
    p.close();
    return p;
  }

  @override
  bool shouldReclip(TornEdgeClipper old) => old.tooth != tooth || old.bottom != bottom;
}

/// A drawn icon from assets/art/icons (teal stroke set). Falls back to an
/// empty box in tests.
class InkIcon extends StatelessWidget {
  const InkIcon(this.name, {super.key, this.size = 24, this.color, this.semanticLabel});

  final String name;
  final double size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    if (!PaperBackground.grain) return SizedBox.square(dimension: size);
    return Image.asset(
      'assets/art/icons/$name.png',
      width: size,
      height: size,
      color: color,
      semanticLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
      errorBuilder: (_, _, _) => SizedBox.square(dimension: size),
    );
  }
}

/// Simple top bar with a back tab and a printed title.
class PaperTopBar extends StatelessWidget {
  const PaperTopBar({super.key, required this.title, this.backLabel = 'Back to Home', this.onBack});

  final String title;
  final String backLabel;
  final VoidCallback? onBack;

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
              if (!isTopRoute(context)) return;
              (onBack ?? () => Navigator.of(context).maybePop())();
            },
            child: const SizedBox.square(
              dimension: 48,
              child: Center(child: InkIcon('back', size: 26)),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(child: PrintedTitle(title)),
      ]),
    );
  }
}
