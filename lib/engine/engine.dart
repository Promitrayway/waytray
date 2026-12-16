// The shift rules (GDD §2). Public names are final: other phases code against
// them. Pure Dart, no Flutter imports.
import 'dart:math' as math;

import 'config.dart';
import 'events.dart';
import 'layout.dart';
import 'rng.dart';

enum GuestState { waiting, eating }

/// A guest at a table (GDD §2.3).
class Guest {
  Guest({
    required this.table,
    required this.tableNumber,
    required this.patience,
    required this.vip,
    required this.dish,
    required this.dessert,
    required this.cookLeft,
  }) : patienceLeft = patience;

  final Pos table;
  final int tableNumber;
  final double patience;
  double patienceLeft;
  final bool vip;
  final Dish dish;
  final bool dessert;
  double cookLeft;
  double eatLeft = 0;
  GuestState state = GuestState.waiting;

  /// 1 = full patience, 0 = about to huff.
  double get patienceFraction => patience <= 0 ? 0 : (patienceLeft / patience).clamp(0, 1);
}

/// A plate on a counter or the tray.
class Plate {
  const Plate({required this.tableNumber, required this.table, required this.dish, required this.dessert});
  final int tableNumber;
  final Pos table;
  final Dish dish;
  final bool dessert;
}

/// Totals at the end of a sitting.
class ShiftResult {
  const ShiftResult({
    required this.beans,
    required this.served,
    required this.huffs,
    required this.bestStreak,
    required this.closedEarly,
    required this.rushBeans,
    required this.maxRushServed,
    required this.vipServed,
    required this.cupsTaken,
    required this.catBumps,
    required this.trayFilled,
    required this.seconds,
  });
  final int beans;
  final int served;
  final int huffs;
  final int bestStreak;
  final bool closedEarly;
  final int rushBeans;

  /// Most plates served inside one Tour Bus window.
  final int maxRushServed;
  final int vipServed;
  final int cupsTaken;
  final int catBumps;

  /// The tray reached capacity at least once.
  final bool trayFilled;

  /// Seconds on the floor (Night Service receipt).
  final double seconds;
}


/// Round half up (GDD §2.3 "Rounding").
int roundHalfUp(double x) => (x + 0.5).floor();

/// The whole shift simulation (GDD §2). Pure Dart; fixed 0.05 s ticks.
///
/// Drive it with [advance] using the real frame delta (it runs whole ticks
/// and carries the remainder); not calling [advance] is a pause. Read
/// [juno]/[junoNext]/[moveProgress], [guests], [hatchCounter], [barCounter],
/// [tray], [cat], [cupCell] to draw.
class ShiftEngine {
  ShiftEngine(this.config, this.layout, {this.upgrades = Upgrades.none})
      : juno = layout.start,
        _rng = Rng(config.seed) {
    patienceDrains = config.mode != ShiftMode.tutorial;
    for (final t in activeTables) {
      guests[t] = null;
    }
    _spawnCells = layout.reachableFromStart.toList()
      ..sort((a, b) => a.y != b.y ? a.y - b.y : a.x - b.x);
    _nextCup = config.cupFirst;
    if (config.cat) {
      final opts = _spawnCells.where((c) => c != juno).toList();
      if (opts.isNotEmpty) cat = opts[_rng.nextInt(opts.length)];
    }
  }

  static const double tick = 0.05;
  static const double streakWindow = 4.0;
  static const double rushLength = 12.0;
  static const int maxHuffs = 3;
  static const int maxPath = 40;

  /// Share of Harbor Deck orders cooked at the dessert bar.
  static const double dessertShare = 0.25;

  /// Base walking speed in cells per second.
  static const double baseSpeed = 3.0;

  /// Biscuit hops every this many seconds; a bump stops Juno this long.
  static const double catHopEvery = 1.5;
  static const double catStall = 1.0;

  /// Quick Cup boost length and multiplier.
  static const double cupLength = 6.0;
  static const double cupSpeed = 1.5;

  /// Night Service (GDD §3.11): a bus every 45 s, arrive ×0.97 every 15 s.
  static const double lateBusEvery = 45.0;
  static const double lateRampEvery = 15.0;
  static const double lateRampFactor = 0.97;
  static const double lateArriveFloor = 2.6;

