/// mulberry32 — identical to `Rng` in docs/prototype/shift_sim.py so a seed
/// gives the same shift on every device and in the prototype.
class Rng {
  Rng(int seed) : _a = seed & 0xFFFFFFFF;

  int _a;

  /// Next value in [0, 1).
  double next() {
    _a = (_a + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = _a;
    t = _imul(t ^ (t >>> 15), t | 1);
    t ^= (t + _imul(t ^ (t >>> 7), t | 61)) & 0xFFFFFFFF;
    return ((t ^ (t >>> 14)) & 0xFFFFFFFF) / 4294967296.0;
  }

  /// Uniform int in [0, n).
  int nextInt(int n) => (next() * n).floor();

  static int _imul(int a, int b) => (a * b) & 0xFFFFFFFF;
}
