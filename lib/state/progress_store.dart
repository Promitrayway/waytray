import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/locker_items.dart';
import '../data/sachets.dart';
import '../data/shift_targets.dart';
import '../data/shifts.dart';
import '../data/terraces.dart';
import '../engine/config.dart';
import '../engine/engine.dart';
import 'daily.dart';

/// Counters for the Sachet Tin tally (GDD §3.9).
class Stats {
  Stats({
    this.shiftsPlayed = 0,
    this.shiftsWon = 0,
    this.platesServed = 0,
    this.totalBeans = 0,
    this.bestStreak = 0,
    this.huffs = 0,
    this.catBumps = 0,
    this.cupsTaken = 0,
    this.vipServed = 0,
  });
  int shiftsPlayed;
  int shiftsWon;
  int platesServed;
  int totalBeans;
  int bestStreak;
  int huffs;
  int catBumps;
  int cupsTaken;
  int vipServed;

  Map<String, int> toJson() => {
        'shiftsPlayed': shiftsPlayed,
        'shiftsWon': shiftsWon,
        'platesServed': platesServed,
        'totalBeans': totalBeans,
        'bestStreak': bestStreak,
        'huffs': huffs,
        'catBumps': catBumps,
        'cupsTaken': cupsTaken,
        'vipServed': vipServed,
      };

  factory Stats.fromJson(Map<String, dynamic> j) => Stats(
        shiftsPlayed: _asInt(j['shiftsPlayed']),
        shiftsWon: _asInt(j['shiftsWon']),
        platesServed: _asInt(j['platesServed']),
        totalBeans: _asInt(j['totalBeans']),
        bestStreak: _asInt(j['bestStreak']),
        huffs: _asInt(j['huffs']),
        catBumps: _asInt(j['catBumps']),
        cupsTaken: _asInt(j['cupsTaken']),
        vipServed: _asInt(j['vipServed']),
      );
}

/// A saved JSON number as an int; anything else (missing, corrupt) is 0.
int _asInt(Object? v) => v is num && v.isFinite ? v.toInt() : 0;

/// What a finished shift changed (shown on the Receipt).
class RecordOutcome {
  const RecordOutcome({
    required this.won,
    required this.saucers,
    required this.newBest,
    required this.unlockedNext,
    required this.newSachets,
    required this.beansAdded,
    required this.dailyBonus,
    required this.regulars,
  });

  /// Campaign: met the 1-saucer target without closing early.
  /// Daily Board: finished without closing early. Night Service: false.
  final bool won;
  final int saucers;
  final bool newBest;
  final bool unlockedNext;
  final List<SachetInfo> newSachets;

  /// Beans added to the pocket (run beans + daily bonus).
  final int beansAdded;
  final int dailyBonus;

  /// Regulars streak after this run (Daily Board only; else current value).
  final int regulars;
}

/// All saved progress (GDD §8). Settings live in SettingsStore.
class ProgressStore extends ChangeNotifier {
  ProgressStore(this.prefs, {DateTime Function()? clock}) : clock = clock ?? DateTime.now;

  static Future<ProgressStore> load({DateTime Function()? clock}) async =>
      ProgressStore(await SharedPreferences.getInstance(), clock: clock);

  final SharedPreferences prefs;
  final DateTime Function() clock;

  // ---- keys (GDD §8)
  static const _keyBest = 'tw_best';
  static const _keySaucers = 'tw_saucers';
  static const _keyUnlocked = 'tw_unlocked';
  static const _keyPocket = 'tw_pocket';
  static const _keyKit = 'tw_kit';
  static const _keyAprons = 'tw_aprons';
  static const _keyApron = 'tw_apron';
  static const _keySachets = 'tw_sachets';
  static const _keyNewSachet = 'tw_new_sachet';
  static const _keyTally = 'tw_tally';
  static const _keyNightBest = 'tw_night_best';
  static const _keyLateRuns = 'tw_late_runs';
  static const _keyDailyDay = 'tw_daily_day';
  static const _keyDailyBest = 'tw_daily_best';
  static const _keyRegulars = 'tw_regulars';
  static const _keyRegularsBest = 'tw_regulars_best';
  static const _keyFirstDayDone = 'tw_first_day_done';

  /// Keys that survive "Reset Progress".
  static const keptOnReset = {'tw_sfx', 'tw_music', 'tw_vibe', 'tw_reduce_motion'};

  static const int dailyBonusBeans = 100;

  int get _today => dayKeyOf(clock());