  /// Longest real delta [advance] accepts at once (avoids a catch-up spiral).
  static const double maxFrameDt = 0.25;

  final ShiftConfig config;
  final Layout layout;
  final Upgrades upgrades;
  final Rng _rng;

  /// Seconds since the shift began.
  double time = 0;
  int beans = 0;
  int huffs = 0;
  int served = 0;
  int streak = 0;
  int bestStreak = 0;

  /// Seconds left in the current Hot Streak window (0 when none).
  double streakWindowLeft = 0;

  /// Juno's current cell and the cell being walked into (null when idle).
  Pos juno;
  Pos? junoNext;

  /// 0..1 progress from [juno] to [junoNext] (for interpolation).
  double moveProgress = 0;
  bool facingLeft = false;

  /// Seconds Juno is still stopped by Biscuit.
  double stallLeft = 0;

  /// Seconds of Quick Cup speed left.
  double cupActiveLeft = 0;
  Pos? cupCell;
  Pos? cat;

  /// Remaining planned cells (not including [juno]).
  final List<Pos> path = [];
  final List<Plate> tray = [];
  final List<Plate> hatchCounter = [];
  final List<Plate> barCounter = [];

  /// Guest per active table position (null = free).
  final Map<Pos, Guest?> guests = {};

  /// Tables that get guests this shift (first `config.tables` in reading order).
  List<Pos> get activeTables => layout.tables.take(config.tables).toList();

  int get capacity => upgrades.capacity;

  /// True while a Tour Bus is here (arrivals ×2, beans ×2).
  bool get isRush => _rushAt(time);

  /// Seconds left of the current Tour Bus (0 when none).
  double get rushLeft {
    final s = _rushStart(time);
    return s == null ? 0 : (s + rushLength - time).clamp(0, rushLength).toDouble();
  }

  bool get _timed => config.length > 0 && config.mode != ShiftMode.tutorial;

  /// Seconds left; null when untimed (Night Service, tutorial).
  double? get timeLeft =>
      _timed ? (config.length - time).clamp(0, double.infinity).toDouble() : null;
  bool get isOver => _over;
  bool get closedEarly => huffs >= maxHuffs;

  /// Tips multiplier the next delivery would get from the streak.
  double get streakMult => streak <= 0 ? 1 : (1 + 0.25 * (streak - 1)).clamp(1, 2).toDouble();

  /// Current mean seconds between guests (Night Service ramps this down).
  double get arriveMean {
    if (config.mode != ShiftMode.lateRush) return config.arrive;
    final steps = (time / lateRampEvery + 1e-9).floor();
    final a = config.arrive * math.pow(lateRampFactor, steps);
    return a < lateArriveFloor ? math.min(config.arrive, lateArriveFloor) : a;
  }

  /// Juno's current walking speed in cells per second.
  double get speed {
    var s = baseSpeed * upgrades.speedMult;
    if (layout.cellAt(juno) == Cell.puddle) s *= 0.5;
    if (cupActiveLeft > 0) s *= cupSpeed;
    return s;
  }

  /// Table number (1-based) of the table at [p], or 0 when [p] is no table.
  int tableNumberAt(Pos p) => layout.tables.indexOf(p) + 1;

  // ---- stats for the result
  int _rushBeans = 0;
  int _rushServed = 0;
  int _maxRushServed = 0;
  int _vipServed = 0;
  int _cupsTaken = 0;
  int _catBumps = 0;
  bool _trayFilled = false;

  // ---- internal clocks
  int _ticks = 0;
  double _acc = 0;
  bool _over = false;
  bool _wasRush = false;
  double _nextArrive = 1.0;
  double _catTimer = catHopEvery;
  late double _nextCup;
  double _lastServe = -99;
  late final List<Pos> _spawnCells;
  final List<ShiftEvent> _pending = [];

  int get catBumps => _catBumps;
  int get cupsTaken => _cupsTaken;
  int get vipServed => _vipServed;

