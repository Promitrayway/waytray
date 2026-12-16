import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Settings switches (GDD §3.12). Never wiped by "Reset Progress".
class SettingsStore extends ChangeNotifier {
  SettingsStore(this._prefs);

  static Future<SettingsStore> load() async =>
      SettingsStore(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  bool get sfx => _prefs.getBool('tw_sfx') ?? true;
  bool get music => _prefs.getBool('tw_music') ?? true;
  bool get vibe => _prefs.getBool('tw_vibe') ?? true;
  bool get reduceMotion => _prefs.getBool('tw_reduce_motion') ?? false;

  Future<void> setSfx(bool v) => _set('tw_sfx', v);
  Future<void> setMusic(bool v) => _set('tw_music', v);
  Future<void> setVibe(bool v) => _set('tw_vibe', v);
  Future<void> setReduceMotion(bool v) => _set('tw_reduce_motion', v);

  Future<void> _set(String key, bool v) async {
    await _prefs.setBool(key, v);
    notifyListeners();
  }
}
