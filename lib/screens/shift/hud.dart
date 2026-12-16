import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../engine/engine.dart';
import '../../theme/palette.dart';
import '../../theme/text_styles.dart';
import '../../widgets/paper.dart';

/// "1,240" style grouping.
String groupDigits(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// "1:08" from seconds.
String clockText(int seconds) {
  final s = math.max(0, seconds);
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// "×1.5", "×1.25", "×2".
String multText(double m) {
  var s = m.toStringAsFixed(2);
  s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  return '×$s';
}

/// HUD strip (GDD §3.4): a torn kraft ticket 60 dp (+ status bar inset) with
/// the clock, the bean count, three huff rings and the pause button.
class ShiftHud extends StatelessWidget {
  const ShiftHud({super.key, required this.engine, required this.onPause, required this.reduceMotion});

  static const double height = 60;

  final ShiftEngine engine;
  final VoidCallback? onPause;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final left = engine.timeLeft;
    final secs = left == null ? engine.time.floor() : left.ceil();
    final late = left != null && left <= 10;
    final clock = Text(clockText(secs),
        style: TextStyles.hud.copyWith(color: late ? Palette.tomato : Palette.night));
    final beans = Row(mainAxisSize: MainAxisSize.min, children: [
      const InkIcon('bean', size: 22, color: Palette.night),
      const SizedBox(width: 6),
      _Hop(
        value: engine.beans,
        enabled: !reduceMotion,
        child: Text(groupDigits(engine.beans), style: TextStyles.hud),
      ),
    ]);
    return ClipPath(
      clipper: const TornEdgeClipper(tooth: 6),
      child: PaperBackground(
        color: Palette.kraft,
        child: Padding(
          padding: EdgeInsets.only(top: top, left: 16, right: 4, bottom: 6),
          child: SizedBox(
            height: height - 6,
            child: Row(children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Semantics(
                    label: left == null ? '${clockText(secs)} on the floor' : '${clockText(secs)} left',
                    excludeSemantics: true,
                    child: FittedBox(child: clock),
                  ),
                ),
              ),
              Semantics(
                label: '${engine.beans} beans',
                excludeSemantics: true,
                child: FittedBox(child: beans),
              ),
              Expanded(
                child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Semantics(
                    label: 'Upset guests ${engine.huffs} of ${ShiftEngine.maxHuffs}',
                    excludeSemantics: true,
                    child: CustomPaint(
                      size: const Size(3 * 20 + 2 * 4, 20),
                      painter: _HuffRingsPainter(engine.huffs),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'Pause',
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: onPause,
                      child: const SizedBox.square(
                        dimension: 48,
                        child: Center(child: InkIcon('pause', size: 26, color: Palette.night)),
                      ),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Bean count hop on change (260 ms ease-out-back).
class _Hop extends StatelessWidget {
  const _Hop({required this.value, required this.enabled, required this.child});
  final int value;
  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled || value == 0) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey(value),
      tween: Tween(begin: 1.22, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutBack,
      builder: (_, s, c) => Transform.translate(offset: Offset(0, -(s - 1) * 14), child: c),
      child: child,
    );
  }
}

/// Three huff rings: empty ink rings; a huff stamps a cross-hatched plum ring.
class _HuffRingsPainter extends CustomPainter {
  _HuffRingsPainter(this.huffs);
  final int huffs;

  @override
  void paint(Canvas canvas, Size size) {
    const d = 20.0, gap = 4.0;
    for (var i = 0; i < ShiftEngine.maxHuffs; i++) {
      final c = Offset(i * (d + gap) + d / 2, size.height / 2);
      const r = d / 2 - 1.5;
      if (i < huffs) {
        canvas.save();
        canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
        final hatch = Paint()
          ..color = Palette.plum
          ..strokeWidth = 1.6;
        for (var k = -d; k < d; k += 4.5) {
          canvas.drawLine(c + Offset(k - d / 2, -d / 2), c + Offset(k + d / 2, d / 2), hatch);
          canvas.drawLine(c + Offset(k - d / 2, d / 2), c + Offset(k + d / 2, -d / 2), hatch);
        }
        canvas.restore();
        canvas.drawCircle(
            c,
            r,
            Paint()
              ..color = Palette.plum
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.4);
      } else {
        canvas.drawCircle(
            c,
            r,
            Paint()
              ..color = Palette.ink
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2);
      }
    }
  }

  @override
  bool shouldRepaint(_HuffRingsPainter old) => old.huffs != huffs;
}

/// Streak bar (24 dp under the HUD): "Hot Streak ×1.5" with an underline that
/// drains over the 4 s window. Empty when the streak is ≤ 1.
class StreakBar extends StatelessWidget {
  const StreakBar({super.key, required this.engine});

  static const double height = 24;
  final ShiftEngine engine;

  @override
  Widget build(BuildContext context) {
    if (engine.streak <= 1 || engine.isOver) return const SizedBox(height: height);
    final left = (engine.streakWindowLeft / ShiftEngine.streakWindow).clamp(0.0, 1.0);
    final label = 'Hot Streak ${multText(engine.streakMult)}';
    return SizedBox(
      height: height,
      child: Center(
        child: Semantics(
          label: label,
          excludeSemantics: true,
          child: IntrinsicWidth(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                color: Palette.paper,
                child: Text(label,
                    maxLines: 1,
                    style: TextStyles.tabular(TextStyles.label.copyWith(fontWeight: FontWeight.w800)),
                    textScaler: TextScaler.noScaling),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: left,
                  child: Container(height: 3, color: Palette.ink),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
