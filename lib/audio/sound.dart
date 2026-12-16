// Phase 9: sound, music and haptics. Every plugin call is guarded so a
// missing audio backend (tests, odd web browsers) can never crash the game.
import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../state/settings_store.dart';

enum Sfx { tap, draw, pickup, deliver, streak, huff, bus, cup, cat, stamp, win, lose, unlock, buy }

abstract final class Sound {
  /// Tests set this to true so no plugin is touched.
  static bool disabled = false;

  // DESIGN_LANGUAGE "Sound style": music 0.45, sfx 0.8; paused ducks to 30 %.
  static const double _sfxVolume = 0.8;
  static const double _musicVolume = 0.45;
  static const double _duckFactor = 0.3;
  static const int _poolSize = 3;
  static const int _throttleMs = 40;
  static const Duration _crossfade = Duration(milliseconds: 600);

  static SettingsStore? _settings;
  static bool _ready = false;
  static final Stopwatch _clock = Stopwatch()..start();

  static final Map<Sfx, List<AudioPlayer>> _pools = {};
  static final Map<Sfx, int> _next = {};
  static final Map<Sfx, int> _lastAt = {};

  static AudioPlayer? _bed;
  static AudioPlayer? _rushLayer;
  static int _musicUsers = 0; // screens that asked for music (start/stop pairs)
  static Future<void>? _loopsLoading;
  static bool _musicPlaying = false; // the two loop players are running
  static bool _backgrounded = false;
  static bool _rush = false;
  static bool _ducked = false;
  static double _rushMix = 0; // 0 = bed only, 1 = rush layer fully in
  static Timer? _fade;
  static _Lifecycle? _lifecycle;

