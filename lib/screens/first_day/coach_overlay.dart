import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/widgets.dart';

import '../../engine/layout.dart';
import '../../game/board_input.dart';
import '../../theme/palette.dart';

/// What First Day points at this frame: tomato rings round the targets and
/// one ghost gesture (a drawn line through [path], or a tap at [tapAt]).
class CoachHint {
  const CoachHint({this.rings = const [], this.path, this.tapAt});
  static const none = CoachHint();

  final List<Rect> rings;
  final List<Offset>? path;
  final Offset? tapAt;
}

/// Ring rect round a standing object (table + guest + bubble, or the hatch).
Rect objectRect(BoardGeometry g, Pos p, {bool bubble = false}) {
  final r = g.cellRect(p);
  final t = g.tile;
  var left = r.left - t * 0.1;
  var right = r.right + t * 0.1;
  var top = r.bottom - 240 * g.px - t * 0.06;
  if (bubble) {
    // The order bubble sits up and to the right (left on the last column).
    if (p.x >= g.cols - 1) {
      left -= t * 0.4;
    } else {
      right += t * 0.4;
    }
    top -= t * 0.12;
  }
  return Rect.fromLTRB(left, top, right, r.bottom + t * 0.12);
}

/// Calls [onFrame] whenever [frames] ticks (the board's frame clock), so the
/// tutorial can script things that are not engine events. Lives under the
/// board view, so it unhooks before the view's clock is disposed.
class FrameHook extends StatefulWidget {
  const FrameHook({super.key, required this.frames, required this.onFrame, required this.child});

  final Listenable frames;
  final VoidCallback onFrame;
  final Widget child;

  @override
  State<FrameHook> createState() => _FrameHookState();
}

class _FrameHookState extends State<FrameHook> {
  @override
  void initState() {
    super.initState();
    widget.frames.addListener(_tick);
  }

  @override
  void didUpdateWidget(FrameHook old) {
    super.didUpdateWidget(old);
    if (old.frames != widget.frames) {
      old.frames.removeListener(_tick);
      widget.frames.addListener(_tick);
    }
  }

  @override
  void dispose() {
    widget.frames.removeListener(_tick);
    super.dispose();
  }

  void _tick() => widget.onFrame();

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Paints the tomato target rings and the ghost finger. Repaints with the
/// board's frame clock; [clock] is seconds since the current hint began
/// (it stops while the board is paused). Under reduce motion everything is
/// static: no pulse, the whole trail with an arrow, the finger at rest.
class CoachPainter extends CustomPainter {
  CoachPainter({
    required Listenable repaint,
    required this.hint,
    required this.clock,
    required this.tile,
    required this.reduceMotion,
  }) : super(repaint: repaint);

  final CoachHint Function() hint;
  final double Function() clock;
  final double tile;
  final bool reduceMotion;

  static const double drawCycle = 2.8;
  static const double tapCycle = 1.8;

  @override
  void paint(Canvas canvas, Size size) {
    final h = hint();
    final t = clock();
    for (final r in h.rings) {
      _ring(canvas, r, t);
    }
    final path = h.path;
    if (path != null && path.length >= 2) {
      _drawGesture(canvas, path, t);
    } else if (h.tapAt != null) {
      _tapGesture(canvas, h.tapAt!, t);
    }
  }

  // ---- target ring: tomato ink with the teal key line off-register

  void _ring(Canvas c, Rect r, double t) {
    final pulse = reduceMotion ? 0.0 : (math.sin(t * 2 * math.pi / 1.2) + 1) / 2;
    final rect = r.inflate(2 + 3 * pulse);
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(math.min(14, tile * 0.25)));
    c.drawRRect(
        rr.shift(Palette.misregister),
        Paint()
          ..color = Palette.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
    c.drawRRect(
        rr,
        Paint()
          ..color = Palette.tomato
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
  }

  // ---- drawn line

  void _drawGesture(Canvas c, List<Offset> pts, double t) {
    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      line.lineTo(p.dx, p.dy);
    }
    final metric = line.computeMetrics().first;
    final len = metric.length;

    if (reduceMotion) {
      _dots(c, metric, len, 0.5);
      _arrow(c, metric, len, 0.5);
      _finger(c, pts.first, 1, pressed: true);
      return;
    }

    final u = t % drawCycle;
    double alpha;
    double along;
    var pressed = true;
    if (u < 0.35) {
      alpha = u / 0.35;
      along = 0;
      pressed = u > 0.2;
    } else if (u < 2.0) {
      alpha = 1;
      along = Curves.easeInOut.transform((u - 0.35) / 1.65) * len;
    } else if (u < 2.4) {
      alpha = 1;
      along = len;
    } else {
      alpha = 1 - (u - 2.4) / 0.4;
      along = len;
      pressed = false;
    }
    if (pressed && along > 0) _dots(c, metric, along, 0.5 * alpha);
    if (along >= len) _arrow(c, metric, len, 0.5 * alpha);
    if (u > 0.2 && u < 0.6) _ripple(c, pts.first, (u - 0.2) / 0.4);
    final at = metric.getTangentForOffset(along)?.position ?? pts.first;
    _finger(c, at, alpha, pressed: pressed);
  }