  /// Advance by [dt] real seconds (runs whole 0.05 s ticks, carries the rest).
  /// Returns what happened, in order. dt ≤ 0 runs nothing; dt is clamped to
  /// [maxFrameDt].
  List<ShiftEvent> advance(double dt) {
    final events = <ShiftEvent>[..._pending];
    _pending.clear();
    if (_over || dt.isNaN || dt <= 0) return events;
    _acc += dt > maxFrameDt ? maxFrameDt : dt;
    while (_acc >= tick - 1e-9 && !_over) {
      _acc -= tick;
      _step(events);
    }
    if (_acc < 0) _acc = 0;
    return events;
  }

  double? _rushStart(double t) {
    if (config.mode == ShiftMode.lateRush) {
      final k = (t / lateBusEvery + 1e-9).floor();
      if (k < 1) return null;
      final s = k * lateBusEvery;
      return t < s + rushLength - 1e-9 ? s : null;
    }
    for (final r in config.rushAt) {
      if (r <= t + 1e-9 && t < r + rushLength - 1e-9) return r;
    }
    return null;
  }

  bool _rushAt(double t) => _rushStart(t) != null;

  void _step(List<ShiftEvent> ev) {
    _ticks++;
    time = _ticks * tick;
    if (cupActiveLeft > 0) cupActiveLeft = (cupActiveLeft - tick).clamp(0, cupLength).toDouble();
    final rush = isRush;
    if (rush && !_wasRush) {
      _rushServed = 0;
      ev.add(const RushStarted());
    } else if (!rush && _wasRush) {
      ev.add(const RushEnded());
    }
    _wasRush = rush;

    // (1) arrivals
    if (config.mode != ShiftMode.tutorial && time >= _nextArrive - 1e-9) {
      final free = [for (final t in activeTables) if (guests[t] == null) t];
      if (free.isNotEmpty) {
        final t = free[_rng.nextInt(free.length)];
        final vip = config.vip > 0 && _rng.next() < config.vip;
        final dessert = layout.dessertBar != null && _rng.next() < dessertShare;
        final dish = Dish.values[_rng.nextInt(Dish.values.length)];
        _seat(t, vip: vip, dessert: dessert, dish: dish, ev: ev);
      }
      final gap = arriveMean / (rush ? 2 : 1);
      _nextArrive = time + gap * (0.75 + 0.5 * _rng.next());
    }

    // guests: patience, cooking, huffs, eating
    for (final t in guests.keys.toList()) {
      final g = guests[t];
      if (g == null) continue;
      if (g.state == GuestState.waiting) {
        if (patienceDrains) g.patienceLeft -= tick;
        if (g.cookLeft > 0) {
          g.cookLeft -= tick;
          if (g.cookLeft <= 1e-9) {
            g.cookLeft = 0;
            final plate = Plate(tableNumber: g.tableNumber, table: t, dish: g.dish, dessert: g.dessert);
            (g.dessert ? barCounter : hatchCounter).add(plate);
            ev.add(PlateReady(g.tableNumber, dessert: g.dessert));
          }
        }
        if (patienceDrains && g.patienceLeft <= 1e-9) {
          g.patienceLeft = 0;
          huffs++;
          streak = 0;
          guests[t] = null;
          _removePlates(g.tableNumber);
          ev.add(Huffed(g.tableNumber, t, huffs: huffs));
        }
      } else {
        g.eatLeft -= tick;
        if (g.eatLeft <= 1e-9) guests[t] = null;
      }
    }

    // (2) Biscuit hops
    final c = cat;
    if (c != null) {
      _catTimer -= tick;
      if (_catTimer <= 1e-9) {
        _catTimer = catHopEvery;
        final opts = <Pos>[
          for (final d in kDirs)
            if (layout.isWalkable(Pos(c.x + d.x, c.y + d.y)) &&
                Pos(c.x + d.x, c.y + d.y) != juno &&
                Pos(c.x + d.x, c.y + d.y) != junoNext)
              Pos(c.x + d.x, c.y + d.y),
        ];
        if (opts.isNotEmpty) cat = opts[_rng.nextInt(opts.length)];
      }
    }

    // (3) Quick Cup
    if (config.cup && cupCell == null && time >= _nextCup - 1e-9) {
      final opts = [for (final p in _spawnCells) if (p != juno && p != cat) p];
      if (opts.isNotEmpty) {
        cupCell = opts[_rng.nextInt(opts.length)];
        ev.add(CupSpawned(cupCell!));
      }
    }

    // walking
    if (stallLeft > 0) {
      stallLeft -= tick;
      if (stallLeft <= 1e-9) stallLeft = 0;
    } else {
      if (junoNext == null && path.isNotEmpty) _startStep(ev);
      if (junoNext != null) {
        moveProgress += speed * tick;
        while (moveProgress >= 1 - 1e-9 && junoNext != null) {
          moveProgress -= 1;
          juno = junoNext!;
          junoNext = null;
          _arrived(ev);
          if (path.isNotEmpty) {
            _startStep(ev);
          } else {
            moveProgress = 0;
          }
        }
        if (moveProgress < 0) moveProgress = 0;
      }
    }
    _interact(ev);

    if (streakWindowLeft > 0) {
      streakWindowLeft = (_lastServe + streakWindow - time).clamp(0, streakWindow).toDouble();
    }

    if (huffs >= maxHuffs) {
      _finish(ev);
    } else if (_timed && time >= config.length - 1e-9) {
      _finish(ev);
    }
  }

