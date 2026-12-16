import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../engine/engine.dart';
import '../engine/events.dart';
import '../engine/layout.dart';
import '../theme/palette.dart';
import 'board_input.dart';
import 'sprites.dart';

/// A short-lived text on the board ("+18", "mrrp!", "hmph…").
class FloatText {
  FloatText(this.at, this.text, this.start, {this.kind = FloatKind.beans});
  final Offset at;
  final String text;
  final double start;
  final FloatKind kind;
}

enum FloatKind { beans, cat, huff }

/// A huff puff cloud at a table.
class Puff {
  Puff(this.at, this.start);
  final Offset at;
  final double start;
}

/// A plate flying from Juno's tray to a table.
class PlateArc {
  PlateArc(this.from, this.to, this.dish, this.start);
  final Offset from;
  final Offset to;
  final Dish dish;
  final double start;
}

/// Animation state the screen keeps next to the engine. [now] is the board's
/// own clock in seconds; it stops while paused, so every effect freezes.
class BoardFx {
  double now = 0;
  bool reduceMotion = false;
  final List<FloatText> floats = [];
  final List<Puff> puffs = [];
  final List<PlateArc> arcs = [];

  /// Table number → time the guest sat down (sit-down pop).
  final Map<int, double> seatedAt = {};

  /// Biscuit's previous cell and when she hopped (hop frame + glide).
  Pos? catFrom;
  Pos? catAt;
  double catHopAt = -9;

  static const floatLife = 0.7;
  static const floatLifeStill = 0.6;
  static const puffLife = 0.5;
  static const arcLife = 0.22;

  /// Drops finished effects and follows Biscuit.
  void update(ShiftEngine e) {
    final life = reduceMotion ? floatLifeStill : floatLife;
    floats.removeWhere((f) => now - f.start > life);
    puffs.removeWhere((p) => now - p.start > puffLife);
    arcs.removeWhere((a) => now - a.start > arcLife);
    if (e.cat != catAt) {
      catFrom = catAt;
      catAt = e.cat;
      catHopAt = now;
    }
  }
}

/// Paints the terrace in 3/4 oblique 2.5D (GDD §2.1, §3.4): floor, path,
/// y-sorted standing things (planters, hatch, bar, tables + guests, Biscuit,
/// the Quick Cup, Juno), then the readable layer on top (order bubbles,
/// plate tags, table numbers, floating numbers) and the Tour Bus vignette.
class BoardPainter extends CustomPainter {
  BoardPainter({
    required this.engine,
    required this.geometry,
    required this.fx,
    required this.terrace,
    required this.apron,
    super.repaint,
  });

  final ShiftEngine engine;
  final BoardGeometry geometry;
  final BoardFx fx;

  /// Terrace id: bakery, fountain, garden, harbor.
  final String terrace;

  /// Worn apron id (`juno_<apron>.png`).
  final String apron;

  static const _floorColors = {
    'bakery': [Color(0xFFC98B5E), Color(0xFFB8774D)],
    'fountain': [Color(0xFFD8D2C4), Color(0xFFC6BEAD)],
    'garden': [Color(0xFF7FA36B), Color(0xFF6C8F59)],
    'harbor': [Color(0xFF8FA3AE), Color(0xFF7C909B)],
  };

  BoardGeometry get g => geometry;
  double get px => g.px;
  Layout get layout => engine.layout;

  static final Paint _img = Paint()..filterQuality = FilterQuality.medium;

  @override
  void paint(Canvas canvas, Size size) {
    _paintFloor(canvas);
    _paintPath(canvas);
    _paintStanding(canvas);
    _paintArcs(canvas);
    _paintReadable(canvas);
    _paintFloats(canvas);
    if (engine.isRush) _paintVignette(canvas, size);
  }

  // ---------------------------------------------------------------- helpers