  /// A saved JSON map; missing, corrupt or wrongly typed values read as {}.
  Map<String, dynamic> _readMap(String key) {
    try {
      final raw = prefs.getString(key);
      if (raw == null) return {};
      final v = jsonDecode(raw);
      return v is Map<String, dynamic> ? v : {};
    } catch (_) {
      return {};
    }
  }

  Map<String, int> _readIntMap(String key) => _readMap(key).map((k, v) => MapEntry(k, _asInt(v)));

  Future<void> _writeMap(String key, Map<String, Object?> m) =>
      prefs.setString(key, jsonEncode(m));

  // ---- campaign
  /// Highest opened sitting number (1..43).
  int get unlocked => (prefs.getInt(_keyUnlocked) ?? 1).clamp(1, kShiftCount);
  bool isShiftOpen(int shift) => shift <= unlocked;
  bool isTerraceOpen(int terraceIndex) => unlocked >= kTerraces[terraceIndex].firstShift;
  int bestBeans(int shift) => _readIntMap(_keyBest)['$shift'] ?? 0;
  int saucers(int shift) => _readIntMap(_keySaucers)['$shift'] ?? 0;
  int get totalSaucers => _readIntMap(_keySaucers).values.fold(0, (a, b) => a + b);
  int terraceSaucers(int terraceIndex) {
    final t = kTerraces[terraceIndex];
    final m = _readIntMap(_keySaucers);
    var sum = 0;
    for (var s = t.firstShift; s <= t.lastShift; s++) {
      sum += m['$s'] ?? 0;
    }
    return sum;
  }

  /// Sittings with at least one saucer in the terrace.
  int terraceWon(int terraceIndex) {
    final t = kTerraces[terraceIndex];
    final m = _readIntMap(_keySaucers);
    var n = 0;
    for (var s = t.firstShift; s <= t.lastShift; s++) {
      if ((m['$s'] ?? 0) > 0) n++;
    }
    return n;
  }

  // ---- pocket and Locker
  int get pocket => math.max(0, prefs.getInt(_keyPocket) ?? 0);
  int get lifetimeBeans => stats.totalBeans;
  int upgradeLevel(String id) => _readIntMap(_keyKit)[id] ?? 0;
  Upgrades get upgrades => Upgrades(
      sneakers: upgradeLevel('sneakers'), tray: upgradeLevel('tray'), charm: upgradeLevel('charm'));

  UpgradeItem? _upgradeItem(String id) {
    for (final u in kUpgrades) {
      if (u.id == id) return u;
    }
    return null;
  }

  /// Price of the next level, or null at max.
  int? nextUpgradePrice(String id) {
    final item = _upgradeItem(id);
    if (item == null) return null;
    final level = upgradeLevel(id);
    return level >= item.maxLevel ? null : item.prices[level];
  }

  Future<bool> buyUpgrade(String id) async {
    final price = nextUpgradePrice(id);
    if (price == null || pocket < price) return false;
    final kit = _readIntMap(_keyKit);
    kit[id] = (kit[id] ?? 0) + 1;
    // Both writes start before the first await: shared_preferences updates
    // its cache at once, so a second tap mid-save sees the new level and
    // pocket (no double charge for one level).
    await Future.wait([
      prefs.setInt(_keyPocket, pocket - price),
      _writeMap(_keyKit, kit),
    ]);
    await _awardSachets(_earnedSachets());
    notifyListeners();
    return true;
  }

  Set<String> get ownedAprons {
    final out = <String>{'teal'};
    try {
      final raw = prefs.getString(_keyAprons);
      if (raw == null) return out;
      final v = jsonDecode(raw);
      if (v is List) out.addAll(v.whereType<String>());
    } catch (_) {
      // keep the default
    }
    return out;
  }

  String get apron => prefs.getString(_keyApron) ?? 'teal';

  Future<bool> buyApron(String id) async {
    ApronItem? item;
    for (final a in kAprons) {
      if (a.id == id) item = a;
    }
    if (item == null || ownedAprons.contains(id) || pocket < item.price) return false;
    // All writes start before the first await (see buyUpgrade).
    await Future.wait([
      prefs.setInt(_keyPocket, pocket - item.price),
      prefs.setString(_keyAprons, jsonEncode([...ownedAprons, id])),
      prefs.setString(_keyApron, id),
    ]);
    notifyListeners();
    return true;
  }

  Future<void> wearApron(String id) async {
    if (!ownedAprons.contains(id) || apron == id) return;
    await prefs.setString(_keyApron, id);
    notifyListeners();
  }