  void _finish(List<ShiftEvent> ev) {
    if (_over) return;
    _over = true;
    path.clear();
    ev.add(ShiftOver(closedEarly: closedEarly));
  }

  /// Takes the next path cell as [junoNext], or stalls when Biscuit is there.
  void _startStep(List<ShiftEvent> ev) {
    final next = path.first;
    if (next == cat) {
      stallLeft = catStall;
      moveProgress = 0;
      _catTimer = 0;
      _catBumps++;
      ev.add(const CatBump());
      return;
    }
    path.removeAt(0);
    junoNext = next;
    if (next.x != juno.x) facingLeft = next.x < juno.x;
  }

  void _arrived(List<ShiftEvent> ev) {
    if (cupCell != null && cupCell == juno) {
      cupCell = null;
      cupActiveLeft = cupLength;
      _nextCup = time + config.cupGap;
      _cupsTaken++;
      ev.add(const CupTaken());
    }
    _interact(ev);
  }

  void _seat(Pos t,
      {required bool vip, required bool dessert, required Dish dish, required List<ShiftEvent> ev}) {
    final pat = config.patience * upgrades.patienceMult * (vip ? 0.7 : 1.0);
    final n = tableNumberAt(t);
    guests[t] = Guest(
      table: t,
      tableNumber: n,
      patience: pat,
      vip: vip,
      dish: dish,
      dessert: dessert,
      cookLeft: config.cook,
    );
    ev.add(GuestArrived(n, vip: vip));
  }

  void _removePlates(int tableNumber) {
    hatchCounter.removeWhere((p) => p.tableNumber == tableNumber);
    barCounter.removeWhere((p) => p.tableNumber == tableNumber);
    tray.removeWhere((p) => p.tableNumber == tableNumber);
  }

  void _interact(List<ShiftEvent> ev) {
    // pick up: hatch first, then the dessert bar; oldest first
    final picked = <int>[];
    void pick(Pos? counterPos, List<Plate> counter) {
      if (counterPos == null || !juno.isNextTo(counterPos)) return;
      while (counter.isNotEmpty && tray.length < capacity) {
        final p = counter.removeAt(0);
        tray.add(p);
        picked.add(p.tableNumber);
      }
    }

    pick(layout.hatch, hatchCounter);
    pick(layout.dessertBar, barCounter);
    if (picked.isNotEmpty) {
      final full = tray.length >= capacity;
      if (full) _trayFilled = true;
      ev.add(PlatesPickedUp(picked, trayFull: full));
    }

    // deliver
    for (final p in List<Plate>.of(tray)) {
      if (!juno.isNextTo(p.table)) continue;
      tray.remove(p);
      final g = guests[p.table];
      if (g == null || g.state != GuestState.waiting || g.tableNumber != p.tableNumber) continue;
      final frac = g.patience <= 0 ? 0.0 : (g.patienceLeft / g.patience).clamp(0.0, 1.0);
      if (time - _lastServe <= streakWindow + 1e-9) {
        streak++;
      } else {
        streak = 1;
      }
      if (streak > bestStreak) bestStreak = streak;
      _lastServe = time;
      streakWindowLeft = streakWindow;
      final rush = isRush;
      var tip = (10 + roundHalfUp(10 * frac)) * streakMult;
      if (g.vip) tip *= 2;
      if (rush) tip *= 2;
      final got = roundHalfUp(tip);
      beans += got;
      served++;
      if (g.vip) _vipServed++;
      if (rush) {
        _rushBeans += got;
        _rushServed++;
        if (_rushServed > _maxRushServed) _maxRushServed = _rushServed;
      }
      g.state = GuestState.eating;
      g.eatLeft = config.eat;
      ev.add(Delivered(p.tableNumber, p.table, beans: got, streak: streak, vip: g.vip, rush: rush));
    }
  }

