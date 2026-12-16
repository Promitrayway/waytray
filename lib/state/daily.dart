import '../data/shifts.dart';
import '../engine/config.dart';
import '../engine/rng.dart';

/// Local-date key yyyymmdd.
int dayKeyOf(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

/// Local date of a yyyymmdd key.
DateTime dateOfDayKey(int key) => DateTime(key ~/ 10000, (key ~/ 100) % 100, key % 100);

/// The key of the day before [key] (handles month and year boundaries).
int previousDayKey(int key) {
  final d = dateOfDayKey(key);
  return dayKeyOf(DateTime(d.year, d.month, d.day - 1));
}

/// The Daily Board day of a finished special run (fixed when it started).
int dayKeyOfSeed(int seed) => (seed - 11) ~/ 31;

/// The Daily Board (GDD §7.1).
class DailySpecial {
  const DailySpecial(this.dayKey, this.config, this.twist);
  final int dayKey;

  /// mode = ShiftMode.special, run seed = dayKey * 31 + 11, twist applied (pick RNG seed dayKey * 31 + 7).
  final ShiftConfig config;
  final Twist twist;
}

const List<Twist> _twists = [Twist.busyDay, Twist.vipDay, Twist.cupDay];

/// Picks the sitting (among 1..[unlocked]) and twist for [dayKey].
/// The day of a finished run is `(config.seed - 11) ~/ 31`.
DailySpecial specialFor(int dayKey, int unlocked) {
  final open = unlocked.clamp(1, kShifts.length);
  final pick = Rng(dayKey * 31 + 7);
  final sitting = 1 + pick.nextInt(open);
  final twist = _twists[pick.nextInt(3)];
  final base = shiftConfig(sitting)
      .copyWith(mode: ShiftMode.special, seed: dayKey * 31 + 11, twist: twist);
  final config = switch (twist) {
    Twist.busyDay => base.copyWith(rushAt: [
        (base.length * 0.30).roundToDouble(),
        (base.length * 0.70).roundToDouble(),
      ]),
    Twist.vipDay => base.copyWith(vip: 0.4),
    Twist.cupDay => base.copyWith(cup: true, cupFirst: 8, cupGap: 10),
    Twist.none => base,
  };
  return DailySpecial(dayKey, config, twist);
}