  // ---- sachets and tally
  /// Won sachets: id → date won.
  Map<String, DateTime> get sachets {
    final out = <String, DateTime>{};
    _readMap(_keySachets).forEach((k, v) {
      final d = v is String ? DateTime.tryParse(v) : null;
      if (d != null) out[k] = d;
    });
    return out;
  }

  /// A sachet was won since the Sachet Tin was last opened.
  bool get hasNewSachet => prefs.getBool(_keyNewSachet) ?? false;
  Future<void> clearNewSachet() async {
    if (!hasNewSachet) return;
    await prefs.setBool(_keyNewSachet, false);
    notifyListeners();
  }

  Stats get stats => Stats.fromJson(_readMap(_keyTally));

  // ---- Night Service
  /// Opens once `unlocked >= 9` (Bakery Corner No. 8 won).
  bool get nightOpen => unlocked >= 9;
  int nightBest(int terraceIndex) => _readIntMap(_keyNightBest)['$terraceIndex'] ?? 0;
  int get nightRuns => prefs.getInt(_keyLateRuns) ?? 0;

  /// Config for a new Night Service run (seed = nightRuns + 77) and counts
  /// the run as started (`tw_late_runs` + 1).
  Future<ShiftConfig> startNightService(int terraceIndex) async {
    final runs = nightRuns;
    final config = lateRushConfig(terraceIndex, runs + 77);
    await prefs.setInt(_keyLateRuns, runs + 1);
    notifyListeners();
    return config;
  }

  // ---- The Daily Board and Regulars
  /// Today's board. Start a run with `dailyBoard.config`; the run's day is
  /// carried in its seed, so a run crossing midnight counts for its start day.
  DailySpecial get dailyBoard => specialFor(dayKeyOf(clock()), unlocked);
  bool get dailyDoneToday => prefs.getInt(_keyDailyDay) == _today;
  int get dailyBestToday {
    final m = _readMap(_keyDailyBest);
    return m['day'] == _today ? _asInt(m['beans']) : 0;
  }

  /// Shown streak: 0 if the last finished day is before yesterday.
  int get regulars {
    final last = prefs.getInt(_keyDailyDay);
    if (last == null || last < previousDayKey(_today)) return 0;
    return prefs.getInt(_keyRegulars) ?? 0;
  }

  int get regularsBest => prefs.getInt(_keyRegularsBest) ?? 0;

  // ---- First Day
  bool get firstDayDone => prefs.getBool(_keyFirstDayDone) ?? false;
  Future<void> markFirstDayDone() async {
    await prefs.setBool(_keyFirstDayDone, true);
    notifyListeners();
  }

