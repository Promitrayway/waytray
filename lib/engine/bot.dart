// Human-limited bots, ported from docs/prototype/shift_sim.py (`bot_plan`,
// `play`). Used by tests and tool/tune_shifts.dart. Pure Dart.
import 'config.dart';
import 'engine.dart';
import 'layout.dart';
import 'rng.dart';

/// Human-limited player from docs/prototype/shift_sim.py (`bot_plan`/`play`).
///
/// Casual: re-plans every ~1.1 s (±20 %), goes to the nearest table it holds a
/// plate for, and 12 % of the time wanders to a random table instead.
/// Skilled: re-plans every ~0.4 s, serves the lowest patience first and grabs
/// more plates when a counter is ≤ 2 steps away. Both idle by the hatch.
/// The bot's own randomness never touches the engine's RNG.
class Bot {
  Bot({required this.skilled, required int seed})
      : _rnd = Rng(seed * 7 + (skilled ? 1 : 0));

  final bool skilled;
  final Rng _rnd;
  double _timer = 0;

  /// Night Service runs are cut here by [simulate].
  static const double lateCap = 600;

  double get _replan => skilled ? 0.4 : 1.1;

  /// Called every tick before `engine.advance(ShiftEngine.tick)`.
  void update(ShiftEngine engine, double dt) {
    _timer -= dt;
    if (_timer > 0) return;
    _timer = _replan * (0.8 + 0.4 * _rnd.next());
    var p = _plan(engine);
    if (!skilled && _rnd.next() < 0.12) {
      final tables = engine.activeTables;
      p = engine.layout.routeTo(engine.pathOrigin, tables[_rnd.nextInt(tables.length)]);
    }
    engine.setPath(p ?? const []);
  }

  /// Route to [target], walking around Biscuit when another way exists
  /// (players see the cat and steer round her).
  List<Pos>? _route(ShiftEngine e, Pos target) {
    final cat = e.cat;
    if (cat != null) {
      final goal = e.layout.isWalkable(target) ? (Pos p) => p == target : (Pos p) => p.isNextTo(target);
      final around = _bfsAvoiding(e.layout, e.pathOrigin, goal, cat);
      if (around != null) return around;
    }
    return e.layout.routeTo(e.pathOrigin, target);
  }

  static List<Pos>? _bfsAvoiding(Layout l, Pos from, bool Function(Pos) isGoal, Pos avoid) {
    final prev = <Pos, Pos?>{from: null};
    final q = <Pos>[from];
    for (var i = 0; i < q.length; i++) {
      final c = q[i];
      if (isGoal(c)) {
        final out = <Pos>[];
        var cur = c;
        while (cur != from) {
          out.add(cur);
          cur = prev[cur]!;
        }
        return out.reversed.toList();
      }
      for (final d in kDirs) {
        final n = Pos(c.x + d.x, c.y + d.y);
        if (n != avoid && !prev.containsKey(n) && l.isWalkable(n)) {
          prev[n] = c;
          q.add(n);
        }
      }
    }
    return null;
  }

  List<Pos>? _plan(ShiftEngine e) {
    if (e.tray.isNotEmpty) {
      final cands = [
        for (final p in e.tray)
          if (e.guests[p.table]?.state == GuestState.waiting) p.table,
      ];
      if (cands.isNotEmpty) {
        Pos best = cands.first;
        var bestCost = double.infinity;
        for (final t in cands) {
          final r = _route(e, t);
          final cost = skilled
              ? e.guests[t]!.patienceLeft + 0.3 * (r?.length ?? 0)
              : (r?.length ?? 99).toDouble();
          if (cost < bestCost) {
            bestCost = cost;
            best = t;
          }
        }
        final wantMore =
            (e.hatchCounter.isNotEmpty || e.barCounter.isNotEmpty) && e.tray.length < e.capacity;
        if (skilled && wantMore) {
          List<Pos>? near;
          for (final c in _counters(e)) {
            final r = _route(e, c);
            if (r != null && (near == null || r.length < near.length)) near = r;
          }
          if (near != null && near.length <= 2) return near;
        }
        return _route(e, best);
      }
    }
    for (final c in _counters(e)) {
      return _route(e, c);
    }
    // idle: wait by the main hatch
    return _route(e, e.layout.hatch);
  }

  /// Positions of counters holding plates, hatch first.
  Iterable<Pos> _counters(ShiftEngine e) sync* {
    if (e.hatchCounter.isNotEmpty) yield e.layout.hatch;
    final bar = e.layout.dessertBar;
    if (bar != null && e.barCounter.isNotEmpty) yield bar;
  }

  /// Plays [config] on [layout] to the end and returns the result. Night
  /// Service (untimed) runs stop at [lateCap] seconds if still going.
  static ShiftResult simulate(ShiftConfig config, Layout layout,
      {required bool skilled, Upgrades upgrades = Upgrades.none}) {
    final engine = ShiftEngine(config, layout, upgrades: upgrades);
    final bot = Bot(skilled: skilled, seed: config.seed);
    while (!engine.isOver && engine.time < lateCap - 1e-9) {
      bot.update(engine, ShiftEngine.tick);
      engine.advance(ShiftEngine.tick);
    }
    return engine.result();
  }
}
