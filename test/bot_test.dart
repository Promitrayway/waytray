import 'package:flutter_test/flutter_test.dart';
import 'package:trayway/data/layouts.dart';
import 'package:trayway/data/shifts.dart';
import 'package:trayway/engine/bot.dart';
import 'package:trayway/engine/config.dart';
import 'package:trayway/engine/engine.dart';
import 'package:trayway/engine/events.dart';

double _meanServed(ShiftConfig base, {required bool skilled}) {
  final layout = layoutById(base.layoutId);
  var sum = 0;
  for (var seed = 1; seed <= 40; seed++) {
    sum += Bot.simulate(base.copyWith(seed: seed), layout, skilled: skilled).served;
  }
  return sum / 40;
}

void main() {
  group('prototype cross-check (GDD §10)', () {
    // Measured with docs/prototype/shift_sim.py `play("bakery_a", d, seed,
    // skilled)` for seeds 1..40, d = sitting 1 dials (tables 4, arrive 6.0,
    // patience 26, length 60, cook 3, eat 5, no bus):
    //   casual mean served 9.3, skilled mean served 9.575.
    const protoCasual = 9.3;
    const protoSkilled = 9.575;

    test('casual bot serves within ±10 % of the prototype', () {
      final m = _meanServed(shiftConfig(1), skilled: false);
      // ignore: avoid_print
      print('bakery_a sitting 1 casual: dart $m vs prototype $protoCasual');
      expect(m, closeTo(protoCasual, protoCasual * 0.10));
    });

    test('skilled bot serves within ±10 % of the prototype', () {
      final m = _meanServed(shiftConfig(1), skilled: true);
      // ignore: avoid_print
      print('bakery_a sitting 1 skilled: dart $m vs prototype $protoSkilled');
      expect(m, closeTo(protoSkilled, protoSkilled * 0.10));
    });
  });

  test('determinism: same config and seed give the same result', () {
    for (final n in [1, 12, 30, 43]) {
      final c = shiftConfig(n);
      final l = layoutById(c.layoutId);
      for (final skilled in [false, true]) {
        final a = Bot.simulate(c, l, skilled: skilled);
        final b = Bot.simulate(c, l, skilled: skilled);
        expect([a.beans, a.served, a.huffs, a.bestStreak, a.catBumps, a.cupsTaken, a.seconds],
            [b.beans, b.served, b.huffs, b.bestStreak, b.catBumps, b.cupsTaken, b.seconds]);
      }
    }
  });

  test('determinism: event streams match tick by tick', () {
    final c = shiftConfig(40);
    final l = layoutById(c.layoutId);
    List<String> run() {
      final e = ShiftEngine(c, l);
      final bot = Bot(skilled: true, seed: c.seed);
      final log = <String>[];
      while (!e.isOver) {
        bot.update(e, ShiftEngine.tick);
        for (final ev in e.advance(ShiftEngine.tick)) {
          log.add('${e.time.toStringAsFixed(2)} ${ev.runtimeType} ${e.juno} ${e.cat}');
        }
      }
      return log;
    }

    expect(run(), run());
  });

  test('all 43 sittings simulate without throwing, both bots', () {
    expect(kShifts.length, 43);
    for (final c in kShifts) {
      final l = layoutById(c.layoutId);
      expect(c.tables, lessThanOrEqualTo(l.tables.length));
      for (final skilled in [false, true]) {
        final r = Bot.simulate(c, l, skilled: skilled);
        expect(r.seconds, greaterThan(0));
        if (!r.closedEarly) expect(r.seconds, closeTo(c.length.toDouble(), 0.051));
        expect(r.served, greaterThan(0), reason: 'sitting ${c.number}');
        if (!c.cat) expect(r.catBumps, 0);
        if (!c.cup) expect(r.cupsTaken, 0);
        if (c.vip == 0) expect(r.vipServed, 0);
      }
    }
  });

  test('4 Night Service configs simulate (capped at 600 s)', () {
    for (var t = 0; t < 4; t++) {
      final c = lateRushConfig(t, 77);
      final l = layoutById(c.layoutId);
      final r = Bot.simulate(c, l, skilled: true);
      expect(r.seconds, lessThanOrEqualTo(Bot.lateCap + 0.001));
      expect(r.served, greaterThan(0));
      expect(r.closedEarly || r.seconds >= Bot.lateCap - 0.001, isTrue);
    }
  });

  test('upgrades help: tray 2 + sneakers 2 + charm 2 never earn less on average', () {
    const up = Upgrades(sneakers: 2, tray: 2, charm: 2);
    var base = 0, upped = 0;
    for (final n in [10, 20, 30, 40]) {
      final c = shiftConfig(n);
      final l = layoutById(c.layoutId);
      base += Bot.simulate(c, l, skilled: false).beans;
      upped += Bot.simulate(c, l, skilled: false, upgrades: up).beans;
    }
    expect(upped, greaterThan(base));
  });

  test('bot uses its own RNG: engine RNG stream is unaffected by bot choice', () {
    // Guests arriving in the first second do not depend on the bot.
    final c = shiftConfig(5);
    final l = layoutById(c.layoutId);
    List<int> firstArrivals(bool skilled) {
      final e = ShiftEngine(c, l);
      final bot = Bot(skilled: skilled, seed: 999);
      final out = <int>[];
      while (e.time < 1.5) {
        bot.update(e, ShiftEngine.tick);
        for (final ev in e.advance(ShiftEngine.tick)) {
          if (ev is GuestArrived) out.add(ev.tableNumber);
        }
      }
      return out;
    }

    expect(firstArrivals(true), firstArrivals(false));
  });
}