  void _sprite(Canvas c, String name, Rect dst, {Rect? src, void Function()? fallback}) {
    final im = Sprites.get(name);
    if (im == null) {
      fallback?.call();
      return;
    }
    c.drawImageRect(im, src ?? Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()), dst, _img);
  }

  /// Destination of a 192×240 standing sprite on cell [p]: footprint = bottom.
  Rect _standingRect(Pos p) {
    final r = g.cellRect(p);
    return Rect.fromLTWH(r.left, r.bottom - 240 * px, r.width, 240 * px);
  }

  static final Map<String, TextPainter> _textCache = {};

  static TextPainter _text(String s, TextStyle style) {
    final key = '${style.hashCode}|$s';
    final hit = _textCache[key];
    if (hit != null) return hit;
    // Font sizes follow the tile size, so resizes would grow the cache
    // without end; start over when it gets big.
    if (_textCache.length >= 256) {
      for (final tp in _textCache.values) {
        tp.dispose();
      }
      _textCache.clear();
    }
    return _textCache[key] = (TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout());
  }

  /// A small paper chip with centred text.
  void _chip(Canvas c, Offset center, String s,
      {Color fill = Palette.paper, Color ink = Palette.ink, double fontSize = 11, Color? edge}) {
    final tp = _text(
        s,
        TextStyle(
            fontFamily: 'Bricolage',
            fontWeight: FontWeight.w800,
            fontSize: fontSize,
            height: 1.0,
            color: ink,
            fontFeatures: const [FontFeature.tabularFigures()]));
    final w = math.max(tp.width + 8, fontSize + 6);
    final h = fontSize + 6;
    final rr = RRect.fromRectAndRadius(Rect.fromCenter(center: center, width: w, height: h), const Radius.circular(3));
    c.drawRRect(rr, Paint()..color = fill);
    c.drawRRect(
        rr,
        Paint()
          ..color = edge ?? Palette.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2);
    tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
  }

  // ------------------------------------------------------------------ floor

  void _paintFloor(Canvas c) {
    final floor = Sprites.get('floor_$terrace');
    final colors = _floorColors[terrace] ?? _floorColors['bakery']!;
    for (var y = 0; y < layout.height; y++) {
      for (var x = 0; x < layout.width; x++) {
        final p = Pos(x, y);
        final r = g.cellRect(p);
        final alt = (x + y).isOdd;
        if (floor != null) {
          c.drawImageRect(floor, Rect.fromLTWH(0, alt ? 158 : 0, 192, 158), r.inflate(0.3), _img);
        } else {
          c.drawRect(r, Paint()..color = colors[alt ? 1 : 0]);
        }
        if (layout.cellAt(p) == Cell.puddle) {
          _sprite(c, 'puddle', r, fallback: () {
            c.drawOval(r.deflate(r.width * 0.12), Paint()..color = const Color(0xFF8FB3C4));
          });
        }
      }
    }
    // Teal key line round the terrace edge (printed look).
    final edge = Rect.fromLTWH(g.origin.dx, g.origin.dy, g.tile * layout.width, g.tileH * layout.height);
    c.drawRect(
        edge.translate(Palette.misregister.dx, Palette.misregister.dy),
        Paint()
          ..color = Palette.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
  }

  // ------------------------------------------------------------------- path

  Offset get _junoCenter => g.lerpCenter(engine.juno, engine.junoNext, engine.moveProgress);

  void _paintPath(Canvas c) {
    if (engine.path.isEmpty) return;
    final pts = <Offset>[
      _junoCenter,
      if (engine.junoNext != null) g.cellCenter(engine.junoNext!),
      for (final p in engine.path) g.cellCenter(p),
    ];
    final dot = Paint()..color = Palette.ink;
    final spacing = math.max(7.0, g.tile * 0.16);
    final r = math.max(2.0, g.tile * 0.045);
    var carry = spacing / 2;
    for (var i = 0; i < pts.length - 1; i++) {
      final a = pts[i], b = pts[i + 1];
      final len = (b - a).distance;
      if (len == 0) continue;
      var d = carry;
      while (d < len) {
        c.drawCircle(Offset.lerp(a, b, d / len)!, r, dot);
        d += spacing;
      }
      carry = d - len;
    }
    // Arrow head at the end.
    final end = pts.last;
    var prev = pts[pts.length - 2];
    if ((end - prev).distance == 0 && pts.length > 2) prev = pts[pts.length - 3];
    final dir = end - prev;
    if (dir.distance == 0) return;
    final u = dir / dir.distance;
    final n = Offset(-u.dy, u.dx);
    final s = math.max(7.0, g.tile * 0.16);
    final tip = end + u * s * 0.6;
    final path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo((end - u * s * 0.6 + n * s * 0.6).dx, (end - u * s * 0.6 + n * s * 0.6).dy)
      ..lineTo((end - u * s * 0.6 - n * s * 0.6).dx, (end - u * s * 0.6 - n * s * 0.6).dy)
      ..close();
    c.drawPath(path.shift(Palette.misregister), Paint()..color = Palette.tomato);
    c.drawPath(path, dot);
  }

  // --------------------------------------------------------------- standing

  void _paintStanding(Canvas c) {
    final items = <(double, void Function())>[];
    final active = engine.activeTables.toSet();
    for (var y = 0; y < layout.height; y++) {
      for (var x = 0; x < layout.width; x++) {
        final p = Pos(x, y);
        final bottom = g.cellRect(p).bottom;
        switch (layout.cellAt(p)) {
          case Cell.planter:
            items.add((bottom, () => _planter(c, p)));
          case Cell.hatch:
            items.add((bottom, () => _counter(c, p, 'hatch', engine.hatchCounter)));
          case Cell.dessertBar:
            items.add((bottom, () => _counter(c, p, 'dessert_bar', engine.barCounter)));
          case Cell.table:
            items.add((bottom, () => _table(c, p, active.contains(p))));
          case Cell.floor:
          case Cell.puddle:
            break;
        }
      }
    }
    final cup = engine.cupCell;
    if (cup != null) {
      final r = g.cellRect(cup);
      items.add((r.center.dy + r.height * 0.3, () => _cup(c, cup)));
    }
    if (engine.cat != null) {
      final at = _catCenter();
      items.add((at.dy + g.tileH * 0.3, () => _cat(c, at)));
    }
    final jc = _junoCenter;
    items.add((jc.dy + g.tileH * 0.3, () => _juno(c, jc)));
    items.sort((a, b) => a.$1.compareTo(b.$1));
    for (final it in items) {
      it.$2();
    }
  }

  void _planter(Canvas c, Pos p) {
    _sprite(c, 'planter', _standingRect(p), fallback: () {
      final r = g.cellRect(p).deflate(g.tile * 0.08);
      c.drawRect(r, Paint()..color = Palette.leaf);
    });
  }

  void _counter(Canvas c, Pos p, String sprite, List<Plate> plates) {
    final dst = _standingRect(p);
    _sprite(c, sprite, dst, fallback: () {
      final r = g.cellRect(p);
      c.drawRect(Rect.fromLTRB(r.left + 2, r.top - g.tile * 0.3, r.right - 2, r.bottom - 2),
          Paint()..color = sprite == 'hatch' ? Palette.ink : Palette.tomato);
    });
    for (final (o, plate) in _platePositions(p, plates)) {
      final s = g.tile * 0.4;
      final plateRect = Rect.fromCenter(center: o - Offset(0, s * 0.3), width: s, height: s);
      _sprite(c, 'plate', plateRect, fallback: () {
        c.drawOval(Rect.fromCenter(center: o, width: s, height: s * 0.45), Paint()..color = Palette.paper);
      });
      final dish = Sprites.dish(plate.dish);
      if (dish != null) {
        final d = Rect.fromCenter(center: o - Offset(0, s * 0.42), width: s * 0.78, height: s * 0.78);
        c.drawImageRect(dish, Rect.fromLTWH(0, 0, 96, 96), d, _img);
      }
    }
  }

  /// Where each plate rests on a counter (bottom-centre of the plate).
  List<(Offset, Plate)> _platePositions(Pos p, List<Plate> plates) {
    if (plates.isEmpty) return const [];
    final dst = _standingRect(p);
    final y = dst.top + 150 * px;
    final s = g.tile * 0.4;
    final avail = g.tile * 1.5;
    final n = plates.length;
    final step = n == 1 ? 0.0 : math.min(s * 0.95, (avail - s) / (n - 1));
    var x0 = dst.center.dx - step * (n - 1) / 2;
    // Keep the row (and its tags) on the board when the counter is at an edge.
    final minX = g.origin.dx + s * 0.55;
    final maxX = g.origin.dx + g.tile * layout.width - s * 0.55 - step * (n - 1);
    x0 = x0.clamp(minX, math.max(minX, maxX));
    return [for (var i = 0; i < n; i++) (Offset(x0 + step * i, y), plates[i])];
  }

  /// Top-left of the table sprite for table cell [p].
  Rect _tableRect(Pos p) => _standingRect(p);

  /// Where a guest's bottom-centre sits (table.png (96,150)).
  Offset _seat(Pos p) {
    final t = _tableRect(p);
    return Offset(t.left + 96 * px, t.top + 150 * px);
  }

  void _table(Canvas c, Pos p, bool active) {
    final dst = _tableRect(p);
    final guest = active ? engine.guests[p] : null;
    if (guest != null) {
      final seat = _seat(p);
      var scale = 1.0;
      final since = fx.now - (fx.seatedAt[guest.tableNumber] ?? -9);
      if (!fx.reduceMotion && since < 0.26) {
        scale = 0.6 + 0.4 * Curves.easeOutBack.transform((since / 0.26).clamp(0, 1));
      }
      final w = 144 * px * scale, h = 168 * px * scale;
      final gr = Rect.fromLTWH(seat.dx - w / 2, seat.dy - h, w, h);
      _sprite(c, 'guest_${guest.tableNumber % 6}', gr, fallback: () {
        c.drawCircle(Offset(seat.dx, seat.dy - h * 0.45), w * 0.3, Paint()..color = Palette.plum);
      });
      if (guest.vip) {
        _sprite(c, 'vip_bowtie', gr, fallback: () {
          c.drawCircle(Offset(seat.dx, seat.dy - h * 0.3), w * 0.08, Paint()..color = Palette.butter);
        });
      }
    }
    _sprite(c, active ? 'table' : 'table_reserved', dst, fallback: () {
      final r = g.cellRect(p);
      c.drawOval(Rect.fromCenter(center: r.center, width: r.width * 0.8, height: r.height * 0.55),
          Paint()..color = active ? Palette.paper : Palette.kraft);
    });
    if (guest != null && guest.state == GuestState.eating) {
      final dish = Sprites.dish(guest.dish);
      final s = g.tile * 0.36;
      final at = Offset(dst.left + 96 * px, dst.top + 150 * px);
      if (dish != null) {
        c.drawImageRect(dish, const Rect.fromLTWH(0, 0, 96, 96),
            Rect.fromCenter(center: at - Offset(0, s * 0.35), width: s, height: s), _img);
      } else {
        c.drawCircle(at, s * 0.3, Paint()..color = Palette.butter);
      }
    }
  }

  Offset _catCenter() {
    final at = engine.cat!;
    final from = fx.catFrom;
    final t = ((fx.now - fx.catHopAt) / 0.2).clamp(0.0, 1.0);
    if (from == null || fx.reduceMotion || t >= 1) return g.cellCenter(at);
    return Offset.lerp(g.cellCenter(from), g.cellCenter(at), Curves.easeOut.transform(t))!;
  }

  void _cat(Canvas c, Offset center) {
    final ground = center.dy + g.tileH * 0.28;
    final hop = fx.now - fx.catHopAt < 0.3;
    final at = engine.cat!;
    final left = fx.catFrom != null && fx.catFrom!.x > at.x;
    final w = 144 * px, h = 120 * px;
    final dst = Rect.fromLTWH(center.dx - 72 * px, ground - 112 * px, w, h);
    final img = Sprites.get('cat');
    if (img == null) {
      c.drawOval(Rect.fromCenter(center: center, width: g.tile * 0.4, height: g.tile * 0.3),
          Paint()..color = Palette.kraftDeep);
      return;
    }
    c.save();
    if (left) {
      c.translate(center.dx, 0);
      c.scale(-1, 1);
      c.translate(-center.dx, 0);
    }
    c.drawImageRect(img, Rect.fromLTWH(hop ? 144 : 0, 0, 144, 120), dst, _img);
    c.restore();
  }

  void _cup(Canvas c, Pos p) {
    final r = g.cellRect(p);
    final bob = fx.reduceMotion ? 0.0 : math.sin(fx.now * 4) * 2;
    final s = g.tile * 0.5;
    final dst = Rect.fromLTWH(r.center.dx - s / 2, r.center.dy + r.height * 0.3 - s * 0.9 + bob, s, s);
    _sprite(c, 'quick_cup', dst, fallback: () {
      c.drawRect(dst.deflate(s * 0.2), Paint()..color = Palette.tomato);
    });
  }

  void _juno(Canvas c, Offset center) {
    final moving = engine.junoNext != null;
    final mp = engine.moveProgress;
    final bob = moving && !fx.reduceMotion ? -2 * math.sin(2 * math.pi * mp).abs() : 0.0;
    final ground = center.dy + g.tileH * 0.3 + bob;
    final frame = moving && mp >= 0.5 ? 1 : 0;
    final img = Sprites.get('juno_$apron') ?? Sprites.get('juno_teal');
    final dst = Rect.fromLTWH(center.dx - 60 * px, ground - 184 * px, 144 * px, 192 * px);
    // Soft ink shadow under her feet.
    c.drawOval(Rect.fromCenter(center: Offset(center.dx, center.dy + g.tileH * 0.3), width: g.tile * 0.42, height: g.tile * 0.12),
        Paint()..color = Palette.ink.withValues(alpha: 0.18));
    c.save();
    if (engine.facingLeft) {
      c.translate(center.dx, 0);
      c.scale(-1, 1);
      c.translate(-center.dx, 0);
    }
    if (img != null) {
      c.drawImageRect(img, Rect.fromLTWH(frame * 144.0, 0, 144, 192), dst, _img);
    } else {
      c.drawCircle(Offset(center.dx, ground - g.tile * 0.35), g.tile * 0.22, Paint()..color = Palette.ink);
    }
    // Plates carried on the tray (tray centre (108, 72) in the frame).
    final tray = Offset(dst.left + 108 * px, dst.top + 72 * px);
    final s = g.tile * 0.3;
    for (var i = 0; i < engine.tray.length; i++) {
      final dish = Sprites.dish(engine.tray[i].dish);
      final o = tray + Offset((i.isOdd ? -1 : 1) * s * 0.12, -s * 0.45 - i * s * 0.32);
      final r = Rect.fromCenter(center: o, width: s, height: s);
      if (dish != null) {
        c.drawImageRect(dish, const Rect.fromLTWH(0, 0, 96, 96), r, _img);
      } else {
        c.drawCircle(o, s * 0.3, Paint()..color = Palette.butter);
      }
    }
    c.restore();
  }

  void _paintArcs(Canvas c) {
    for (final a in fx.arcs) {
      final t = ((fx.now - a.start) / BoardFx.arcLife).clamp(0.0, 1.0);
      final o = Offset.lerp(a.from, a.to, t)! - Offset(0, g.tile * 0.8 * 4 * t * (1 - t));
      final s = g.tile * 0.32;
      final img = Sprites.dish(a.dish);
      final r = Rect.fromCenter(center: o, width: s, height: s);
      if (img != null) {
        c.drawImageRect(img, const Rect.fromLTWH(0, 0, 96, 96), r, _img);
      } else {
        c.drawCircle(o, s * 0.3, Paint()..color = Palette.butter);
      }
    }
  }

  // --------------------------------------------------------------- readable

  void _paintReadable(Canvas c) {
    final active = engine.activeTables;
    // Table numbers on every active table (front-right of the table top).
    for (final p in active) {
      final t = _tableRect(p);
      _chip(c, Offset(t.left + 150 * px, t.top + 196 * px), '${engine.tableNumberAt(p)}',
          fontSize: math.max(10, g.tile * 0.2));
    }
    // Plate tags on the counters.
    for (final (pos, plates) in [
      (layout.hatch, engine.hatchCounter),
      if (layout.dessertBar != null) (layout.dessertBar!, engine.barCounter),
    ]) {
      for (final (o, plate) in _platePositions(pos, plates)) {
        _chip(c, o + Offset(0, math.max(6, g.tile * 0.1)), '${plate.tableNumber}',
            fill: Palette.butter, ink: Palette.night, fontSize: math.max(10, g.tile * 0.19));
      }
    }
    // Order bubbles over waiting guests.
    for (final p in active) {
      final guest = engine.guests[p];
      if (guest == null || guest.state != GuestState.waiting) continue;
      _bubble(c, p, guest);
    }
    // Huff puffs.
    for (final pf in fx.puffs) {
      final t = ((fx.now - pf.start) / BoardFx.puffLife).clamp(0.0, 1.0);
      final grow = fx.reduceMotion ? 1.0 : 0.5 + 0.7 * Curves.easeOut.transform(t);
      final alpha = 1 - t;
      final fill = Paint()..color = Palette.paper.withValues(alpha: 0.95 * alpha);
      final line = Paint()
        ..color = Palette.plum.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      for (final (dx, dy, rr) in const [(-0.22, 0.0, 0.2), (0.2, -0.05, 0.22), (0.0, -0.2, 0.24), (0.02, 0.1, 0.18)]) {
        final o = pf.at + Offset(dx, dy) * g.tile * grow;
        c.drawCircle(o, rr * g.tile * grow, fill);
        c.drawCircle(o, rr * g.tile * grow, line);
      }
    }
  }

  void _bubble(Canvas c, Pos p, Guest guest) {
    final seat = _seat(p);
    final guestTop = seat.dy - 168 * px;
    final r = (g.tile * 0.3).clamp(13.0, 19.0);
    // Tucked against the guest's head, up and to the right, so it doesn't
    // cover the tables two rows up.
    // On the right-most column the bubble goes to the left (stays on board).
    final side = p.x >= layout.width - 1 ? -1.0 : 1.0;
    final center = Offset(seat.dx + side * g.tile * 0.36, guestTop + r * 0.35);
    final tip = Offset(center.dx - side * (r + 3), center.dy + r + 1);
    final frac = guest.patienceFraction;
    final low = frac < 0.25;
    final half = frac < 0.5;
    c.save();
    if (low && !fx.reduceMotion) {
      final a = math.sin(fx.now * 18) * 0.12;
      c.translate(tip.dx, tip.dy);
      c.rotate(a);
      c.translate(-tip.dx, -tip.dy);
    }
    // Tail pointing at the guest.
    final tail = Path()
      ..moveTo(center.dx - side * r * 0.85, center.dy + r * 0.3)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(center.dx - side * r * 0.3, center.dy + r * 0.85)
      ..close();
    final paper = Paint()..color = Palette.paper;
    final ink = Paint()
      ..color = Palette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    c.drawPath(tail, paper);
    c.drawPath(tail, ink);
    c.drawCircle(center, r, paper);
    if (guest.vip) {
      c.drawCircle(
          center,
          r - 1,
          Paint()
            ..color = Palette.butter
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.5);
    }
    c.drawCircle(center, r, ink);
    // Dish icon.
    final dish = Sprites.dish(guest.dish);
    final ir = Rect.fromCenter(center: center, width: r * 1.35, height: r * 1.35);
    if (dish != null) {
      c.drawImageRect(dish, const Rect.fromLTWH(0, 0, 96, 96), ir, _img);
    } else {
      c.drawCircle(center, r * 0.4, Paint()..color = Palette.kraftDeep);
    }
    // Patience ring: track, then the part left (empties clockwise from 12).
    final ringR = r + 3.5;
    final ringRect = Rect.fromCircle(center: center, radius: ringR);
    c.drawCircle(
        center,
        ringR,
        Paint()
          ..color = Palette.paper.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);
    c.drawArc(
        ringRect,
        -math.pi / 2,
        2 * math.pi * frac,
        false,
        Paint()
          ..color = low ? Palette.tomato : Palette.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.butt);
    if (half) {
      // Dashed outline (never colour alone).
      final dashPaint = Paint()
        ..color = Palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4;
      final outer = Rect.fromCircle(center: center, radius: ringR + 3.2);
      const n = 14;
      for (var i = 0; i < n; i++) {
        c.drawArc(outer, i * 2 * math.pi / n, math.pi / n, false, dashPaint);
      }
    }
    // Table number chip (bottom-right) and "!" (top-left) when low.
    _chip(c, center + Offset(r * 0.95, r * 0.75), '${guest.tableNumber}',
        fill: Palette.ink, ink: Palette.paper, fontSize: math.max(10, r * 0.7), edge: Palette.ink);
    if (low) {
      final o = center + Offset(-r * 0.95, -r * 0.8);
      c.drawCircle(o + Palette.misregister, r * 0.48, Paint()..color = Palette.ink);
      c.drawCircle(o, r * 0.48, Paint()..color = Palette.tomato);
      final tp = _text(
          '!',
          TextStyle(
              fontFamily: 'Bricolage',
              fontWeight: FontWeight.w800,
              fontSize: r * 0.75,
              height: 1.0,
              color: Palette.paper));
      tp.paint(c, o - Offset(tp.width / 2, tp.height / 2));
    }
    c.restore();
  }

  void _paintFloats(Canvas c) {
    for (final f in fx.floats) {
      final life = fx.reduceMotion ? BoardFx.floatLifeStill : BoardFx.floatLife;
      final t = ((fx.now - f.start) / life).clamp(0.0, 1.0);
      final rise = fx.reduceMotion ? 0.0 : 24 * Curves.easeOutCubic.transform(t);
      final alpha = fx.reduceMotion ? 1.0 : (t < 0.6 ? 1.0 : 1 - (t - 0.6) / 0.4);
      c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, alpha));
      final at = f.at - Offset(0, rise);
      switch (f.kind) {
        case FloatKind.beans:
          _chip(c, at, f.text, fill: Palette.butter, ink: Palette.night, fontSize: 15);
        case FloatKind.cat:
          _chip(c, at, f.text, fontSize: 13);
        case FloatKind.huff:
          _chip(c, at, f.text, ink: Palette.plum, edge: Palette.plum, fontSize: 13);
      }
      c.restore();
    }
  }

  void _paintVignette(Canvas c, Size size) {
    final rect = Offset.zero & size;
    final band = math.min(size.width, size.height) * 0.12;
    c.save();
    c.clipRect(rect);
    c.drawRect(
        rect.deflate(-band * 0.2),
        Paint()
          ..color = Palette.tomato.withValues(alpha: 0.06 * 2)
          ..style = PaintingStyle.stroke
          ..strokeWidth = band
          ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, band * 0.4));
    c.restore();
  }

  @override
  bool shouldRepaint(BoardPainter old) => true;
}
