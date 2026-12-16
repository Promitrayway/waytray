/// What kind of run a shift is.
enum ShiftMode { campaign, special, lateRush, tutorial }

/// Today's Special twists (GDD §7.1).
enum Twist { none, busyDay, vipDay, cupDay }

/// Every dial of one shift (GDD §6.1). Immutable.
class ShiftConfig {
  const ShiftConfig({
    required this.number,
    required this.terraceIndex,
    required this.layoutId,
    required this.tables,
    required this.arrive,
    required this.patience,
    required this.length,
    required this.rushAt,
    required this.cat,
    required this.cup,
    required this.vip,
    required this.seed,
    this.mode = ShiftMode.campaign,
    this.twist = Twist.none,
    this.cupFirst = 18,
    this.cupGap = 20,
    this.cook = 3.0,
    this.eat = 5.0,
  });

  /// Campaign sitting number 1..43 (the shift a special/late run is based on;
  /// 0 for tutorial).
  final int number;

  /// 0..3 into kTerraces.
  final int terraceIndex;
  final String layoutId;

  /// How many tables (in reading order) get guests.
  final int tables;

  /// Mean seconds between guests.
  final double arrive;
  final double patience;

  /// Seconds; 0 = no timer (Late Rush, tutorial).
  final int length;

  /// Tour Bus start times in seconds (each lasts 12 s). Night Service
  /// ignores this: a bus every 45 s.
  final List<double> rushAt;
  final bool cat;
  final bool cup;

  /// VIP chance 0..1.
  final double vip;
  final int seed;
  final ShiftMode mode;
  final Twist twist;
  final double cupFirst;
  final double cupGap;
  final double cook;
  final double eat;

  ShiftConfig copyWith({
    int? seed,
    ShiftMode? mode,
    Twist? twist,
    List<double>? rushAt,
    double? vip,
    bool? cup,
    double? cupFirst,
    double? cupGap,
    int? length,
    int? tables,
  }) =>
      ShiftConfig(
        number: number,
        terraceIndex: terraceIndex,
        layoutId: layoutId,
        tables: tables ?? this.tables,
        arrive: arrive,
        patience: patience,
        length: length ?? this.length,
        rushAt: rushAt ?? this.rushAt,
        cat: cat,
        cup: cup ?? this.cup,
        vip: vip ?? this.vip,
        seed: seed ?? this.seed,
        mode: mode ?? this.mode,
        twist: twist ?? this.twist,
        cupFirst: cupFirst ?? this.cupFirst,
        cupGap: cupGap ?? this.cupGap,
        cook: cook,
        eat: eat,
      );
}

/// Locker upgrade levels (0..2 each) and what they do (GDD §3.8).
class Upgrades {
  const Upgrades({this.sneakers = 0, this.tray = 0, this.charm = 0});
  static const none = Upgrades();

  final int sneakers;
  final int tray;
  final int charm;

  double get speedMult => 1 + 0.10 * sneakers;
  int get capacity => 2 + tray;
  double get patienceMult => 1 + 0.10 * charm;
}

/// Saucer thresholds of one shift (GDD §6.4).
class Targets {
  const Targets(this.one, this.two, this.three);
  final int one;
  final int two;
  final int three;

  int saucersFor(int beans) =>
      beans >= three ? 3 : beans >= two ? 2 : beans >= one ? 1 : 0;
}
