import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../data/layouts.dart';
import '../data/shifts.dart';
import '../engine/config.dart';
import '../engine/engine.dart';
import '../engine/events.dart';
import '../engine/layout.dart';
import '../game/board_input.dart';
import '../game/shift_view.dart';
import '../routes.dart';
import '../theme/palette.dart';
import '../widgets/app_scope.dart';
import '../widgets/paper.dart';
import 'first_day/coach_overlay.dart';
import 'first_day/step_slip.dart';

/// First Day (GDD §3.7): a guided mini sitting on bakery_a with tables 1 and
/// 2, no timer and no huffs. Six steps, each a printed step card above the
/// board, a tomato ring round the target and a ghost finger tracing the
/// gesture. Steps move on when the player does the thing.
class FirstDayScreen extends StatefulWidget {
  const FirstDayScreen({super.key});

  @override
  State<FirstDayScreen> createState() => FirstDayScreenState();
}

class FirstDayScreenState extends State<FirstDayScreen> with WidgetsBindingObserver {
  static const int steps = 6;

  /// Juno begins a few cells below the hatch so step 1 has a line to draw.
  static const Pos junoStart = Pos(3, 4);

  /// A Hot Streak needs the next delivery within this many seconds.
  static const double streakGap = ShiftEngine.streakWindow;

  /// Beat between a finished step and the next card.
  static const double beat = 0.6;

  static const ShiftConfig config = ShiftConfig(
    number: 0,
    terraceIndex: 0,
    layoutId: 'bakery_a',
    tables: 2,
    arrive: 60,
    patience: 30,
    length: 0,
    rushAt: [],
    cat: false,
    cup: false,
    vip: 0,
    seed: 101,
    mode: ShiftMode.tutorial,
  );

  static const _lines = [
    'Draw a line from Juno to the hatch.',
    'Now draw to table 1.',
    'Tap a table to walk there too.',
    'Fast deliveries make a Hot Streak.',
    'Watch the patience ring. Three upset guests end the level.',
    'Ready for Level 1?',
  ];

  late final ShiftEngine _engine;
  final GlobalKey<ShiftViewState> _viewKey = GlobalKey();
  int _step = 1;
  int _attempt = 1;
  double _stepStart = 0;
  double? _firstServeAt;
  int? _queued;
  double _queuedAt = 0;
  bool _paused = false;
  bool _leaving = false;
  String _hintKey = '';
  double _hintStart = 0;

  /// Current step 1..6.
  @visibleForTesting
  int get step => _step;

  /// Attempt at step 4 (1, or 2 after "Close! Try again quicker.").
  @visibleForTesting
  int get attempt => _attempt;

  @visibleForTesting
  ShiftEngine get engine => _engine;

  @visibleForTesting
  ShiftViewState? get view => _viewKey.currentState;

  /// Runs the board [seconds] ahead at once (events handled as live).
  @visibleForTesting
  void debugFastForward(double seconds) => _viewKey.currentState?.fastForward(seconds);

