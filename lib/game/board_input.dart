import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../engine/engine.dart';
import '../engine/layout.dart';

/// Where the terrace sits inside the board area and how big a tile is
/// (GDD §3.4: tile width = min(64, (W − 16)/7, H/(10 × 0.86 + 0.6))).
/// All coordinates are local to the board area (the Stack ShiftView builds).
class BoardGeometry {
  BoardGeometry._(this.tile, this.origin, this.cols, this.rows);

  /// Fits a [cols] × [rows] terrace into [area] both ways, centred across.
  /// Down the screen it sits near the bottom (just above the tray strip, with
  /// at most [bottomGap] dp between): on tall, narrow phones the spare paper
  /// collects under the HUD instead of splitting into two empty bands.
  factory BoardGeometry.fit(Size area, {int cols = 7, int rows = 10}) {
    final byW = (area.width - 16) / cols;
    final byH = area.height / (rows * tileRatio + headroom);
    final tile = math.max(8.0, math.min(maxTile, math.min(byW, byH)));
    final w = tile * cols;
    final h = tile * (rows * tileRatio + headroom);
    final slack = area.height - h;
    final below = slack <= 0 ? slack / 2 : math.min(bottomGap, slack);
    final origin = Offset((area.width - w) / 2, area.height - h - below + tile * headroom);
    return BoardGeometry._(tile, origin, cols, rows);
  }

  static const double tileRatio = 0.86;
  static const double headroom = 0.6;
  static const double maxTile = 64;

  /// Most paper left between the board's last row and the tray strip.
  static const double bottomGap = 8;

  /// Tile width in dp.
  final double tile;

  /// Top-left of cell (0,0)'s footprint.
  final Offset origin;
  final int cols;
  final int rows;

  double get tileH => tile * tileRatio;

  /// Sprite px → dp (sprites are 192 px per 64 dp tile).
  double get px => tile / 192;

  /// The whole board including the headroom above row 0.
  Rect get boardRect => Rect.fromLTWH(
      origin.dx, origin.dy - tile * headroom, tile * cols, tileH * rows + tile * headroom);

  /// A cell's floor footprint.
  Rect cellRect(Pos p) => Rect.fromLTWH(origin.dx + p.x * tile, origin.dy + p.y * tileH, tile, tileH);

  Offset cellCenter(Pos p) => cellRect(p).center;

  /// Fractional cell centre (for Juno between two cells).
  Offset lerpCenter(Pos a, Pos? b, double t) =>
      b == null ? cellCenter(a) : Offset.lerp(cellCenter(a), cellCenter(b), t)!;

  /// The cell under [local], or null outside the grid.
  Pos? cellAt(Offset local) {
    final x = ((local.dx - origin.dx) / tile).floor();
    final y = ((local.dy - origin.dy) / tileH).floor();
    if (x < 0 || y < 0 || x >= cols || y >= rows) return null;
    return Pos(x, y);
  }

  /// Resolves a tap (GDD §2.2): within 0.75 tile of a table, the hatch or the
  /// dessert bar centre → that object (nearest wins); else the cell under the
  /// finger; planters and outside → null.
  Pos? resolveTap(Offset local, Layout layout) {
    Pos? best;
    var bestD = tile * 0.75;
    final objects = [...layout.tables, layout.hatch, ?layout.dessertBar];
    for (final o in objects) {
      final d = (cellCenter(o) - local).distance;
      if (d <= bestD) {
        bestD = d;
        best = o;
      }
    }
    if (best != null) return best;
    final c = cellAt(local);
    if (c == null || layout.cellAt(c) == Cell.planter) return null;
    return c;
  }

  @override
  bool operator ==(Object other) =>
      other is BoardGeometry && other.tile == tile && other.origin == origin;
  @override
  int get hashCode => Object.hash(tile, origin);
}

/// Turns touches on the board into engine paths (draw) or routes (tap).
/// A touch that moves less than [slop] dp is a tap.
class BoardInput extends StatefulWidget {
  const BoardInput({
    super.key,
    required this.engine,
    required this.geometry,
    required this.child,
    this.enabled = true,
    this.onDrawCell,
    this.onTap,
  });

  static const double slop = 12;

  final ShiftEngine engine;
  final BoardGeometry geometry;
  final Widget child;
  final bool enabled;

  /// Called after the path grew while drawing (sound hook).
  final VoidCallback? onDrawCell;

  /// Called after a tap was resolved: the target and whether a route exists.
  final void Function(Pos target, bool routed)? onTap;

  @override
  State<BoardInput> createState() => _BoardInputState();
}

class _BoardInputState extends State<BoardInput> {
  int? _pointer;
  Offset _down = Offset.zero;
  bool _drawing = false;
  Pos? _lastCell;

  void _onDown(PointerDownEvent e) {
    if (!widget.enabled || _pointer != null) return;
    _pointer = e.pointer;
    _down = e.localPosition;
    _drawing = false;
    _lastCell = null;
  }

  void _onMove(PointerMoveEvent e) {
    if (e.pointer != _pointer || !widget.enabled) return;
    final engine = widget.engine;
    if (!_drawing) {
      if ((e.localPosition - _down).distance < BoardInput.slop) return;
      _drawing = true;
      engine.setPath(const []);
      _extend(widget.geometry.cellAt(_down));
    }
    _extend(widget.geometry.cellAt(e.localPosition));
  }

  void _extend(Pos? cell) {
    if (cell == null || cell == _lastCell) return;
    _lastCell = cell;
    final engine = widget.engine;
    final before = engine.path.length;
    engine.setPath(engine.extendPath(engine.path, cell));
    if (engine.path.length != before) widget.onDrawCell?.call();
  }

  void _onUp(PointerUpEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    if (!widget.enabled || _drawing) return;
    final target = widget.geometry.resolveTap(e.localPosition, widget.engine.layout);
    if (target == null) return;
    final ok = widget.engine.routeTo(target);
    widget.onTap?.call(target, ok);
  }

  void _onCancel(PointerCancelEvent e) {
    if (e.pointer == _pointer) _pointer = null;
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onDown,
        onPointerMove: _onMove,
        onPointerUp: _onUp,
        onPointerCancel: _onCancel,
        child: widget.child,
      );
}
