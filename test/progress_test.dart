import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trayway/data/locker_items.dart';
import 'package:trayway/data/shift_targets.dart';
import 'package:trayway/data/shifts.dart';
import 'package:trayway/data/terraces.dart';
import 'package:trayway/engine/config.dart';
import 'package:trayway/engine/engine.dart';
import 'package:trayway/state/daily.dart';
import 'package:trayway/state/progress_store.dart';

ShiftResult res({
  int beans = 0,
  int served = 0,
  int huffs = 1,
  int bestStreak = 0,
  bool closedEarly = false,
  int maxRushServed = 0,
  int vipServed = 0,
  int cupsTaken = 0,
  int catBumps = 0,
  bool trayFilled = false,
}) =>
    ShiftResult(
      beans: beans,
      served: served,
      huffs: huffs,
      bestStreak: bestStreak,
      closedEarly: closedEarly,
      rushBeans: 0,
      maxRushServed: maxRushServed,
      vipServed: vipServed,
      cupsTaken: cupsTaken,
      catBumps: catBumps,
      trayFilled: trayFilled,
      seconds: 60,
    );

/// A fake clock the tests can move.
class FakeClock {
  FakeClock(this.now);
  DateTime now;
  DateTime call() => now;
}

void main() {
  late FakeClock clock;

  Future<ProgressStore> fresh([Map<String, Object> init = const {}]) async {
    SharedPreferences.setMockInitialValues(init);
    clock = FakeClock(DateTime(2026, 3, 10, 12));
    return ProgressStore(await SharedPreferences.getInstance(), clock: clock.call);
  }

  Future<RecordOutcome> winCampaign(ProgressStore p, int n, {int saucers = 1, ShiftResult? r}) {
    final t = targetsFor(n);
    final beans = saucers == 3 ? t.three : saucers == 2 ? t.two : t.one;
    return p.recordShift(shiftConfig(n), r ?? res(beans: beans));
  }

  ShiftConfig specialOn(int dayKey) => specialFor(dayKey, 1).config;

  group('campaign', () {
    test('defaults', () async {
      final p = await fresh();
      expect(p.unlocked, 1);
      expect(p.isShiftOpen(1), isTrue);
      expect(p.isShiftOpen(2), isFalse);
      expect(p.isTerraceOpen(0), isTrue);
      expect(p.isTerraceOpen(1), isFalse);
      expect(p.pocket, 0);
      expect(p.totalSaucers, 0);
    });

    test('win opens next, loss does not; saucers and best keep the best', () async {
      final p = await fresh();
      final t = targetsFor(1);
      var o = await p.recordShift(shiftConfig(1), res(beans: t.one - 1));
      expect(o.won, isFalse);
      expect(o.saucers, 0);
      expect(o.unlockedNext, isFalse);
      expect(o.newBest, isTrue);
      expect(p.unlocked, 1);

      o = await p.recordShift(shiftConfig(1), res(beans: t.three));
      expect(o.won, isTrue);
      expect(o.saucers, 3);
      expect(o.unlockedNext, isTrue);
      expect(p.unlocked, 2);
      expect(p.saucers(1), 3);
      expect(p.bestBeans(1), t.three);

      o = await p.recordShift(shiftConfig(1), res(beans: t.one));
      expect(o.won, isTrue);
      expect(o.saucers, 1);
      expect(o.newBest, isFalse);
      expect(o.unlockedNext, isFalse, reason: 'already open');
      expect(p.saucers(1), 3, reason: 'best saucers kept');
      expect(p.bestBeans(1), t.three, reason: 'best beans kept');
      expect(p.stats.shiftsWon, 2);
      expect(p.stats.shiftsPlayed, 3);
    });

    test('closing early never wins, even with enough beans', () async {
      final p = await fresh();
      final o = await p.recordShift(shiftConfig(1), res(beans: targetsFor(1).three, closedEarly: true));
      expect(o.won, isFalse);
      expect(o.saucers, 0);
      expect(p.unlocked, 1);
      expect(p.pocket, targetsFor(1).three, reason: 'beans still go to the pocket');
    });

    test('unlock order through every terrace, capped at 43', () async {
      final p = await fresh();
      for (var n = 1; n <= kShiftCount; n++) {
        expect(p.unlocked, n);
        final o = await winCampaign(p, n);
        expect(o.unlockedNext, n < kShiftCount);
        if (n == 8) {
          expect(p.isTerraceOpen(1), isTrue);
          expect(p.nightOpen, isTrue);
        }
      }
      expect(p.unlocked, 43);
      for (var i = 0; i < 4; i++) {
        expect(p.isTerraceOpen(i), isTrue);
        expect(p.terraceWon(i), kTerraces[i].shiftCount);
        expect(p.terraceSaucers(i), kTerraces[i].shiftCount);
      }
      expect(p.totalSaucers, kShiftCount);
    });

    test('winning an older sitting does not lower unlocked', () async {
      final p = await fresh({'tw_unlocked': 20});
      final o = await winCampaign(p, 3);
      expect(o.unlockedNext, isFalse);
      expect(p.unlocked, 20);
    });
  });

  group('pocket and tally', () {
    test('pocket and lifetime add every mode; tally sums', () async {
      final p = await fresh({'tw_unlocked': 9});
      await p.recordShift(shiftConfig(1),
          res(beans: 50, served: 3, huffs: 2, bestStreak: 4, catBumps: 1, cupsTaken: 2, vipServed: 1, closedEarly: true));
      await p.recordShift(lateRushConfig(0, 77),
          res(beans: 70, served: 5, huffs: 3, bestStreak: 3, catBumps: 2, cupsTaken: 1, vipServed: 2));
      expect(p.pocket, 120);
      expect(p.lifetimeBeans, 120);
      final s = p.stats;
      expect(s.shiftsPlayed, 2);
      expect(s.platesServed, 8);
      expect(s.huffs, 5);
      expect(s.bestStreak, 4);
      expect(s.catBumps, 3);
      expect(s.cupsTaken, 3);
      expect(s.vipServed, 3);
      expect(s.shiftsWon, 0);
    });

    test('spending lowers pocket but not lifetime', () async {
      final p = await fresh({'tw_pocket': 1000});
      await p.recordShift(shiftConfig(1), res(beans: 10));
      expect(await p.buyUpgrade('sneakers'), isTrue);
      expect(p.pocket, 1010 - 300);
      expect(p.lifetimeBeans, 10);
    });

    test('tutorial records nothing', () async {
      final p = await fresh();
      final o = await p.recordShift(shiftConfig(1).copyWith(mode: ShiftMode.tutorial), res(beans: 99, served: 5));
      expect(o.beansAdded, 0);
      expect(o.newSachets, isEmpty);
      expect(p.pocket, 0);
      expect(p.stats.shiftsPlayed, 0);
      expect(p.sachets, isEmpty);
    });
  });

  group('Shop', () {
    test('upgrade prices by level, max, and not enough beans', () async {
      final p = await fresh({'tw_pocket': 299});
      for (final u in kUpgrades) {
        expect(p.nextUpgradePrice(u.id), u.prices[0]);
      }
      expect(await p.buyUpgrade('sneakers'), isFalse);
      expect(p.pocket, 299);
      expect(p.upgradeLevel('sneakers'), 0);

      SharedPreferences.setMockInitialValues({'tw_pocket': 10000});
      final q = ProgressStore(await SharedPreferences.getInstance(), clock: clock.call);
      expect(await q.buyUpgrade('tray'), isTrue);
      expect(q.upgradeLevel('tray'), 1);
      expect(q.nextUpgradePrice('tray'), 1200);
      expect(await q.buyUpgrade('tray'), isTrue);
      expect(q.nextUpgradePrice('tray'), isNull);
      expect(await q.buyUpgrade('tray'), isFalse, reason: 'max level');
      expect(q.pocket, 10000 - 500 - 1200);
      expect(q.upgrades.tray, 2);
      expect(q.upgrades.capacity, 4);
      expect(q.upgrades.sneakers, 0);
      expect(await q.buyUpgrade('nope'), isFalse);
    });

    test('buying every kit level wins Fully Kitted', () async {
      final p = await fresh({'tw_pocket': 100000});
      for (final u in kUpgrades) {
        for (var i = 0; i < u.maxLevel; i++) {
          expect(await p.buyUpgrade(u.id), isTrue);
        }
      }
      expect(p.sachets.containsKey('kitted'), isTrue);
      expect(p.hasNewSachet, isTrue);
      expect(p.pocket, 100000 - 300 - 700 - 500 - 1200 - 400 - 900);
    });

    test('aprons: teal default, buy wears, wear needs owning', () async {
      final p = await fresh({'tw_pocket': 200});
      expect(p.ownedAprons, {'teal'});
      expect(p.apron, 'teal');
      await p.wearApron('tomato');
      expect(p.apron, 'teal', reason: 'not owned');
      expect(await p.buyApron('butter'), isFalse, reason: '250 > 200');
      expect(await p.buyApron('tomato'), isTrue);
      expect(p.pocket, 50);
      expect(p.apron, 'tomato');
      expect(p.ownedAprons, {'teal', 'tomato'});
      expect(await p.buyApron('tomato'), isFalse, reason: 'already owned');
      await p.wearApron('teal');
      expect(p.apron, 'teal');
      await p.wearApron('tomato');
      expect(p.apron, 'tomato');
    });
  });

  group('Locker double taps and corrupt saves', () {
    test('two quick taps on Buy charge each level once', () async {
      final p = await fresh({'tw_pocket': 1000});
      final r = await Future.wait([p.buyUpgrade('sneakers'), p.buyUpgrade('sneakers')]);
      expect(r, [isTrue, isTrue]);
      expect(p.upgradeLevel('sneakers'), 2);
      expect(p.pocket, 0);

      final q = await fresh({'tw_pocket': 300});
      final a = await Future.wait([q.buyApron('tomato'), q.buyApron('tomato')]);
      expect(a, [isTrue, isFalse]);
      expect(q.pocket, 150);
      expect(q.ownedAprons, {'teal', 'tomato'});
    });

    test('corrupt or wrongly typed saved values read as defaults', () async {
      final p = await fresh({
        'tw_best': '{"1": "lots", "2": 120.0}',
        'tw_saucers': 'not json',
        'tw_kit': '{"sneakers": null}',
        'tw_tally': '{"shiftsPlayed": 3.0, "huffs": "x"}',
        'tw_daily_best': '{"day": 20260310, "beans": "y"}',
        'tw_aprons': '{"teal": 1}',
        'tw_pocket': -50,
      });
      expect(p.bestBeans(1), 0);
      expect(p.bestBeans(2), 120);
      expect(p.saucers(1), 0);
      expect(p.upgradeLevel('sneakers'), 0);
      expect(p.stats.shiftsPlayed, 3);
      expect(p.stats.huffs, 0);
      expect(p.dailyBestToday, 0);
      expect(p.ownedAprons, {'teal'});
      expect(p.pocket, 0);
      expect(await p.buyApron('tomato'), isFalse);
      final out = await p.recordShift(shiftConfig(1), res(beans: 10));
      expect(out.beansAdded, 10);
      expect(p.stats.shiftsPlayed, 4);
    });
  });

  group('sachets', () {
    Future<List<String>> ids(ProgressStore p, ShiftConfig c, ShiftResult r) async =>
        (await p.recordShift(c, r)).newSachets.map((s) => s.id).toList();

    test('first plate, dated today, sets the dot, only once', () async {
      final p = await fresh();
      expect(await ids(p, shiftConfig(1), res(served: 1)), ['first_plate']);
      expect(p.sachets['first_plate'], DateTime(2026, 3, 10));
      expect(p.hasNewSachet, isTrue);
      await p.clearNewSachet();
      expect(p.hasNewSachet, isFalse);
      expect(await ids(p, shiftConfig(1), res(served: 1)), isEmpty);
      expect(p.hasNewSachet, isFalse);
    });

    test('per-run: full tray, streaks, bus', () async {
      final p = await fresh();
      expect(await ids(p, shiftConfig(1), res(trayFilled: true)), ['full_tray']);
      expect(await ids(p, shiftConfig(1), res(bestStreak: 4)), isEmpty);
      expect(await ids(p, shiftConfig(1), res(bestStreak: 5)), ['streak5']);
      expect(await ids(p, shiftConfig(1), res(bestStreak: 8)), ['streak8']);
      expect(await ids(p, shiftConfig(1), res(maxRushServed: 5)), isEmpty);
      expect(await ids(p, shiftConfig(1), res(maxRushServed: 6)), ['bus6']);
    });

    test('no huffs needs a win', () async {
      final p = await fresh();
      final t = targetsFor(1);
      expect(await ids(p, shiftConfig(1), res(beans: t.one - 1, huffs: 0)), isEmpty);
      expect(await ids(p, shiftConfig(1), res(beans: t.one, huffs: 1)), isEmpty);
      expect(await ids(p, shiftConfig(1), res(beans: t.one, huffs: 0)), ['no_huffs']);
    });

    test('no huffs also on a finished Daily Board, not Night Service', () async {
      final p = await fresh({'tw_unlocked': 9});
      expect(await ids(p, lateRushConfig(0, 77), res(beans: 5, huffs: 0)), isEmpty);
      expect(await ids(p, specialOn(20260310), res(huffs: 0)), ['no_huffs']);
    });

    test('totals: cat, cups, vips over several runs', () async {
      final p = await fresh();
      expect(await ids(p, shiftConfig(1), res(catBumps: 6, cupsTaken: 6, vipServed: 6)), isEmpty);
      expect(await ids(p, shiftConfig(1), res(catBumps: 4, cupsTaken: 3, vipServed: 3)), ['cat_friend']);
      expect(await ids(p, shiftConfig(1), res(cupsTaken: 1, vipServed: 1)), ['cups10', 'vip10']);
    });

    test('terrace finales need a saucer on the last sitting', () async {
      final p = await fresh({'tw_unlocked': 43});
      final finals = {8: 'bakery', 18: 'fountain', 30: 'garden', 43: 'harbor'};
      for (final e in finals.entries) {
        final t = targetsFor(e.key);
        expect(await ids(p, shiftConfig(e.key), res(beans: t.one - 1)), isEmpty);
        expect(await ids(p, shiftConfig(e.key), res(beans: t.one)), [e.value]);
      }
    });

    test('saucer stack at 30, full cupboard at 129', () async {
      final p = await fresh({'tw_unlocked': 43});
      final got = <String>{};
      for (var n = 1; n <= 9; n++) {
        got.addAll((await winCampaign(p, n, saucers: 3)).newSachets.map((s) => s.id));
      }
      expect(p.totalSaucers, 27);
      expect(got.contains('saucers30'), isFalse);
      got.addAll((await winCampaign(p, 10, saucers: 3)).newSachets.map((s) => s.id));
      expect(got.contains('saucers30'), isTrue);
      for (var n = 11; n <= 43; n++) {
        final o = await winCampaign(p, n, saucers: 3);
        expect(o.newSachets.any((s) => s.id == 'saucers129'), n == 43);
      }
      expect(p.totalSaucers, kSaucerCount);
    });

    test('night owl at 1000 beans in one Night Service', () async {
      final p = await fresh({'tw_unlocked': 9});
      expect(await ids(p, lateRushConfig(0, 77), res(beans: 999)), isEmpty);
      expect(await ids(p, shiftConfig(1), res(beans: 1000)), isNot(contains('night1000')));
      expect(await ids(p, lateRushConfig(1, 78), res(beans: 1000)), ['night1000']);
    });

    test('a true regular after 7 days in a row', () async {
      final p = await fresh();
      for (var d = 1; d <= 7; d++) {
        clock.now = DateTime(2026, 3, d, 9);
        final o = await p.recordShift(specialOn(dayKeyOf(clock.now)), res());
        expect(o.regulars, d);
        expect(o.newSachets.any((s) => s.id == 'regular7'), d == 7);
      }
    });
  });

  group('Daily Board', () {
    test('specialFor is deterministic, uses the seeds and the twist dials', () {
      for (var day = 20260101; day < 20260131; day++) {
        final a = specialFor(day, 20);
        final b = specialFor(day, 20);
        expect(a.config.number, b.config.number);
        expect(a.twist, b.twist);
        expect(a.config.number, inInclusiveRange(1, 20));
        expect(a.config.mode, ShiftMode.special);
        expect(a.config.seed, day * 31 + 11);
        expect(dayKeyOfSeed(a.config.seed), day);
        expect(a.config.twist, a.twist);
        final base = shiftConfig(a.config.number);
        switch (a.twist) {
          case Twist.busyDay:
            expect(a.config.rushAt,
                [(base.length * 0.3).roundToDouble(), (base.length * 0.7).roundToDouble()]);
          case Twist.vipDay:
            expect(a.config.vip, 0.4);
          case Twist.cupDay:
            expect(a.config.cup, isTrue);
            expect(a.config.cupFirst, 8);
            expect(a.config.cupGap, 10);
          case Twist.none:
            fail('no twist');
        }
      }
      expect(specialFor(20260310, 1).config.number, 1);
    });

    test('all three twists and many sittings appear', () {
      final twists = <Twist>{};
      final sittings = <int>{};
      for (var i = 0; i < 200; i++) {
        final d = dayKeyOf(DateTime(2026, 1, 1 + i));
        final s = specialFor(d, 43);
        twists.add(s.twist);
        sittings.add(s.config.number);
      }
      expect(twists, {Twist.busyDay, Twist.vipDay, Twist.cupDay});
      expect(sittings.length, greaterThan(20));
    });

    test('dailyBoard follows the clock', () async {
      final p = await fresh({'tw_unlocked': 30});
      expect(p.dailyBoard.dayKey, 20260310);
      expect(p.dailyBoard.config.seed, 20260310 * 31 + 11);
      clock.now = DateTime(2026, 3, 11);
      expect(p.dailyBoard.dayKey, 20260311);
    });

    test('+100 only the first finish of the day; closing early gives none', () async {
      final p = await fresh();
      final c = p.dailyBoard.config;
      var o = await p.recordShift(c, res(beans: 40, closedEarly: true));
      expect(o.won, isFalse);
      expect(o.dailyBonus, 0);
      expect(p.dailyDoneToday, isFalse);
      expect(p.regulars, 0);
      o = await p.recordShift(c, res(beans: 60));
      expect(o.won, isTrue);
      expect(o.dailyBonus, 100);
      expect(o.beansAdded, 160);
      expect(o.saucers, 0);
      expect(o.regulars, 1);
      expect(p.dailyDoneToday, isTrue);
      o = await p.recordShift(c, res(beans: 80));
      expect(o.won, isTrue);
      expect(o.dailyBonus, 0);
      expect(o.regulars, 1);
      expect(p.pocket, 40 + 160 + 80);
      expect(p.lifetimeBeans, 280);
    });

    test('daily best of the day', () async {
      final p = await fresh();
      final c = p.dailyBoard.config;
      expect((await p.recordShift(c, res(beans: 60))).newBest, isTrue);
      expect((await p.recordShift(c, res(beans: 50))).newBest, isFalse);
      expect(p.dailyBestToday, 60);
      expect((await p.recordShift(c, res(beans: 70))).newBest, isTrue);
      expect(p.dailyBestToday, 70);
      clock.now = DateTime(2026, 3, 11);
      expect(p.dailyBestToday, 0);
      expect((await p.recordShift(p.dailyBoard.config, res(beans: 10))).newBest, isTrue);
      expect(p.dailyBestToday, 10);
    });

    test('the day comes from the seed (run crossing midnight)', () async {
      final p = await fresh();
      final c = p.dailyBoard.config; // started 10 March
      clock.now = DateTime(2026, 3, 11, 0, 1);
      final o = await p.recordShift(c, res(beans: 30));
      expect(o.dailyBonus, 100);
      expect(p.dailyDoneToday, isFalse, reason: 'it counted for 10 March');
      expect(p.regulars, 1, reason: 'yesterday finished, still shown');
      final o2 = await p.recordShift(p.dailyBoard.config, res(beans: 30));
      expect(o2.dailyBonus, 100, reason: '11 March is a new day');
      expect(o2.regulars, 2);
      expect(p.dailyDoneToday, isTrue);
    });

    test('Regulars: consecutive, month and year boundaries, missed day', () async {
      final p = await fresh();
      Future<int> finish(DateTime d) async {
        clock.now = d;
        return (await p.recordShift(p.dailyBoard.config, res())).regulars;
      }

      expect(await finish(DateTime(2025, 12, 30)), 1);
      expect(await finish(DateTime(2025, 12, 31)), 2);
      expect(await finish(DateTime(2026, 1, 1)), 3, reason: 'year boundary');
      expect(await finish(DateTime(2026, 1, 31)), 1, reason: 'missed days reset');
      expect(await finish(DateTime(2026, 2, 1)), 2, reason: 'month boundary');
      expect(await finish(DateTime(2026, 2, 28)), 1);
      expect(await finish(DateTime(2026, 3, 1)), 2, reason: 'end of February');
      expect(p.regularsBest, 3);

      clock.now = DateTime(2026, 3, 2);
      expect(p.regulars, 2, reason: 'yesterday finished: still shown');
      clock.now = DateTime(2026, 3, 3);
      expect(p.regulars, 0, reason: 'missed a day: shown as 0');
      expect(await finish(DateTime(2026, 3, 3)), 1);
      expect(p.regularsBest, 3);
    });

    test('leap day boundary', () {
      expect(previousDayKey(20280301), 20280229);
      expect(previousDayKey(20260301), 20260228);
      expect(previousDayKey(20260101), 20251231);
    });
  });

  group('Night Service', () {
    test('opens at 9, run counter seeds, best per terrace', () async {
      final p = await fresh({'tw_unlocked': 8});
      expect(p.nightOpen, isFalse);
      SharedPreferences.setMockInitialValues({'tw_unlocked': 9});
      final q = ProgressStore(await SharedPreferences.getInstance(), clock: clock.call);
      expect(q.nightOpen, isTrue);
      expect(q.nightRuns, 0);
      final c1 = await q.startNightService(0);
      expect(c1.seed, 77);
      expect(c1.mode, ShiftMode.lateRush);
      expect(q.nightRuns, 1);
      final c2 = await q.startNightService(1);
      expect(c2.seed, 78);
      expect(c2.terraceIndex, 1);
      expect(q.nightRuns, 2);

      var o = await q.recordShift(c1, res(beans: 300));
      expect(o.won, isFalse);
      expect(o.newBest, isTrue);
      expect(o.saucers, 0);
      o = await q.recordShift(c1, res(beans: 200));
      expect(o.newBest, isFalse);
      expect(q.nightBest(0), 300);
      expect(q.nightBest(1), 0);
      await q.recordShift(c2, res(beans: 120));
      expect(q.nightBest(1), 120);
      expect(q.pocket, 620);
      expect(q.stats.shiftsWon, 0);
    });
  });

  group('first day and reset', () {
    test('first day flag', () async {
      final p = await fresh();
      expect(p.firstDayDone, isFalse);
      await p.markFirstDayDone();
      expect(p.firstDayDone, isTrue);
    });

    test('reset wipes progress and keeps settings', () async {
      final p = await fresh({
        'tw_sfx': false,
        'tw_music': true,
        'tw_vibe': false,
        'tw_reduce_motion': true,
        'tw_pocket': 5000,
        'other_key': 1,
      });
      await winCampaign(p, 1, saucers: 3);
      await p.buyApron('tomato');
      await p.buyUpgrade('charm');
      await p.recordShift(p.dailyBoard.config, res(beans: 10));
      await p.markFirstDayDone();
      var notified = 0;
      p.addListener(() => notified++);
      await p.reset();
      expect(notified, 1);
      expect(p.unlocked, 1);
      expect(p.pocket, 0);
      expect(p.saucers(1), 0);
      expect(p.bestBeans(1), 0);
      expect(p.apron, 'teal');
      expect(p.ownedAprons, {'teal'});
      expect(p.upgradeLevel('charm'), 0);
      expect(p.sachets, isEmpty);
      expect(p.hasNewSachet, isFalse);
      expect(p.stats.shiftsPlayed, 0);
      expect(p.dailyDoneToday, isFalse);
      expect(p.regularsBest, 0);
      expect(p.firstDayDone, isFalse);
      final keys = p.prefs.getKeys();
      expect(keys.where((k) => k.startsWith('tw_')).toSet(),
          {'tw_sfx', 'tw_music', 'tw_vibe', 'tw_reduce_motion'});
      expect(p.prefs.getBool('tw_sfx'), isFalse);
      expect(p.prefs.getBool('tw_reduce_motion'), isTrue);
      expect(keys.contains('other_key'), isTrue);
    });

    test('changes notify listeners', () async {
      final p = await fresh({'tw_pocket': 1000});
      var n = 0;
      p.addListener(() => n++);
      await p.recordShift(shiftConfig(1), res(beans: 1));
      await p.buyUpgrade('sneakers');
      await p.buyApron('tomato');
      await p.wearApron('teal');
      await p.markFirstDayDone();
      expect(n, 5);
    });
  });
}