  void _dots(Canvas c, PathMetric m, double upTo, double alpha) {
    final p = Paint()..color = Palette.ink.withValues(alpha: alpha);
    final r = math.max(2.0, tile * 0.045);
    for (var d = 0.0; d <= upTo; d += r * 4) {
      final pos = m.getTangentForOffset(d)?.position;
      if (pos != null) c.drawCircle(pos, r, p);
    }
  }

  void _arrow(Canvas c, PathMetric m, double len, double alpha) {
    final tan = m.getTangentForOffset(len);
    if (tan == null) return;
    final a = math.atan2(tan.vector.dy, tan.vector.dx);
    final s = math.max(7.0, tile * 0.16);
    final tip = tan.position;
    final head = Path()
      ..moveTo(tip.dx + math.cos(a) * s * 0.4, tip.dy + math.sin(a) * s * 0.4)
      ..lineTo(tip.dx + math.cos(a + 2.5) * s, tip.dy + math.sin(a + 2.5) * s)
      ..lineTo(tip.dx + math.cos(a - 2.5) * s, tip.dy + math.sin(a - 2.5) * s)
      ..close();
    c.drawPath(head, Paint()..color = Palette.ink.withValues(alpha: alpha));
  }

  // ---- tap

  void _tapGesture(Canvas c, Offset at, double t) {
    if (reduceMotion) {
      _contact(c, at, tile * 0.36, 1);
      _finger(c, at, 1, pressed: true);
      return;
    }
    final u = t % tapCycle;
    const from = Offset(18, 26);
    if (u < 0.45) {
      final k = Curves.easeOutCubic.transform(u / 0.45);
      _finger(c, at + from * (1 - k), k, pressed: false);
    } else if (u < 0.75) {
      _ripple(c, at, (u - 0.45) / 0.3);
      _finger(c, at, 1, pressed: true);
    } else if (u < 1.1) {
      final k = (u - 0.75) / 0.35;
      _finger(c, at + const Offset(6, 9) * k, 1 - k, pressed: false);
    }
  }

  void _ripple(Canvas c, Offset at, double k) {
    _contact(c, at, tile * (0.12 + 0.38 * k), 1 - k);
  }

  void _contact(Canvas c, Offset at, double r, double alpha) {
    if (alpha <= 0) return;
    c.drawCircle(
        at + Palette.misregister,
        r,
        Paint()
          ..color = Palette.ink.withValues(alpha: alpha * 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2);
    c.drawCircle(
        at,
        r,
        Paint()
          ..color = Palette.tomato.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5);
  }

  // ---- the ghost finger: a paper fingertip printed in teal line, its tip
  // on [tip], the hand coming in from the lower right.

  void _finger(Canvas c, Offset tip, double alpha, {required bool pressed}) {
    if (alpha <= 0) return;
    final w = (tile * 0.38).clamp(16.0, 22.0);
    final l = w * 2.8;
    c.save();
    c.translate(tip.dx, tip.dy);
    c.rotate(-0.42);
    if (pressed) c.scale(0.93);
    final body = RRect.fromLTRBR(-w / 2, -3, w / 2, l, Radius.circular(w / 2));
    c.drawRRect(
        body.shift(const Offset(3, 5)),
        Paint()
          ..color = Palette.ink.withValues(alpha: 0.18 * alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    c.drawRRect(body, Paint()..color = Palette.paper.withValues(alpha: 0.94 * alpha));
    final ink = Paint()
      ..color = Palette.ink.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    c.drawRRect(body, ink);
    // Nail.
    c.drawRRect(
        RRect.fromLTRBR(-w * 0.27, 1.5, w * 0.27, w * 0.62, Radius.circular(w * 0.22)),
        ink..strokeWidth = 1.4);
    // Knuckle creases.
    final k = l * 0.55;
    c.drawLine(Offset(-w * 0.22, k), Offset(w * 0.22, k), ink);
    c.drawLine(Offset(-w * 0.16, k + 4), Offset(w * 0.16, k + 4), ink);
    c.restore();
  }

  @override
  bool shouldRepaint(CoachPainter old) =>
      old.tile != tile || old.reduceMotion != reduceMotion || old.hint != hint;
}
