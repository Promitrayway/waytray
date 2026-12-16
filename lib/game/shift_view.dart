import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../audio/sound.dart';
import '../data/terraces.dart';
import '../engine/engine.dart';
import '../engine/events.dart';
import '../engine/layout.dart';
import '../screens/shift/banners.dart';
import '../screens/shift/hud.dart';
import '../screens/shift/tray_strip.dart';
import '../widgets/app_scope.dart';
import 'board_input.dart';
import 'board_painter.dart';
import 'sprites.dart';

/// Builds a layer over the board. [geometry] maps cells to local rects of
/// the board area (the same Stack the overlay is placed in).
typedef BoardOverlayBuilder = Widget Function(BuildContext context, BoardGeometry geometry);

/// The playable board around an existing [ShiftEngine]: owns the frame
/// ticker (calls `advance` every frame unless [paused]), paints the terrace,
/// turns touches into paths/taps, shows banners and the tray strip, plays the
/// sound/haptic hooks for every event, and (when [showHud]) the HUD strip and
/// the Hot Streak bar. Used by the sitting screen and by First Day.
class ShiftView extends StatefulWidget {
  const ShiftView({
    super.key,
    required this.engine,
    this.onEvent,
    this.overlayBuilder,
    this.paused = false,
    this.showHud = true,
    this.onPause,
    this.inputEnabled = true,
    this.apron = 'teal',
  });

  final ShiftEngine engine;

  /// Every engine event, after the view reacted to it (sound, banner, fx).
  final ValueChanged<ShiftEvent>? onEvent;

  /// Extra layer over the board (tutorial ghost finger, highlights).
  final BoardOverlayBuilder? overlayBuilder;

  /// Freezes the simulation and every board animation.
  final bool paused;
  final bool showHud;

  /// HUD pause button.
  final VoidCallback? onPause;
  final bool inputEnabled;

  /// Worn apron id (`juno_<apron>.png`).
  final String apron;

  @override
  State<ShiftView> createState() => ShiftViewState();
}

