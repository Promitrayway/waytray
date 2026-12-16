import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../data/layouts.dart';
import '../data/shifts.dart';
import '../data/terraces.dart';
import '../engine/config.dart';
import '../engine/engine.dart';
import '../engine/events.dart';
import '../game/shift_view.dart';
import '../routes.dart';
import '../state/progress_store.dart';
import '../theme/palette.dart';
import '../widgets/app_scope.dart';
import 'shift/break_room.dart';
import 'shift/receipt_view.dart';

/// A sitting (GDD §3.4–3.6): plays any campaign, Daily Board or Night
/// Service config, pauses into the Break Room, records the result and shows
/// the Receipt.
class ShiftScreen extends StatefulWidget {
  const ShiftScreen({super.key, required this.args});

  final ShiftArgs args;

  @override
  State<ShiftScreen> createState() => ShiftScreenState();
}

class ShiftScreenState extends State<ShiftScreen> with WidgetsBindingObserver {
  late ShiftConfig _config;
  late ShiftEngine _engine;
  final GlobalKey<ShiftViewState> _viewKey = GlobalKey();
  bool _paused = false;
  bool _over = false;
  ShiftResult? _result;
  RecordOutcome? _outcome;
  int _run = 0;

  /// Set once a button sent the player off this screen: later taps (a double
  /// tap on the Receipt or the Break Room) do nothing.
  bool _leaving = false;

  /// "Again" / "Restart" in progress (Night Service awaits a new seed).
  bool _restarting = false;

  /// The running engine.
  @visibleForTesting
  ShiftEngine get engine => _engine;

  /// The board view (geometry, fast-forward).
  @visibleForTesting
  ShiftViewState? get view => _viewKey.currentState;

  /// Runs the sitting [seconds] ahead at once.
  @visibleForTesting
  void debugFastForward(double seconds) => _viewKey.currentState?.fastForward(seconds);

  ProgressStore get _progress => AppScope.read(context).progress;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start(widget.args.config);
    Sound.startMusic();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Sound.setRush(false);
    Sound.setDucked(false);
    Sound.stopMusic();
    super.dispose();
  }

  void _start(ShiftConfig config) {
    _config = config;
    _engine = ShiftEngine(config, layoutById(config.layoutId), upgrades: _progress.upgrades);
    _paused = false;
    _over = false;
    _result = null;
    _outcome = null;
    _run++;
    Sound.setRush(false);
    Sound.setDucked(false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) _pause();
  }

  void _pause() {
    if (_paused || _over || !mounted) return;
    setState(() => _paused = true);
    Sound.setDucked(true);
  }

  void _resume() {
    if (!_paused) return;
    setState(() => _paused = false);
    Sound.setDucked(false);
  }

  void _onEvent(ShiftEvent e) {
    if (e is ShiftOver) _finish();
  }

  Future<void> _finish() async {
    if (_over) return;
    final run = _run;
    final result = _engine.result();
    setState(() {
      _over = true;
      _result = result;
    });
    final outcome = await _progress.recordShift(_config, result);
    if (!mounted || run != _run) return;
    final good = outcome.won || (_config.mode == ShiftMode.lateRush && outcome.newBest);
    Sound.play(good ? Sfx.win : Sfx.lose);
    setState(() => _outcome = outcome);
  }

  Future<void> _again() async {
    if (_leaving || _restarting) return;
    _restarting = true;
    try {
      var config = _config;
      if (config.mode == ShiftMode.lateRush) {
        config = await _progress.startNightService(config.terraceIndex);
        if (!mounted || _leaving) return;
      }
      setState(() => _start(config));
    } finally {
      _restarting = false;
    }
  }

  /// The next sitting runs on this same screen (like "Again"): replacing the
  /// route would let the old screen's dispose stop the new sitting's music.
  void _next() {
    if (_leaving || _restarting || _outcome == null || _config.number >= kShiftCount) return;
    setState(() => _start(shiftConfig(_config.number + 1)));
  }

  /// Claims the one exit from this screen; false when one is already under way.
  bool _leave() {
    if (_leaving || _restarting || !mounted) return false;
    _leaving = true;
    return true;
  }

  void _toPass() {
    if (!_leave()) return;
    Navigator.of(context).pushNamedAndRemoveUntil(Routes.pass, (_) => false);
  }

  void _clockOut() {
    if (!_leave()) return;
    if (_config.mode == ShiftMode.campaign) {
      // Back onto a fresh Check Pad right above the Pass: never two pads on
      // the stack, and the pad shows this sitting's terrace.
      Navigator.of(context).pushNamedAndRemoveUntil(
        Routes.checkPad,
        (r) => r.settings.name == Routes.pass || r.isFirst,
        arguments: CheckPadArgs(_config.terraceIndex),
      );
    } else {
      Navigator.of(context).pushNamedAndRemoveUntil(Routes.pass, (_) => false);
    }
  }

  String get _sittingName => switch (_config.mode) {
        ShiftMode.campaign => '${kTerraces[_config.terraceIndex].name} · Level ${_config.number}',
        ShiftMode.special => 'Daily Challenge',
        _ => 'Night Service',
      };

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final reduce = AppScope.reduceMotion(context);
    final outcome = _outcome;
    final result = _result;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _leaving) return;
        if (_over) {
          if (_outcome != null) _toPass();
        } else if (_paused) {
          _resume();
        } else {
          _pause();
        }
      },
      child: Scaffold(
        backgroundColor: Palette.paper,
        body: Stack(children: [
          Positioned.fill(
            child: ShiftView(
              key: _viewKey,
              engine: _engine,
              onEvent: _onEvent,
              paused: _paused || _over,
              onPause: _pause,
              apron: scope.progress.apron,
            ),
          ),
          if (_paused && !_over)
            Positioned.fill(
              child: BreakRoom(
                sittingName: _sittingName,
                onResume: _resume,
                onRestart: _again,
                onClockOut: _clockOut,
              ),
            ),
          if (outcome != null && result != null)
            Positioned.fill(
              child: ReceiptView(
                key: ValueKey('receipt$_run'),
                config: _config,
                result: result,
                outcome: outcome,
                reduceMotion: reduce,
                onPass: _toPass,
                onAgain: _config.mode == ShiftMode.special ? null : _again,
                onNext: _config.mode == ShiftMode.campaign && outcome.won && _config.number < kShiftCount
                    ? _next
                    : null,
                nightBest: _config.mode == ShiftMode.lateRush ? scope.progress.nightBest(_config.terraceIndex) : 0,
              ),
            ),
        ]),
      ),
    );
  }
}
