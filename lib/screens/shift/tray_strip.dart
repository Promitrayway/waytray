import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../engine/engine.dart';
import '../../game/sprites.dart';
import '../../theme/palette.dart';
import '../../theme/text_styles.dart';
import '../../widgets/paper.dart';

/// Tray strip (GDD §3.4): Juno's tray from above, one slot per capacity
/// (2–4). Carried plates show dish + table number; empty slots are dotted
/// circles. 56 dp + the gesture inset.
class TrayStrip extends StatelessWidget {
  const TrayStrip({super.key, required this.engine, required this.reduceMotion});

  static const double height = 56;
  final ShiftEngine engine;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final tray = engine.tray;
    final carried = tray.map((p) => p.tableNumber).join(', ');
    return ClipPath(
      clipper: const TornEdgeClipper(tooth: 6, bottom: false),
      child: PaperBackground(
        color: Palette.kraft,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottom, top: 6),
          child: SizedBox(
            height: height - 6,
            child: Semantics(
              label: tray.isEmpty ? 'Tray empty' : 'Tray: tables $carried',
              excludeSemantics: true,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < engine.capacity; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: i < tray.length
                        ? _Slot(key: ValueKey('plate${tray[i].tableNumber}'), plate: tray[i], pop: !reduceMotion)
                        : const _EmptySlot(),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({super.key, required this.plate, required this.pop});
  final Plate plate;
  final bool pop;

  @override
  Widget build(BuildContext context) {
    final dish = Sprites.dish(plate.dish);
    final body = SizedBox(
      width: 50,
      height: 44,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Palette.paper,
              shape: BoxShape.circle,
              border: Border.all(color: Palette.ink, width: 1.5),
            ),
          ),
        ),
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: dish != null ? RawImage(image: dish, filterQuality: FilterQuality.medium) : const SizedBox(),
          ),
        ),
        Positioned(
          right: -6,
          bottom: -4,
          child: Container(
            constraints: const BoxConstraints(minWidth: 20),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(color: Palette.ink, borderRadius: BorderRadius.circular(3)),
            child: Text('${plate.tableNumber}',
                textAlign: TextAlign.center,
                textScaler: TextScaler.noScaling,
                style: TextStyles.tabular(TextStyles.small.copyWith(color: Palette.paper, fontWeight: FontWeight.w800))),
          ),
        ),
      ]),
    );
    if (!pop) return body;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.6, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutBack,
      builder: (_, s, c) => Transform.scale(scale: s, child: c),
      child: body,
    );
  }
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot();

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(50, 44), painter: _DottedCircle());
}

class _DottedCircle extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1;
    final p = Paint()
      ..color = Palette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    const n = 16;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), a, math.pi / n, false, p);
    }
  }

  @override
  bool shouldRepaint(_DottedCircle old) => false;
}
