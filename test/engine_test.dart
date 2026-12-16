import 'package:flutter_test/flutter_test.dart';
import 'package:trayway/data/layouts.dart';
import 'package:trayway/data/shifts.dart';
import 'package:trayway/engine/config.dart';
import 'package:trayway/engine/engine.dart';
import 'package:trayway/engine/events.dart';
import 'package:trayway/engine/layout.dart';
import 'package:trayway/engine/rng.dart';

// Hatch (2,0); Juno starts at (2,1), next to it. Tables 1 (1,3), 2 (3,3), 3 (2,5).
final Layout tiny = Layout.parse('tiny', const [
  '##H##',
  '..S..',
  '.....',
  '.T.T.',
  '.....',
  '..T..',
]);

// Puddle right of Juno's start.
final Layout puddly = Layout.parse('puddly', const [
  '##H##',
  '..S~.',
  '.....',
  '.T.T.',
  '.....',
]);

// Juno (1,1) is next to the hatch (1,0) and the only table (0,1).
final Layout booth = Layout.parse('booth', const ['#H#', 'TS.']);

// Same, plus a dessert bar at (2,0) that Juno's start is NOT next to.
final Layout boothBar = Layout.parse('boothBar', const ['#HD', 'TS.']);

ShiftConfig cfg({
  int tables = 2,
  double arrive = 100,
  double patience = 20,
  int length = 60,
  List<double> rushAt = const [],
  bool cat = false,
  bool cup = false,
  double vip = 0,
  int seed = 1,
  ShiftMode mode = ShiftMode.campaign,
  double cupFirst = 18,
  double cupGap = 20,
}) =>
    ShiftConfig(
      number: 0,
      terraceIndex: 0,
      layoutId: 'test',
      tables: tables,
      arrive: arrive,
      patience: patience,
      length: length,
      rushAt: rushAt,
      cat: cat,
      cup: cup,
      vip: vip,
      seed: seed,
      mode: mode,
      cupFirst: cupFirst,
      cupGap: cupGap,
    );

ShiftConfig tut({int tables = 3, List<double> rushAt = const [], bool cat = false, bool cup = false,
        double cupFirst = 18, double cupGap = 20, double patience = 20}) =>
    cfg(
        tables: tables,
        rushAt: rushAt,
        cat: cat,
        cup: cup,
        cupFirst: cupFirst,
        cupGap: cupGap,
        patience: patience,
        length: 0,
        mode: ShiftMode.tutorial);

/// Runs whole ticks for [seconds]; returns (time, event) pairs.
List<(double, ShiftEvent)> run(ShiftEngine e, double seconds) {
  final out = <(double, ShiftEvent)>[];
  final n = (seconds / ShiftEngine.tick).round();
  for (var i = 0; i < n; i++) {
    for (final ev in e.advance(ShiftEngine.tick)) {
      out.add((e.time, ev));
    }
  }
  return out;
}

Iterable<T> only<T>(List<(double, ShiftEvent)> evs) => evs.map((p) => p.$2).whereType<T>();

double firstTime<T>(List<(double, ShiftEvent)> evs) => evs.firstWhere((p) => p.$2 is T).$1;