  // ---- path API (GDD §2.2)

  /// Replace the plan with [cells] (each must be walkable and adjacent to the
  /// previous, the first next to [pathOrigin]; invalid tails are cut). Capped
  /// at [maxPath]. When Juno is mid-step the plan continues after [junoNext].
  void setPath(List<Pos> cells) {
    final valid = <Pos>[];
    var prev = pathOrigin;
    for (final c in cells) {
      if (valid.length >= maxPath) break;
      if (!layout.isWalkable(c) || !c.isNextTo(prev)) break;
      valid.add(c);
      prev = c;
    }
    path
      ..clear()
      ..addAll(valid);
  }

  /// Path start: the cell Juno is stepping into, or Juno's cell.
  Pos get pathOrigin => junoNext ?? juno;

  /// Extend [current] (a path starting next to [pathOrigin]) toward [finger]:
  /// adds [finger] if adjacent & walkable, fills gaps by BFS, ignores blocked.
  /// Returns a new list (capped at [maxPath]); does not change the plan —
  /// pass the result to [setPath].
  List<Pos> extendPath(List<Pos> current, Pos finger) {
    final last = current.isEmpty ? pathOrigin : current.last;
    if (finger == last || !layout.isWalkable(finger)) return List.of(current);
    final List<Pos> add;
    if (finger.isNextTo(last)) {
      add = [finger];
    } else {
      final r = layout.bfs(last, (p) => p == finger);
      if (r == null) return List.of(current);
      add = r;
    }
    final out = [...current, ...add];
    return out.length > maxPath ? out.sublist(0, maxPath) : out;
  }

  /// Plan a route to [target]: next to a table/hatch/bar, or onto a floor cell.
  /// Returns false when unreachable (or a planter / outside the grid).
  bool routeTo(Pos target) {
    if (!layout.inside(target) || layout.cellAt(target) == Cell.planter) return false;
    final r = layout.routeTo(pathOrigin, target);
    if (r == null) return false;
    setPath(r);
    return true;
  }

  // ---- tutorial hooks (ShiftMode.tutorial only)

  /// Seats a guest at table [tableNumber]; with [plateReady] its plate is
  /// already on the hatch counter. A guest already there is replaced. The
  /// events show up in the next [advance] result.
  void spawnGuest(int tableNumber, {bool plateReady = false}) {
    if (tableNumber < 1 || tableNumber > layout.tables.length) return;
    final t = layout.tables[tableNumber - 1];
    if (guests[t] != null) _removePlates(tableNumber);
    final dish = Dish.values[_rng.nextInt(Dish.values.length)];
    _seat(t, vip: false, dessert: false, dish: dish, ev: _pending);
    if (plateReady) {
      guests[t]!.cookLeft = 0;
      hatchCounter.add(Plate(tableNumber: tableNumber, table: t, dish: dish, dessert: false));
      _pending.add(PlateReady(tableNumber, dessert: false));
    }
  }

  /// When false (tutorial default), patience never drains.
  bool patienceDrains = true;

  ShiftResult result() => ShiftResult(
        beans: beans,
        served: served,
        huffs: huffs,
        bestStreak: bestStreak,
        closedEarly: closedEarly,
        rushBeans: _rushBeans,
        maxRushServed: _maxRushServed,
        vipServed: _vipServed,
        cupsTaken: _cupsTaken,
        catBumps: _catBumps,
        trayFilled: _trayFilled,
        seconds: time,
      );
}
