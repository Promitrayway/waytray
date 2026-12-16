import '../engine/config.dart';
import 'terraces.dart';

/// One half of a terrace ramp (GDD §6.2): dials interpolate from start to end.
class _Half {
  const _Half(this.layout, this.count, this.a, this.b,
      {this.bellFrom = 0, this.cat = false, this.cup = false});
  final String layout;
  final int count;
  final List<double> a; // tables, arrive, patience, length, vip
  final List<double> b;

  /// First index in this half (0-based) that gets the Tour Bus.
  final int bellFrom;
  final bool cat;
  final bool cup;
}

const List<List<_Half>> _ramp = [
  [
    _Half('bakery_a', 4, [4, 6.0, 26, 60, 0], [4, 5.0, 24, 70, 0], bellFrom: 2),
    _Half('bakery_b', 4, [6, 5.0, 25, 75, 0], [6, 4.2, 23, 75, 0]),
  ],
  [
    _Half('fountain_a', 5, [6, 5.0, 25, 75, 0], [6, 4.2, 24, 75, 0], cat: true),
    _Half('fountain_b', 5, [8, 5.6, 31, 75, 0], [8, 4.8, 30, 80, 0], cat: true, cup: true),
  ],
  [
    _Half('garden_a', 6, [8, 5.4, 31, 80, 0], [8, 4.5, 30, 80, 0], cat: true, cup: true),
    _Half('garden_b', 6, [10, 5.2, 30, 80, 0], [10, 4.4, 29, 85, 0], cat: true, cup: true),
  ],
  [
    _Half('harbor_a', 6, [10, 5.6, 33, 85, 0.15], [10, 4.8, 32, 85, 0.25], cat: true, cup: true),
    _Half('harbor_b', 7, [12, 6.2, 38, 85, 0.20], [12, 5.4, 37, 90, 0.30], cat: true, cup: true),
  ],
];

double _lerp(double a, double b, double f) => a + (b - a) * f;

// Dart's round() is half-away-from-zero, i.e. round-half-up for the positive
// values used here, matching rhu() in the prototype.
double _round(double v, int places) {
  final m = places == 2 ? 100 : 10;
  return (v * m).roundToDouble() / m;
}

List<ShiftConfig> _build() {
  final out = <ShiftConfig>[];
  for (var t = 0; t < _ramp.length; t++) {
    for (final h in _ramp[t]) {
      for (var i = 0; i < h.count; i++) {
        final f = h.count == 1 ? 0.0 : i / (h.count - 1);
        final length = _lerp(h.a[3], h.b[3], f).round();
        final number = out.length + 1;
        final bell = i >= h.bellFrom;
        out.add(ShiftConfig(
          number: number,
          terraceIndex: t,
          layoutId: h.layout,
          tables: _lerp(h.a[0], h.b[0], f).round(),
          arrive: _round(_lerp(h.a[1], h.b[1], f), 2),
          patience: _round(_lerp(h.a[2], h.b[2], f), 1),
          length: length,
          rushAt: bell ? [(length * 0.55).roundToDouble()] : const [],
          cat: h.cat,
          cup: h.cup,
          vip: _round(_lerp(h.a[4], h.b[4], f), 2),
          seed: 7300 + 13 * number,
        ));
      }
    }
  }
  return out;
}

/// The 43 campaign sittings, index 0 = sitting 1.
final List<ShiftConfig> kShifts = _build();

/// Config of campaign sitting [number] (1..43).
ShiftConfig shiftConfig(int number) => kShifts[number - 1];

/// Sittings of terrace [index].
List<ShiftConfig> shiftsOfTerrace(int index) =>
    kShifts.where((s) => s.terraceIndex == index).toList();

/// Sanity: the ramp must give the GDD counts.
final bool kShiftCountsMatch = kShifts.length == kShiftCount &&
    List.generate(4, (i) => shiftsOfTerrace(i).length).join(',') ==
        kTerraces.map((t) => t.shiftCount).join(',');

/// Night Service config (GDD §3.11): the terrace's layout B with the dials of
/// the first sitting of its B half; no timer; the engine shrinks `arrive` 3 %
/// every 15 s (floor 2.6 s) and sends a Tour Bus every 45 s.
ShiftConfig lateRushConfig(int terraceIndex, int seed) {
  final t = kTerraces[terraceIndex];
  final firstB = kShifts.firstWhere((s) => s.terraceIndex == terraceIndex && s.layoutId == t.layoutB);
  return firstB.copyWith(mode: ShiftMode.lateRush, seed: seed, length: 0, rushAt: const []);
}