class ShiftViewState extends State<ShiftView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier(0);
  BoardFx _fx = BoardFx();
  Duration _last = Duration.zero;
  bool _ready = Sprites.ready;
  BoardGeometry? _geometry;
  BannerKind? _banner;
  double _bannerAt = -9;
  int _lastClock = -1;
  DateTime _lastDraw = DateTime.fromMillisecondsSinceEpoch(0);

  /// The board's layout of the last frame (null before the first layout).
  BoardGeometry? get geometry => _geometry;

  /// Board-local rect of a cell's floor footprint.
  Rect? cellRect(Pos p) => _geometry?.cellRect(p);

  /// Board-local centre of Juno (interpolated).
  Offset? get junoCenter => _geometry?.lerpCenter(widget.engine.juno, widget.engine.junoNext, widget.engine.moveProgress);

  /// Repaints every frame (listen to drive an overlay).
  Listenable get frames => _frame;

  ShiftEngine get _engine => widget.engine;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    if (!_ready) {
      Sprites.load().then((_) {
        if (!mounted) return;
        setState(() => _ready = true);
        _syncTicker();
      });
    }
    _syncTicker();
  }

  @override
  void didUpdateWidget(ShiftView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.engine != widget.engine) {
      _fx = BoardFx();
      _banner = null;
      _lastClock = -1;
    }
    _syncTicker();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _syncTicker() {
    final run = _ready && !widget.paused;
    if (run && !_ticker.isActive) {
      _last = Duration.zero; // restart with a zero delta: no time jump
      _ticker.start();
    } else if (!run && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _fx.now += math.min(dt, ShiftEngine.maxFrameDt);
    _handle(_engine.advance(dt));
    _afterStep();
  }

  /// Runs the engine [seconds] ahead at once (tests, tutorial skips). Events
  /// are handled exactly like live ones.
  void fastForward(double seconds) {
    var left = seconds;
    while (left > 0 && !_engine.isOver) {
      final dt = math.min(left, ShiftEngine.maxFrameDt);
      left -= dt;
      _fx.now += dt;
      _handle(_engine.advance(dt));
    }
    _afterStep();
  }

  void _afterStep() {
    _fx.update(_engine);
    final left = _engine.timeLeft;
    if (widget.showHud && left != null && !_engine.isOver) {
      final s = left.ceil();
      if (s != _lastClock && s <= 10 && s > 0 && _lastClock != -1) Sound.play(Sfx.tap);
      _lastClock = s;
    }
    _frame.value++;
  }

  void _raise(BannerKind k) {
    _banner = k;
    _bannerAt = _fx.now;
  }

  void _handle(List<ShiftEvent> events) {
    final g = _geometry;
    for (final e in events) {
      switch (e) {
        case GuestArrived(:final tableNumber):
          _fx.seatedAt[tableNumber] = _fx.now;
        case PlateReady():
          break;
        case PlatesPickedUp():
          Sound.play(Sfx.pickup);
          Haptics.light();
        case Delivered(:final table, :final beans, :final streak):
          Sound.play(Sfx.deliver);
          Haptics.light();
          if (streak >= 2) Sound.play(Sfx.streak, pitch: 1 + 0.06 * streak);
          if (streak == 5) _raise(BannerKind.hotStreak);
          if (g != null) {
            final seat = g.cellCenter(table) - Offset(0, g.tileH * 0.35);
            _fx.floats.add(FloatText(seat - Offset(0, g.tile * 0.9), '+$beans', _fx.now));
            final j = junoCenter;
            final dish = _engine.guests[table]?.dish;
            if (j != null && dish != null && !_fx.reduceMotion) {
              _fx.arcs.add(PlateArc(j - Offset(0, g.tile * 0.7), seat, dish, _fx.now));
            }
          }
        case Huffed(:final table):
          Sound.play(Sfx.huff);
          Haptics.medium();
          if (g != null) {
            final at = g.cellCenter(table) - Offset(0, g.tile * 0.5);
            _fx.puffs.add(Puff(at, _fx.now));
            _fx.floats.add(FloatText(at - Offset(0, g.tile * 0.5), 'hmph…', _fx.now, kind: FloatKind.huff));
          }
        case CatBump():
          Sound.play(Sfx.cat);
          final j = junoCenter;
          if (g != null && j != null) {
            _fx.floats.add(FloatText(j - Offset(0, g.tile * 1.05), 'mrrp!', _fx.now, kind: FloatKind.cat));
          }
        case CupSpawned():
          break;
        case CupTaken():
          Sound.play(Sfx.cup);
          _raise(BannerKind.quickCup);
        case RushStarted():
          Sound.play(Sfx.bus);
          Sound.setRush(true);
          _raise(BannerKind.tourBus);
        case RushEnded():
          Sound.setRush(false);
        case ShiftOver():
          Sound.setRush(false);
      }
      widget.onEvent?.call(e);
    }
  }

  void _onDrawCell() {
    final now = DateTime.now();
    if (now.difference(_lastDraw).inMilliseconds >= 120) {
      _lastDraw = now;
      Sound.play(Sfx.draw);
    }
    _frame.value++;
  }

  void _onTap(Pos target, bool routed) {
    if (routed) Haptics.selection();
    _frame.value++;
  }

  @override
  Widget build(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    final reduce = (scope != null && AppScope.reduceMotion(context)) || MediaQuery.disableAnimationsOf(context);
    _fx.reduceMotion = reduce;
    final terrace = Sprites.terraces[_engine.config.terraceIndex.clamp(0, kTerraces.length - 1)];
    final top = MediaQuery.paddingOf(context).top;

    return Column(children: [
      if (widget.showHud) ...[
        ListenableBuilder(
          listenable: _frame,
          builder: (_, _) => ShiftHud(engine: _engine, onPause: widget.onPause, reduceMotion: reduce),
        ),
        ListenableBuilder(listenable: _frame, builder: (_, _) => StreakBar(engine: _engine)),
      ] else
        SizedBox(height: top),
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          final geo = BoardGeometry.fit(box.biggest, cols: _engine.layout.width, rows: _engine.layout.height);
          _geometry = geo;
          return Stack(key: const ValueKey('board'), clipBehavior: Clip.none, children: [
            Positioned.fill(
              child: BoardInput(
                engine: _engine,
                geometry: geo,
                enabled: widget.inputEnabled && !widget.paused && !_engine.isOver,
                onDrawCell: _onDrawCell,
                onTap: _onTap,
                child: Semantics(
                  label: 'Game board. Draw a line from Juno, or tap a table or the hatch.',
                  // The board repaints every frame: keep it on its own layer.
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _ready
                          ? BoardPainter(
                              engine: _engine,
                              geometry: geo,
                              fx: _fx,
                              terrace: terrace,
                              apron: widget.apron,
                              repaint: _frame,
                            )
                          : null,
                      size: Size.infinite,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 4,
              child: ListenableBuilder(
                listenable: _frame,
                builder: (_, _) => _banner == null
                    ? const SizedBox.shrink()
                    : Center(
                        child: ShiftBanner(kind: _banner!, age: _fx.now - _bannerAt, reduceMotion: reduce),
                      ),
              ),
            ),
            if (widget.overlayBuilder != null) Positioned.fill(child: widget.overlayBuilder!(context, geo)),
          ]);
        }),
      ),
      ListenableBuilder(
        listenable: _frame,
        builder: (_, _) => TrayStrip(engine: _engine, reduceMotion: reduce),
      ),
    ]);
  }
}