  /// Call once at startup.
  static Future<void> init(SettingsStore settings) async {
    _settings = settings;
    if (disabled || _ready) return;
    _ready = true;
    settings.addListener(_onSettings);
    try {
      _lifecycle = _Lifecycle();
      WidgetsBinding.instance.addObserver(_lifecycle!);
    } catch (_) {}
    try {
      // Our own players must never steal focus from each other (the music
      // bed would stop on the first plate clink otherwise).
      await AudioPlayer.global.setAudioContext(
          AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
    } catch (_) {}
    // Load the sfx pools in the background so the first frame isn't held up.
    unawaited(_loadPools());
  }

  static Future<void> _loadPools() async {
    for (final sfx in Sfx.values) {
      final pool = <AudioPlayer>[];
      for (var i = 0; i < _poolSize; i++) {
        final p = await _make('${sfx.name}_$i');
        if (p == null) continue;
        try {
          await p.setPlayerMode(PlayerMode.lowLatency);
        } catch (_) {}
        try {
          await p.setReleaseMode(ReleaseMode.stop);
          await p.setSource(AssetSource('sfx/${sfx.name}.wav'));
          await p.setVolume(_sfxVolume);
        } catch (_) {}
        pool.add(p);
      }
      _pools[sfx] = pool;
    }
  }

  static Future<AudioPlayer?> _make(String id) async {
    try {
      return AudioPlayer(playerId: 'tw_$id');
    } catch (_) {
      return null;
    }
  }

  /// [pitch] 1.0 = normal (streak chime steps up).
  static void play(Sfx sfx, {double pitch = 1.0}) {
    if (disabled || !_ready || _backgrounded) return;
    if (!(_settings?.sfx ?? true)) return;
    final now = _clock.elapsedMilliseconds;
    final last = _lastAt[sfx];
    if (last != null && now - last < _throttleMs) return;
    _lastAt[sfx] = now;
    final pool = _pools[sfx];
    if (pool == null || pool.isEmpty) return;
    final i = (_next[sfx] ?? 0) % pool.length;
    _next[sfx] = i + 1;
    unawaited(_fire(pool[i], sfx, pitch));
  }

  static Future<void> _fire(AudioPlayer p, Sfx sfx, double pitch) async {
    try {
      await p.stop();
    } catch (_) {}
    if (pitch != 1.0 || sfx == Sfx.streak) {
      // Low-latency players may refuse a rate change; the chime then just
      // plays at its own pitch.
      try {
        await p.setPlaybackRate(pitch.clamp(0.5, 2.0));
      } catch (_) {}
    }
    try {
      await p.resume();
    } catch (_) {
      // Source may have been dropped by the platform; reload once.
      try {
        await p.play(AssetSource('sfx/${sfx.name}.wav'), volume: _sfxVolume);
      } catch (_) {}
    }
  }

  /// Café music bed (respects the Music setting). Calls pair with
  /// [stopMusic]: a screen replacing another (Next sitting) starts before the
  /// old one stops, so music keeps playing while any caller still wants it.
  static void startMusic() {
    _musicUsers++;
    if (disabled) return;
    _fade?.cancel();
    _rush = false;
    _rushMix = 0;
    _applyVolumes();
    unawaited(_syncMusic());
  }

  static void stopMusic() {
    if (_musicUsers > 0) _musicUsers--;
    if (disabled) return;
    unawaited(_syncMusic());
  }

  /// True while at least one screen wants the music bed.
  @visibleForTesting
  static bool get musicWanted => _musicUsers > 0;

  @visibleForTesting
  static void debugResetMusic() => _musicUsers = 0;

  /// Crossfade to/from the Tour Bus layer.
  static void setRush(bool on) {
    if (disabled || _rush == on) return;
    _rush = on;
    _fade?.cancel();
    if (!_musicPlaying) {
      _rushMix = on ? 1 : 0;
      return;
    }
    const steps = 20;
    final from = _rushMix;
    final to = on ? 1.0 : 0.0;
    var k = 0;
    _fade = Timer.periodic(Duration(milliseconds: _crossfade.inMilliseconds ~/ steps), (t) {
      k++;
      _rushMix = from + (to - from) * (k / steps);
      _applyVolumes();
      if (k >= steps) t.cancel();
    });
  }

  /// Duck to 30 % while paused.
  static void setDucked(bool ducked) {
    if (disabled || _ducked == ducked) return;
    _ducked = ducked;
    _applyVolumes();
  }

  static void _onSettings() => unawaited(_syncMusic());

  static void _onLifecycle(AppLifecycleState state) {
    final away = state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached;
    if (away == _backgrounded) return;
    _backgrounded = away;
    unawaited(_syncMusic());
  }

  static Future<void> _syncMusic() async {
    if (disabled || !_ready) return;
    final want = _musicUsers > 0 && !_backgrounded && (_settings?.music ?? true);
    if (want == _musicPlaying) return;
    _musicPlaying = want;
    if (want) {
      await _startLoops();
    } else {
      _fade?.cancel();
      if (!_rush) _rushMix = 0;
      // Issue both pauses at once so a quick restart can't slip its resume
      // in between them (which would leave one loop silent or running).
      await Future.wait([
        for (final p in [_bed, _rushLayer])
          if (p != null) p.pause().catchError((Object _) {}),
      ]);
    }
  }

  static Future<void> _startLoops() async {
    // Create the two loop players once, even when a second start arrives
    // while the first is still loading (two beds could never be stopped).
    await (_loopsLoading ??= () async {
      _bed = await _loop('music_loop');
      _rushLayer = await _loop('music_rush');
    }());
    if (!_musicPlaying) return;
    _rushMix = _rush ? 1 : 0;
    _applyVolumes();
    try {
      await Future.wait([
        if (_bed != null) _bed!.resume(),
        if (_rushLayer != null) _rushLayer!.resume(),
      ]);
    } catch (_) {}
  }

  static Future<AudioPlayer?> _loop(String name) async {
    final p = await _make(name);
    if (p == null) return null;
    try {
      await p.setReleaseMode(ReleaseMode.loop);
      await p.setSource(AssetSource('sfx/$name.wav'));
      await p.setVolume(0);
    } catch (_) {}
    return p;
  }

  static void _applyVolumes() {
    final base = _musicVolume * (_ducked ? _duckFactor : 1);
    // The bed stays under the rush layer; it only dips a little so the
    // brighter loop reads clearly during the Tour Bus.
    final bed = base * (1 - 0.35 * _rushMix);
    final rush = base * _rushMix;
    for (final (p, v) in [(_bed, bed), (_rushLayer, rush)]) {
      if (p == null) continue;
      unawaited(p.setVolume(v).catchError((Object _) {}));
    }
  }

  /// Vibration setting gate for [Haptics] (on when no settings are wired).
  static bool get _vibe => _settings?.vibe ?? true;
}

class _Lifecycle with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => Sound._onLifecycle(state);
}

/// Haptics respecting the Vibration setting.
abstract final class Haptics {
  static int _lastAt = -1000;

  static void light() => _buzz(HapticFeedback.lightImpact);
  static void medium() => _buzz(HapticFeedback.mediumImpact);
  static void selection() => _buzz(HapticFeedback.selectionClick);

  static void _buzz(Future<void> Function() f) {
    if (!Sound._vibe) return;
    // Two taps on one press (button + screen handler) → one buzz.
    final now = Sound._clock.elapsedMilliseconds;
    if (now - _lastAt < 40) return;
    _lastAt = now;
    try {
      unawaited(f().catchError((Object _) {}));
    } catch (_) {}
  }
}
