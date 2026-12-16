// Campaign proofs for phase 3 (docs/phases/phase-03-shift-data.md).
import 'package:flutter_test/flutter_test.dart';
import 'package:trayway/data/layouts.dart';
import 'package:trayway/data/shift_targets.dart';
import 'package:trayway/data/shifts.dart';
import 'package:trayway/data/terraces.dart';
import 'package:trayway/engine/bot.dart';
import 'package:trayway/engine/config.dart';
import 'package:trayway/engine/engine.dart';
import 'package:trayway/engine/layout.dart';

/// Seeds per sitting for the winnability checks: the same 60 seeds
/// (seed + k × 101) tool/tune_shifts.dart tunes on, so the shares here equal
/// its printed c.win / s.win columns (≈15 s for all 43 sittings).
const int _seeds = 60;

/// Seeds per terrace for the Night Service check.
const int _lateSeeds = 12;

/// GDD §2.4: a win needs the timer to run out (no close) and beans ≥ one.
bool _wins(ShiftResult r, Targets t) => !r.closedEarly && r.beans >= t.one;

bool _hasReachableNeighbour(Layout l, Pos p) =>
    kDirs.any((d) => l.reachableFromStart.contains(Pos(p.x + d.x, p.y + d.y)));

void main() {
  group('campaign shape', () {
    test('43 sittings, 8/10/12/13 per terrace', () {
      expect(kShifts.length, 43);
      expect(kShiftTargets.length, 43);
      expect([for (var i = 0; i < 4; i++) shiftsOfTerrace(i).length], [8, 10, 12, 13]);
      expect(kShiftCountsMatch, isTrue);
      for (var i = 0; i < kShifts.length; i++) {
        expect(kShifts[i].number, i + 1);
        expect(kShifts[i].seed, 7300 + 13 * (i + 1));
      }
    });

    test('tables fit the layout; tables, hatch and bar are reachable', () {
      for (final c in kShifts) {
        final l = layoutById(c.layoutId);
        expect(c.tables, lessThanOrEqualTo(l.tables.length), reason: 'No. ${c.number}');
        expect(l.isWalkable(l.start), isTrue, reason: '${l.id} start');
        for (final t in l.tables.take(c.tables)) {
          expect(_hasReachableNeighbour(l, t), isTrue, reason: '${l.id} table $t');
        }
        expect(_hasReachableNeighbour(l, l.hatch), isTrue, reason: '${l.id} hatch');
        final bar = l.dessertBar;
        if (bar != null) {
          expect(_hasReachableNeighbour(l, bar), isTrue, reason: '${l.id} bar');
        }
      }
    });

    test('targets strictly increase 1 < 2 < 3', () {
      for (var n = 1; n <= 43; n++) {
        final t = targetsFor(n);
        expect(t.one, greaterThan(0), reason: 'Level $n');
        expect(t.one < t.two && t.two < t.three, isTrue,
            reason: 'No. $n: ${t.one}/${t.two}/${t.three}');
      }
    });

    test('within each half the last arrive ≤ the first', () {
      for (final t in kTerraces) {
        for (final id in [t.layoutA, t.layoutB]) {
          final half = kShifts.where((s) => s.layoutId == id).toList();
          expect(half, isNotEmpty, reason: id);
          expect(half.last.arrive, lessThanOrEqualTo(half.first.arrive), reason: id);
        }
      }
    });
  });

  group('every sitting is winnable', () {
    for (final c in kShifts) {
      test('No. ${c.number} (${c.layoutId})', () {
        final l = layoutById(c.layoutId);
        final t = targetsFor(c.number);
        var casualWins = 0;
        var skilledWins = 0;
        for (var k = 0; k < _seeds; k++) {
          final cfg = c.copyWith(seed: c.seed + k * 101);
          if (_wins(Bot.simulate(cfg, l, skilled: false), t)) casualWins++;
          if (_wins(Bot.simulate(cfg, l, skilled: true), t)) skilledWins++;
        }
        // Harbor B is the finale half: GDD §6.2 measures 8–20 % of skilled
        // runs closed early there, so 80 % wins is out of reach by design;
        // the tuned share is 75–85 % (No. 37–43), hence ≥ 70 %.
        final skilledMin = c.layoutId == 'harbor_b' ? 0.7 : 0.8;
        expect(skilledWins / _seeds, greaterThanOrEqualTo(skilledMin),
            reason: 'skilled wins $skilledWins/$_seeds');
        final casualMin = c.terraceIndex < 2 ? 0.5 : 0.3;
        expect(casualWins / _seeds, greaterThanOrEqualTo(casualMin),
            reason: 'casual wins $casualWins/$_seeds');

        // The fixed sitting seed: the skilled bot reaches the 1-saucer beans
        // (the tuner guarantees this) and the seed itself is winnable. The
        // skilled bot can close early on a seed through Biscuit bump loops
        // (its routes ignore the cat), so a casual win also proves the seed.
        final fixedSkilled = Bot.simulate(c, l, skilled: true);
        expect(fixedSkilled.beans, greaterThanOrEqualTo(t.one),
            reason: 'fixed seed skilled beans ${fixedSkilled.beans} < ${t.one}');
        expect(
            _wins(fixedSkilled, t) || _wins(Bot.simulate(c, l, skilled: false), t),
            isTrue,
            reason: 'fixed seed not won by either bot');
      });
    }
  });

  group('Night Service', () {
    for (var ti = 0; ti < kTerraces.length; ti++) {
      test('${kTerraces[ti].name}: skilled survives ≥ 60 s on average', () {
        var sum = 0.0;
        for (var k = 0; k < _lateSeeds; k++) {
          final cfg = lateRushConfig(ti, 77 + k);
          expect(cfg.mode, ShiftMode.lateRush);
          expect(cfg.layoutId, kTerraces[ti].layoutB);
          sum += Bot.simulate(cfg, layoutById(cfg.layoutId), skilled: true).seconds;
        }
        expect(sum / _lateSeeds, greaterThanOrEqualTo(60));
      });
    }
  });
}