  Layout get _layout => _engine.layout;
  Pos get _table1 => _layout.tables[0];
  Pos get _table2 => _layout.tables[1];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _engine = ShiftEngine(config, layoutById(config.layoutId));
    _engine.juno = junoStart;
    _engine.spawnGuest(1, plateReady: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) _pause();
  }

  void _pause() {
    if (_paused || _leaving || !mounted) return;
    setState(() => _paused = true);
  }

  void _resume() {
    if (!_paused) return;
    Sound.play(Sfx.tap);
    setState(() => _paused = false);
  }

  // ---- steps

  void _onEvent(ShiftEvent e) {
    if (_queued != null || _leaving) return;
    switch (_step) {
      case 1:
        if (e is PlatesPickedUp) _queue(2);
      case 2:
        if (e is Delivered && e.tableNumber == 1) _queue(3);
      case 3:
        if (e is Delivered && e.tableNumber == 2) _queue(4);
      case 4:
        if (e is! Delivered) return;
        final first = _firstServeAt;
        if (first == null) {
          _firstServeAt = _engine.time;
        } else if (_engine.time - first > streakGap + 1e-9 && _attempt == 1) {
          _attempt = 2;
          _queue(4);
        } else {
          _queue(5);
        }
    }
  }

  void _queue(int next) {
    _queued = next;
    _queuedAt = _engine.time + beat;
  }

  /// Board frame clock: due step changes, and step 5's display-only drain.
  void _onFrame() {
    final q = _queued;
    if (q != null && _engine.time >= _queuedAt - 1e-9) _go(q);
    if (_step == 5) {
      final g = _engine.guests[_table1];
      if (g != null) {
        final k = ((_engine.time - _stepStart) / 3).clamp(0.0, 1.0);
        g.patienceLeft = g.patience * (1 - 0.7 * k);
      }
    }
  }

  void _go(int next) {
    if (!mounted) return;
    setState(() {
      _step = next;
      _queued = null;
      _stepStart = _engine.time;
      _firstServeAt = null;
    });
    switch (next) {
      case 3:
        _engine.spawnGuest(2, plateReady: true);
      case 4:
        _engine.spawnGuest(1, plateReady: true);
        _engine.spawnGuest(2, plateReady: true);
      case 5:
        _engine.spawnGuest(1);
        // Nothing cooks: the guest only shows the ring this step.
        _engine.guests[_table1]?.cookLeft = double.infinity;
        Sound.play(Sfx.tap);
      case 6:
        Sound.play(Sfx.win);
    }
  }

  void _gotIt() {
    if (_step != 5 || _queued != null) return;
    Sound.play(Sfx.tap);
    _go(6);
  }

  /// "Skip Tutorial", "Back to Home" and "Play Level 1" all mark the
  /// day done.
  Future<void> _finish({bool serve = false}) async {
    if (_leaving) return;
    setState(() => _leaving = true);
    Sound.play(serve ? Sfx.stamp : Sfx.tap);
    final nav = Navigator.of(context);
    await AppScope.read(context).progress.markFirstDayDone();
    if (!mounted) return;
    if (serve) {
      nav.pushNamedAndRemoveUntil(Routes.pass, (_) => false);
      nav.pushNamed(Routes.shift, arguments: ShiftArgs(shiftConfig(1)));
    } else {
      // GDD §4: Back / Skip → the Pass (also when opened from the Staff Room).
      nav.pushNamedAndRemoveUntil(Routes.pass, (_) => false);
    }
  }

  // ---- what the overlay points at

  CoachHint _hint(BoardGeometry g) {
    if (_queued != null || _leaving) return CoachHint.none;
    final e = _engine;
    final walking = e.junoNext != null || e.path.isNotEmpty;
    final trayTables = [for (final p in e.tray) p.table];
    final hatch = _layout.hatch;
    late final List<Pos> rings;
    List<Pos>? drawTo;
    Pos? tap;
    var phase = 0;
    switch (_step) {
      case 1:
        rings = [hatch];
        drawTo = [hatch];
      case 2:
        rings = [_table1];
        drawTo = [_table1];
      case 3:
        if (trayTables.contains(_table2)) {
          phase = 1;
          rings = [_table2];
          tap = _table2;
        } else {
          rings = [hatch];
          tap = hatch;
        }
      case 4:
        if (trayTables.isEmpty) {
          rings = e.hatchCounter.isEmpty ? const [] : [hatch];
          drawTo = e.hatchCounter.isEmpty ? null : [hatch];
        } else {
          phase = trayTables.length;
          rings = [for (final t in [_table1, _table2]) if (trayTables.contains(t)) t];
          drawTo = rings;
        }
      case 5:
        rings = [_table1];
      default:
        rings = const [];
    }

    final key = '$_step/$_attempt/$phase/${walking ? 'w' : ''}';
    if (key != _hintKey) {
      _hintKey = key;
      _hintStart = e.time;
    }

    final ringRects = [for (final p in rings) objectRect(g, p, bubble: p != _layout.hatch)];
    if (walking) return CoachHint(rings: ringRects);
    if (tap != null) return CoachHint(rings: ringRects, tapAt: g.cellCenter(tap));
    if (drawTo != null) {
      var from = e.juno;
      final cells = <Pos>[from];
      for (final target in drawTo) {
        final r = _layout.routeTo(from, target);
        if (r == null || r.isEmpty) continue;
        cells.addAll(r);
        from = r.last;
      }
      if (cells.length >= 2) {
        return CoachHint(rings: ringRects, path: [for (final c in cells) g.cellCenter(c)]);
      }
    }
    return CoachHint(rings: ringRects);
  }

  // ---- build

  Widget _slip() {
    String? note;
    var noteColor = Palette.inkSoft;
    Widget? actions;
    switch (_step) {
      case 3:
        note = 'Pick up the plate, then tap table 2.';
      case 4:
        if (_attempt == 2) {
          note = 'Close! Try again quicker.';
          noteColor = Palette.plum;
        }
      case 5:
        actions = Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(width: 150, child: StampButton(label: 'Got it', onPressed: _gotIt, expand: true)),
        );
      case 6:
        actions = Wrap(
          spacing: 16,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 184,
              child: StampButton(
                  label: 'Play Level 1', onPressed: _leaving ? null : () => _finish(serve: true), expand: true),
            ),
            PrintedLink(label: 'Back to Home', onPressed: _leaving ? null : _finish),
          ],
        );
    }
    return StepSlip(
      key: ValueKey('slip$_step/$_attempt'),
      step: _step,
      steps: steps,
      line: _lines[_step - 1],
      note: note,
      noteColor: noteColor,
      actions: actions,
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduce = AppScope.reduceMotion(context);
    final apron = AppScope.of(context).progress.apron;
    final switchTime = Duration(milliseconds: reduce ? 120 : 220);

    final board = MediaQuery.removePadding(
      context: context,
      removeTop: true,
      child: ShiftView(
        key: _viewKey,
        engine: _engine,
        onEvent: _onEvent,
        paused: _paused || _leaving,
        showHud: false,
        inputEnabled: _step <= 4,
        apron: apron,
        overlayBuilder: (context, g) {
          final frames = _viewKey.currentState!.frames;
          return IgnorePointer(
            child: FrameHook(
              frames: frames,
              onFrame: _onFrame,
              child: CustomPaint(
                key: const ValueKey('coach'),
                size: Size.infinite,
                painter: CoachPainter(
                  repaint: frames,
                  hint: () => _hint(g),
                  clock: () => _engine.time - _hintStart,
                  tile: g.tile,
                  reduceMotion: reduce,
                ),
              ),
            ),
          );
        },
      ),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_paused) {
          _resume();
        } else {
          _pause();
        }
      },
      child: Scaffold(
        backgroundColor: Palette.paper,
        body: PaperBackground(
          child: Stack(children: [
            Column(children: [
              SafeArea(
                bottom: false,
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 8, 0),
                    child: Row(children: [
                      const Expanded(child: PrintedTitle('Tutorial')),
                      PrintedLink(label: 'Skip Tutorial', onPressed: _leaving ? null : _finish),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 184),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: AnimatedSwitcher(
                          duration: switchTime,
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeOutCubic,
                          layoutBuilder: (current, previous) => Stack(
                            alignment: Alignment.topCenter,
                            children: [...previous, ?current],
                          ),
                          transitionBuilder: (child, anim) {
                            final fade = FadeTransition(opacity: anim, child: child);
                            if (reduce) return fade;
                            return SlideTransition(
                              position: Tween(begin: const Offset(0, -0.08), end: Offset.zero).animate(anim),
                              child: fade,
                            );
                          },
                          child: _slip(),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
              Expanded(child: board),
            ]),
            if (_paused && !_leaving) Positioned.fill(child: _PauseNapkin(onResume: _resume, onSkip: _finish)),
          ]),
        ),
      ),
    );
  }
}

/// Shown when the app went to the background or on system back: a napkin
/// over the dimmed screen.
class _PauseNapkin extends StatelessWidget {
  const _PauseNapkin({required this.onResume, required this.onSkip});
  final VoidCallback onResume;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned.fill(
        child: GestureDetector(
          onTap: onResume,
          child: ColoredBox(color: Palette.night.withValues(alpha: 0.55)),
        ),
      ),
      Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Transform.rotate(
              angle: -0.012,
              child: Material(
                type: MaterialType.transparency,
                child: PaperBackground(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const PrintedTitle('Tutorial'),
                        const SizedBox(height: 20),
                        StampButton(label: 'Resume', onPressed: onResume, expand: true),
                        const SizedBox(height: 8),
                        Center(child: PrintedLink(label: 'Skip Tutorial', onPressed: onSkip)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