  /// Saves a finished run of any mode (not tutorial) and returns what changed.
  /// For Night Service also saves the terrace best.
  Future<RecordOutcome> recordShift(ShiftConfig config, ShiftResult result) async {
    if (config.mode == ShiftMode.tutorial) {
      return RecordOutcome(
          won: false, saucers: 0, newBest: false, unlockedNext: false, newSachets: const [],
          beansAdded: 0, dailyBonus: 0, regulars: regulars);
    }
    final beans = result.beans;
    var won = false;
    var gotSaucers = 0;
    var newBest = false;
    var unlockedNext = false;
    var dailyBonus = 0;
    var nightBig = false;

    switch (config.mode) {
      case ShiftMode.campaign:
        final n = config.number;
        final targets = targetsFor(n);
        won = !result.closedEarly && beans >= targets.one;
        gotSaucers = won ? targets.saucersFor(beans) : 0;
        final best = _readIntMap(_keyBest);
        newBest = beans > (best['$n'] ?? 0);
        if (newBest) {
          best['$n'] = beans;
          await _writeMap(_keyBest, best);
        }
        final sau = _readIntMap(_keySaucers);
        if (gotSaucers > (sau['$n'] ?? 0)) {
          sau['$n'] = gotSaucers;
          await _writeMap(_keySaucers, sau);
        }
        if (won) {
          final before = unlocked;
          final after = (n + 1 > before ? n + 1 : before).clamp(1, kShiftCount);
          if (after > before) {
            await prefs.setInt(_keyUnlocked, after);
            unlockedNext = true;
          }
        }
      case ShiftMode.special:
        final day = dayKeyOfSeed(config.seed);
        won = !result.closedEarly;
        final last = prefs.getInt(_keyDailyDay);
        if (won && (last == null || day > last)) {
          dailyBonus = dailyBonusBeans;
          final streak = last != null && last == previousDayKey(day)
              ? (prefs.getInt(_keyRegulars) ?? 0) + 1
              : 1;
          await prefs.setInt(_keyDailyDay, day);
          await prefs.setInt(_keyRegulars, streak);
          if (streak > regularsBest) await prefs.setInt(_keyRegularsBest, streak);
        }
        final db = _readMap(_keyDailyBest);
        final prev = db['day'] == day ? _asInt(db['beans']) : 0;
        newBest = beans > prev;
        if (newBest || db['day'] != day) {
          await _writeMap(_keyDailyBest, {'day': day, 'beans': newBest ? beans : prev});
        }
      case ShiftMode.lateRush:
        final t = config.terraceIndex;
        final nb = _readIntMap(_keyNightBest);
        newBest = beans > (nb['$t'] ?? 0);
        if (newBest) {
          nb['$t'] = beans;
          await _writeMap(_keyNightBest, nb);
        }
        nightBig = beans >= 1000;
      case ShiftMode.tutorial:
        break;
    }

    final added = beans + dailyBonus;
    await prefs.setInt(_keyPocket, pocket + added);

    final s = stats;
    s.shiftsPlayed++;
    if (config.mode == ShiftMode.campaign && won) s.shiftsWon++;
    s.platesServed += result.served;
    s.totalBeans += added;
    if (result.bestStreak > s.bestStreak) s.bestStreak = result.bestStreak;
    s.huffs += result.huffs;
    s.catBumps += result.catBumps;
    s.cupsTaken += result.cupsTaken;
    s.vipServed += result.vipServed;
    await _writeMap(_keyTally, s.toJson());

    final earned = _earnedSachets(
      result: result,
      wonNoHuffs: won && result.huffs == 0 && config.mode != ShiftMode.lateRush,
      night1000: nightBig,
    );
    final fresh = await _awardSachets(earned);

    notifyListeners();
    return RecordOutcome(
      won: won,
      saucers: gotSaucers,
      newBest: newBest,
      unlockedNext: unlockedNext,
      newSachets: fresh,
      beansAdded: added,
      dailyBonus: dailyBonus,
      regulars: regulars,
    );
  }

  /// Sachet ids whose condition (GDD §7.3) holds now; per-run ones from
  /// [result] when given.
  Set<String> _earnedSachets({ShiftResult? result, bool wonNoHuffs = false, bool night1000 = false}) {
    final s = stats;
    final total = totalSaucers;
    final out = <String>{
      if (s.platesServed >= 1) 'first_plate',
      if (result != null && result.trayFilled) 'full_tray',
      if (result != null && result.bestStreak >= 5) 'streak5',
      if (result != null && result.bestStreak >= 8) 'streak8',
      if (result != null && result.maxRushServed >= 6) 'bus6',
      if (wonNoHuffs) 'no_huffs',
      if (s.catBumps >= 10) 'cat_friend',
      if (s.cupsTaken >= 10) 'cups10',
      if (s.vipServed >= 10) 'vip10',
      if (saucers(kTerraces[0].lastShift) > 0) 'bakery',
      if (saucers(kTerraces[1].lastShift) > 0) 'fountain',
      if (saucers(kTerraces[2].lastShift) > 0) 'garden',
      if (saucers(kTerraces[3].lastShift) > 0) 'harbor',
      if (total >= 30) 'saucers30',
      if (total >= kSaucerCount) 'saucers129',
      if (night1000) 'night1000',
      if ((prefs.getInt(_keyRegulars) ?? 0) >= 7) 'regular7',
      if (kUpgrades.every((u) => upgradeLevel(u.id) >= u.maxLevel)) 'kitted',
    };
    return out;
  }

  /// Saves the not-yet-won sachets among [ids] with today's date; returns them
  /// in kSachets order.
  Future<List<SachetInfo>> _awardSachets(Set<String> ids) async {
    final won = _readMap(_keySachets);
    final fresh = kSachets.where((x) => ids.contains(x.id) && !won.containsKey(x.id)).toList();
    if (fresh.isEmpty) return const [];
    final now = clock();
    final date = '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    for (final x in fresh) {
      won[x.id] = date;
    }
    await _writeMap(_keySachets, won);
    await prefs.setBool(_keyNewSachet, true);
    return fresh;
  }

  /// Hand in apron: wipe everything but settings.
  Future<void> reset() async {
    final keys = prefs.getKeys().where((k) => k.startsWith('tw_') && !keptOnReset.contains(k)).toList();
    for (final k in keys) {
      await prefs.remove(k);
    }
    notifyListeners();
  }
}