void main() {
  test('Rng matches the prototype mulberry32 for seed 1', () {
    final r = Rng(1);
    const proto = [
      0.6270739405881613,
      0.002735721180215478,
      0.5274470399599522,
      0.9810509674716741,
      0.9683778982143849,
    ];
    for (final v in proto) {
      expect(r.next(), closeTo(v, 1e-15));
    }
  });

  group('pause and time', () {
    test('no advance (or dt <= 0) changes nothing', () {
      final e = ShiftEngine(cfg(arrive: 1), tiny);
      expect(e.advance(0), isEmpty);
      expect(e.advance(-1), isEmpty);
      expect(e.time, 0);
      e.setPath([const Pos(3, 1)]);
      expect(e.advance(0), isEmpty);
      expect(e.juno, tiny.start);
      expect(e.junoNext, isNull);
    });

    test('fractions accumulate into whole ticks; huge dt is clamped', () {
      final e = ShiftEngine(cfg(), tiny);
      e.advance(0.03);
      expect(e.time, 0);
      e.advance(0.03);
      expect(e.time, closeTo(0.05, 1e-9));
      e.advance(10);
      expect(e.time, closeTo(0.05 + ShiftEngine.maxFrameDt, 1e-9));
    });

    test('timer end: ShiftOver once, then nothing', () {
      final e = ShiftEngine(cfg(length: 5), tiny);
      final evs = run(e, 6);
      expect(only<ShiftOver>(evs).length, 1);
      expect(firstTime<ShiftOver>(evs), closeTo(5.0, 1e-9));
      expect(only<ShiftOver>(evs).single.closedEarly, isFalse);
      expect(e.isOver, isTrue);
      expect(e.timeLeft, 0);
      expect(e.advance(1), isEmpty);
      expect(e.time, closeTo(5.0, 1e-9));
      expect(e.result().seconds, closeTo(5.0, 1e-9));
    });
  });

  group('arrivals', () {
    test('first guest at 1.0 s, only on free active tables', () {
      final e = ShiftEngine(cfg(tables: 2, arrive: 0.5, patience: 1000), tiny);
      final evs = run(e, 30);
      expect(firstTime<GuestArrived>(evs), closeTo(1.0, 1e-9));
      final tablesSeen = only<GuestArrived>(evs).map((g) => g.tableNumber).toSet();
      expect(tablesSeen, {1, 2});
      expect(only<GuestArrived>(evs).length, 2); // nobody leaves, so only 2
      expect(e.guests.keys, [const Pos(1, 3), const Pos(3, 3)]);
    });

    test('gap is arrive × (0.75..1.25), halved during the Tour Bus', () {
      for (var seed = 1; seed <= 20; seed++) {
        final calm = run(ShiftEngine(cfg(tables: 3, arrive: 2, patience: 1000, seed: seed), tiny), 6);
        final t1 = only<GuestArrived>(calm).length;
        expect(t1, greaterThanOrEqualTo(2));
        final times = calm.where((p) => p.$2 is GuestArrived).map((p) => p.$1).toList();
        expect(times[1] - times[0], inInclusiveRange(1.5 - 1e-9, 2.5 + 0.05 + 1e-9));
        final bus =
            run(ShiftEngine(cfg(tables: 3, arrive: 2, patience: 1000, seed: seed, rushAt: [0]), tiny), 6);
        final bt = bus.where((p) => p.$2 is GuestArrived).map((p) => p.$1).toList();
        expect(bt[1] - bt[0], inInclusiveRange(0.75 - 1e-9, 1.25 + 0.05 + 1e-9));
      }
    });

    test('cooking takes 3 s then the plate goes on the hatch counter', () {
      final e = ShiftEngine(tut(), tiny);
      e.setPath([const Pos(1, 1), const Pos(0, 1)]); // walk away from the hatch
      run(e, 1);
      e.spawnGuest(1);
      final evs = run(e, 3.5);
      final t0 = evs.firstWhere((p) => p.$2 is GuestArrived).$1;
      expect(firstTime<PlateReady>(evs) - t0, closeTo(3.0 - ShiftEngine.tick, 1e-9));
      expect(e.hatchCounter.single.tableNumber, 1);
      expect(e.tray, isEmpty);
    });
  });

  group('pick-up and delivery', () {
    test('plates next to Juno are picked up oldest first up to capacity', () {
      final e = ShiftEngine(tut(), tiny);
      e.spawnGuest(1, plateReady: true);
      e.spawnGuest(2, plateReady: true);
      e.spawnGuest(3, plateReady: true);
      final evs = run(e, ShiftEngine.tick);
      expect(only<GuestArrived>(evs).length, 3);
      expect(only<PlatesPickedUp>(evs).single.tableNumbers, [1, 2]);
      expect(only<PlatesPickedUp>(evs).single.trayFull, isTrue);
      expect(e.tray.map((p) => p.tableNumber), [1, 2]);
      expect(e.hatchCounter.single.tableNumber, 3);
      expect(e.result().trayFilled, isTrue);
    });

    test('Wide Tray carries more', () {
      final e = ShiftEngine(tut(), tiny, upgrades: const Upgrades(tray: 1));
      for (var n = 1; n <= 3; n++) {
        e.spawnGuest(n, plateReady: true);
      }
      run(e, ShiftEngine.tick);
      expect(e.capacity, 3);
      expect(e.tray.length, 3);
    });

    test('delivery: full patience = 20 beans; guest eats 5 s then leaves', () {
      final e = ShiftEngine(tut(), tiny);
      e.spawnGuest(1, plateReady: true);
      run(e, ShiftEngine.tick);
      expect(e.routeTo(const Pos(1, 3)), isTrue);
      expect(e.path.last.isNextTo(const Pos(1, 3)), isTrue);
      final evs = run(e, 1.5);
      final d = only<Delivered>(evs).single;
      expect(d.tableNumber, 1);
      expect(d.beans, 20);
      expect(d.streak, 1);
      expect(e.beans, 20);
      expect(e.served, 1);
      expect(e.tray, isEmpty);
      expect(e.guests[const Pos(1, 3)]!.state, GuestState.eating);
      run(e, 5.1);
      expect(e.guests[const Pos(1, 3)], isNull);
    });

    test('tip scales with patience left (round half up)', () {
      final e = ShiftEngine(tut(), tiny);
      e.spawnGuest(1, plateReady: true);
      e.advance(ShiftEngine.tick);
      final g = e.guests[const Pos(1, 3)]!;
      g.patienceLeft = g.patience * 0.45; // 10 × 0.45 = 4.5 → 5
      e.routeTo(const Pos(1, 3));
      run(e, 1.5);
      expect(e.beans, 15);
    });

    test('Hot Streak: two deliveries from one cell, ×1.25 for the second', () {
      final e = ShiftEngine(tut(), tiny);
      e.spawnGuest(1, plateReady: true);
      e.spawnGuest(2, plateReady: true);
      e.advance(ShiftEngine.tick);
      e.setPath([const Pos(2, 2), const Pos(2, 3)]); // between tables 1 and 2
      final evs = run(e, 1.5);
      final ds = only<Delivered>(evs).toList();
      expect(ds.map((d) => d.beans), [20, 25]);
      expect(ds.map((d) => d.streak), [1, 2]);
      expect(e.bestStreak, 2);
      expect(e.streakWindowLeft, greaterThan(0));
      expect(e.streakMult, 1.25);
    });

    test('Hot Streak restarts after more than 4 s', () {
      final e = ShiftEngine(tut(), tiny);
      e.spawnGuest(1, plateReady: true);
      e.spawnGuest(2, plateReady: true);
      e.advance(ShiftEngine.tick);
      e.routeTo(const Pos(1, 3));
      run(e, 1.0);
      expect(e.served, 1);
      run(e, 4.5);
      expect(e.streakWindowLeft, 0);
      e.routeTo(const Pos(3, 3));
      final evs = run(e, 2);
      expect(only<Delivered>(evs).single.streak, 1);
      expect(only<Delivered>(evs).single.beans, 20);
    });

    test('VIP: patience ×0.7 and beans ×2; Bell Charm stretches patience', () {
      final e = ShiftEngine(cfg(tables: 1, vip: 1, patience: 20, arrive: 100), booth);
      final evs = run(e, 4);
      expect(only<GuestArrived>(evs).single.vip, isTrue);
      // seated at 1.0 s with 14 s, served at 3.95 s with 11 s left:
      // (10 + rhu(7.857)) × 2 = 36.
      final d = only<Delivered>(evs).single;
      expect(d.vip, isTrue);
      expect(d.beans, 36);
      expect(e.result().vipServed, 1);
      expect(e.guests[booth.tables.first]!.patience, closeTo(14, 1e-9));

      final c = ShiftEngine(cfg(tables: 1, vip: 1, patience: 20), booth,
          upgrades: const Upgrades(charm: 2));
      run(c, 1.0);
      expect(c.guests[booth.tables.first]!.patience, closeTo(16.8, 1e-9));
    });
  });

  group('dessert bar', () {
    test('about 25 % of orders go to the bar, never without one', () {
      var desserts = 0;
      for (var seed = 1; seed <= 200; seed++) {
        final e = ShiftEngine(cfg(tables: 1, seed: seed), boothBar);
        final evs = run(e, 4);
        final ready = only<PlateReady>(evs).single;
        if (ready.dessert) {
          desserts++;
          expect(e.barCounter.single.tableNumber, 1);
          expect(e.served, 0); // Juno is not next to the bar
          e.routeTo(boothBar.dessertBar!);
          run(e, 1);
          expect(e.tray.single.dessert, isTrue);
          e.routeTo(boothBar.tables.first);
          run(e, 1);
          expect(e.served, 1);
        } else {
          expect(e.served, 1); // hatch is next to Juno and the table
        }
        final plain = run(ShiftEngine(cfg(tables: 1, seed: seed), booth), 4);
        expect(only<PlateReady>(plain).single.dessert, isFalse);
      }
      expect(desserts / 200, inInclusiveRange(0.15, 0.35));
    });
  });

  group('huffs', () {
    test('a huff removes the plate from the tray, frees the table, zeroes the streak', () {
      final e = ShiftEngine(tut(patience: 2), tiny)..patienceDrains = true;
      e.spawnGuest(1, plateReady: true);
      e.advance(ShiftEngine.tick);
      expect(e.tray.length, 1);
      e.streak = 3;
      final evs = run(e, 2.0);
      final h = only<Huffed>(evs).single;
      expect(h.tableNumber, 1);
      expect(h.huffs, 1);
      expect(e.tray, isEmpty);
      expect(e.guests[const Pos(1, 3)], isNull);
      expect(e.streak, 0);
      expect(e.isOver, isFalse);
    });

    test('three huffs close the sitting early', () {
      final e = ShiftEngine(cfg(tables: 2, arrive: 0.5, patience: 3), tiny);
      final evs = run(e, 30);
      expect(e.huffs, 3);
      expect(e.isOver, isTrue);
      expect(e.closedEarly, isTrue);
      final over = only<ShiftOver>(evs).toList();
      expect(over.length, 1);
      expect(over.single.closedEarly, isTrue);
      expect(e.result().closedEarly, isTrue);
    });

    test('a plate on the hatch counter is removed by a huff too', () {
      final e = ShiftEngine(tut(patience: 1), tiny)..patienceDrains = true;
      e.setPath([const Pos(1, 1), const Pos(0, 1)]);
      run(e, 1);
      e.spawnGuest(2, plateReady: true);
      run(e, ShiftEngine.tick);
      expect(e.hatchCounter.length, 1);
      run(e, 1);
      expect(e.hatchCounter, isEmpty);
    });
  });

  group('Tour Bus', () {
    test('window of 12 s per rushAt entry with start/end events', () {
      final e = ShiftEngine(cfg(rushAt: [2, 20], length: 40), tiny);
      final evs = run(e, 40);
      final starts = evs.where((p) => p.$2 is RushStarted).map((p) => p.$1).toList();
      final ends = evs.where((p) => p.$2 is RushEnded).map((p) => p.$1).toList();
      expect(starts.length, 2);
      expect(starts[0], closeTo(2, 1e-9));
      expect(starts[1], closeTo(20, 1e-9));
      expect(ends[0], closeTo(14, 1e-9));
      expect(ends[1], closeTo(32, 1e-9));
    });

    test('beans ×2 during the bus', () {
      final e = ShiftEngine(tut(rushAt: [0]), tiny);
      e.spawnGuest(1, plateReady: true);
      final evs0 = run(e, ShiftEngine.tick);
      expect(only<RushStarted>(evs0).length, 1);
      expect(e.isRush, isTrue);
      e.routeTo(const Pos(1, 3));
      final evs = run(e, 1.5);
      final d = only<Delivered>(evs).single;
      expect(d.rush, isTrue);
      expect(d.beans, 40);
      final r = e.result();
      expect(r.rushBeans, 40);
      expect(r.maxRushServed, 1);
    });

    test('Night Service: bus every 45 s, arrive ramps 3 % per 15 s to 2.6 s', () {
      final c = lateRushConfig(0, 77);
      final e = ShiftEngine(c, layoutById(c.layoutId));
      expect(e.timeLeft, isNull);
      expect(e.arriveMean, c.arrive);
      e.time = 15;
      expect(e.arriveMean, closeTo(c.arrive * 0.97, 1e-9));
      e.time = 30;
      expect(e.arriveMean, closeTo(c.arrive * 0.97 * 0.97, 1e-9));
      e.time = 2000;
      expect(e.arriveMean, 2.6);
      for (final (t, rush) in [(44.9, false), (45.0, true), (56.9, true), (57.0, false), (90.0, true), (135.5, true)]) {
        e.time = t;
        expect(e.isRush, rush, reason: 't=$t');
      }
    });
  });

  group('Biscuit', () {
    test('starts on a reachable floor cell that is not Juno\'s', () {
      final l = layoutById('garden_a');
      for (var seed = 1; seed <= 200; seed++) {
        final e = ShiftEngine(shiftConfig(19).copyWith(seed: seed), l);
        expect(l.reachableFromStart.contains(e.cat), isTrue);
        expect(e.cat, isNot(l.start));
      }
      expect(ShiftEngine(cfg(), tiny).cat, isNull);
    });

    test('hops every 1.5 s, never onto Juno', () {
      final e = ShiftEngine(tut(cat: true), tiny);
      var hops = 0;
      var last = e.cat;
      for (var i = 0; i < 600; i++) {
        e.advance(ShiftEngine.tick);
        expect(e.cat, isNot(e.juno));
        expect(tiny.isWalkable(e.cat!), isTrue);
        if (e.cat != last) {
          hops++;
          expect(e.cat!.isNextTo(last!), isTrue);
        }
        last = e.cat;
      }
      expect(hops, 20); // 30 s / 1.5 s
    });

    test('bump: Juno stops 1 s, Biscuit hops away, then Juno goes on', () {
      final e = ShiftEngine(tut(cat: true), tiny);
      e.cat = const Pos(3, 1);
      e.setPath([const Pos(3, 1), const Pos(4, 1)]);
      final evs = run(e, ShiftEngine.tick);
      expect(only<CatBump>(evs).length, 1);
      expect(e.juno, tiny.start);
      expect(e.junoNext, isNull);
      expect(e.stallLeft, closeTo(1.0, 1e-9));
      run(e, ShiftEngine.tick);
      expect(e.cat, isNot(const Pos(3, 1))); // hopped on the next tick
      e.cat = const Pos(0, 4); // out of the way
      run(e, 0.9);
      expect(e.juno, tiny.start); // still stopped
      run(e, 0.6);
      expect(e.juno.x, greaterThanOrEqualTo(3));
      expect(e.result().catBumps, 1);
    });
  });

  group('Quick Cup', () {
    test('appears at cupFirst, gives 6 s of ×1.5, next one cupGap after taking', () {
      final e = ShiftEngine(tut(cup: true, cupFirst: 0.5, cupGap: 3), tiny);
      final evs = run(e, 0.5);
      expect(firstTime<CupSpawned>(evs), closeTo(0.5, 1e-9));
      expect(e.cupCell, isNot(e.juno));
      expect(tiny.reachableFromStart.contains(e.cupCell), isTrue);
      e.cupCell = const Pos(3, 1);
      e.setPath([const Pos(3, 1)]);
      final evs2 = run(e, 0.5);
      final taken = firstTime<CupTaken>(evs2);
      expect(e.cupCell, isNull);
      expect(e.speed, closeTo(4.5, 1e-9));
      expect(e.cupActiveLeft, greaterThan(5.5));
      final evs3 = run(e, 3.2);
      expect(firstTime<CupSpawned>(evs3), closeTo(taken + 3, 1e-9));
      run(e, 3);
      expect(e.cupActiveLeft, 0);
      expect(e.speed, closeTo(3, 1e-9));
      expect(e.result().cupsTaken, 1);
    });
  });

  group('speed', () {
    test('puddle halves the speed of the step leaving it', () {
      final e = ShiftEngine(tut(), puddly);
      e.setPath([const Pos(3, 1), const Pos(4, 1)]);
      var ticks = 0;
      while (e.juno != const Pos(3, 1)) {
        e.advance(ShiftEngine.tick);
        ticks++;
      }
      expect(ticks, 7); // 3 cells/s
      expect(e.speed, 1.5);
      ticks = 0;
      while (e.juno != const Pos(4, 1)) {
        e.advance(ShiftEngine.tick);
        ticks++;
      }
      expect(ticks, 13); // 1.5 cells/s (0.05 carried over)
      expect(e.facingLeft, isFalse);
      e.cupActiveLeft = 6;
      expect(e.speed, closeTo(4.5, 1e-9));
    });

    test('Sneakers +10 % per level', () {
      expect(ShiftEngine(tut(), tiny, upgrades: const Upgrades(sneakers: 2)).speed, closeTo(3.6, 1e-9));
    });
  });

  group('path API', () {
    test('extendPath appends neighbours, BFS-fills gaps, ignores blocked', () {
      final e = ShiftEngine(tut(), tiny);
      var p = e.extendPath([], const Pos(3, 1));
      expect(p, [const Pos(3, 1)]);
      expect(e.extendPath(p, const Pos(3, 1)), p);
      expect(e.extendPath(p, const Pos(3, 0)), p); // planter
      expect(e.extendPath(p, const Pos(3, 3)), p); // table
      p = e.extendPath(p, const Pos(4, 4));
      expect(p.length, 5);
      expect(p.last, const Pos(4, 4));
      for (var i = 1; i < p.length; i++) {
        expect(p[i].isNextTo(p[i - 1]), isTrue);
      }
      var long = <Pos>[];
      for (var i = 0; i < 60; i++) {
        long = e.extendPath(long, i.isEven ? const Pos(3, 1) : const Pos(2, 1));
      }
      expect(long.length, ShiftEngine.maxPath);
    });

    test('setPath cuts the invalid tail and caps length', () {
      final e = ShiftEngine(tut(), tiny);
      e.setPath([const Pos(3, 1), const Pos(4, 1), const Pos(4, 3), const Pos(4, 4)]);
      expect(e.path, [const Pos(3, 1), const Pos(4, 1)]);
      e.setPath([const Pos(1, 2)]); // not next to Juno
      expect(e.path, isEmpty);
      e.setPath([const Pos(2, 2), const Pos(2, 3), const Pos(1, 3)]); // into a table
      expect(e.path, [const Pos(2, 2), const Pos(2, 3)]);
      e.setPath([for (var i = 0; i < 60; i++) i.isEven ? const Pos(3, 1) : const Pos(2, 1)]);
      expect(e.path.length, ShiftEngine.maxPath);
    });

    test('mid-step the path continues after junoNext', () {
      final e = ShiftEngine(tut(), tiny);
      e.setPath([const Pos(1, 1)]);
      e.advance(ShiftEngine.tick);
      expect(e.junoNext, const Pos(1, 1));
      expect(e.facingLeft, isTrue);
      expect(e.pathOrigin, const Pos(1, 1));
      expect(e.path, isEmpty);
      e.setPath([const Pos(0, 1)]);
      expect(e.path, [const Pos(0, 1)]);
      e.setPath([const Pos(3, 1)]); // next to juno, not junoNext
      expect(e.path, isEmpty);
      expect(e.extendPath([], const Pos(1, 2)), [const Pos(1, 2)]);
    });

    test('routeTo: tables/hatch → neighbour cell, floor → itself, planter → false', () {
      final e = ShiftEngine(tut(), tiny);
      expect(e.routeTo(const Pos(0, 0)), isFalse);
      expect(e.routeTo(const Pos(9, 9)), isFalse);
      expect(e.routeTo(const Pos(0, 4)), isTrue);
      expect(e.path.last, const Pos(0, 4));
      expect(e.routeTo(const Pos(2, 5)), isTrue);
      expect(e.path.last.isNextTo(const Pos(2, 5)), isTrue);
      expect(e.routeTo(tiny.hatch), isTrue); // already next to it
      expect(e.path, isEmpty);
      final walled = Layout.parse('walled', const ['#H###', 'S.#..', '..#..']);
      final w = ShiftEngine(tut(tables: 0), walled);
      expect(w.routeTo(const Pos(4, 1)), isFalse);
    });
  });

  group('tutorial mode', () {
    test('no arrivals, no timer, no patience drain, no huffs', () {
      final e = ShiftEngine(cfg(arrive: 0.5, patience: 2, length: 10, mode: ShiftMode.tutorial), tiny);
      expect(e.patienceDrains, isFalse);
      expect(e.timeLeft, isNull);
      e.spawnGuest(1);
      final evs = run(e, 30);
      expect(only<GuestArrived>(evs).length, 1); // only the spawned one
      expect(e.isOver, isFalse);
      expect(e.huffs, 0);
      final g = e.guests[const Pos(1, 3)]!;
      expect(g.patienceLeft, g.patience);
      expect(e.tray.single.tableNumber, 1); // cooked normally, then picked up
    });

    test('campaign drains patience by default', () {
      expect(ShiftEngine(cfg(), tiny).patienceDrains, isTrue);
    });
  });
}
