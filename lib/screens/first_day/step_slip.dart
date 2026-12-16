import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/palette.dart';
import '../../theme/text_styles.dart';
import '../../widgets/paper.dart';

/// The printed step card of First Day: a torn paper slip lifted off the
/// counter, with six step pips, the coach line, an optional small note and
/// optional actions. It lives above the board, so it never covers a target.
class StepSlip extends StatelessWidget {
  const StepSlip({
    super.key,
    required this.step,
    required this.steps,
    required this.line,
    this.note,
    this.noteColor = Palette.inkSoft,
    this.actions,
  });

  final int step;
  final int steps;
  final String line;
  final String? note;
  final Color noteColor;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.008,
      child: PhysicalShape(
        clipper: const TornEdgeClipper(tooth: 6),
        color: Palette.paper,
        elevation: 3,
        shadowColor: Palette.ink.withValues(alpha: 0.5),
        child: PaperBackground(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ExcludeSemantics(child: _Pips(step: step, steps: steps)),
                const SizedBox(height: 10),
                Semantics(
                  liveRegion: true,
                  child: Text(line, style: TextStyles.heading),
                ),
                if (note != null) ...[
                  const SizedBox(height: 4),
                  Text(note!, style: TextStyles.body.copyWith(color: noteColor, fontWeight: FontWeight.w600)),
                ],
                if (actions != null) ...[
                  const SizedBox(height: 12),
                  actions!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Done = teal dot, current = tomato stamp with its key line, to come =
/// dotted ring. Position, not colour alone, tells them apart.
class _Pips extends StatelessWidget {
  const _Pips({required this.step, required this.steps});
  final int step;
  final int steps;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(steps * 16.0, 12),
        painter: _PipPainter(step, steps),
      );
}

class _PipPainter extends CustomPainter {
  _PipPainter(this.step, this.steps);
  final int step;
  final int steps;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 1; i <= steps; i++) {
      final c = Offset((i - 1) * 16.0 + 6, size.height / 2);
      if (i < step) {
        canvas.drawCircle(c, 4, Paint()..color = Palette.ink);
      } else if (i == step) {
        canvas.drawCircle(c, 5.5, Paint()..color = Palette.tomato);
        canvas.drawCircle(
            c + Palette.misregister,
            5.5,
            Paint()
              ..color = Palette.ink
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2);
      } else {
        final p = Paint()
          ..color = Palette.inkSoft
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
        for (var k = 0; k < 8; k++) {
          canvas.drawArc(Rect.fromCircle(center: c, radius: 4), k * math.pi / 4, math.pi / 8, false, p);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_PipPainter old) => old.step != step || old.steps != steps;
}
