import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trayway/app.dart';
import 'package:trayway/audio/sound.dart';
import 'package:trayway/state/progress_store.dart';
import 'package:trayway/state/settings_store.dart';
import 'package:trayway/widgets/app_scope.dart';

void main() {
  setUp(() {
    Sound.disabled = true;
    SharedPreferences.setMockInitialValues({});
  });

  test('Sound.disabled turns every call into a no-op', () async {
    final settings = await SettingsStore.load();
    await Sound.init(settings);
    for (final s in Sfx.values) {
      Sound.play(s, pitch: 1.3);
    }
    Sound.startMusic();
    Sound.setRush(true);
    Sound.setDucked(true);
    Sound.setDucked(false);
    Sound.setRush(false);
    Sound.stopMusic();
    await settings.setMusic(false);
    await settings.setMusic(true);
  });

  test('music stays wanted while any screen still holds it (Next sitting)', () {
    Sound.debugResetMusic();
    expect(Sound.musicWanted, isFalse);
    Sound.startMusic(); // sitting 1
    Sound.startMusic(); // sitting 2 pushed as a replacement
    Sound.stopMusic(); // sitting 1 disposed after the transition
    expect(Sound.musicWanted, isTrue);
    Sound.stopMusic();
    expect(Sound.musicWanted, isFalse);
    Sound.stopMusic(); // extra stops never go below zero
    Sound.startMusic();
    expect(Sound.musicWanted, isTrue);
    Sound.debugResetMusic();
  });

  testWidgets('haptics never throw', (tester) async {
    Haptics.light();
    Haptics.medium();
    Haptics.selection();
  });

  Future<(SettingsStore, ProgressStore)> stores() async =>
      (await SettingsStore.load(), await ProgressStore.load());

  Future<void> pushAndMeasure(WidgetTester tester, SettingsStore settings, ProgressStore progress,
      {required bool reduce}) async {
    await settings.setReduceMotion(reduce);
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(AppScope(
      progress: progress,
      settings: settings,
      child: MaterialApp(
        navigatorKey: nav,
        home: const SizedBox(),
        onGenerateRoute: (s) => TraywayApp.pageRoute(const Text('next'), s),
      ),
    ));
    nav.currentState!.pushNamed('/next');
    await tester.pump();
    // 130 ms in: the reduce-motion fade is done, the slide is not.
    await tester.pump(const Duration(milliseconds: 130));
    final fades = tester.widgetList<FadeTransition>(
        find.ancestor(of: find.text('next'), matching: find.byType(FadeTransition)));
    final slides = tester.widgetList<SlideTransition>(
        find.ancestor(of: find.text('next'), matching: find.byType(SlideTransition)));
    if (reduce) {
      expect(slides, isEmpty);
      expect(fades.first.opacity.value, 1.0);
    } else {
      expect(slides, isNotEmpty);
      expect(slides.any((s) => s.position.value.dx > 0), isTrue);
    }
    await tester.pumpAndSettle();
    expect(find.text('next'), findsOneWidget);
  }

  testWidgets('page route slides across the counter', (tester) async {
    final (settings, progress) = await stores();
    await pushAndMeasure(tester, settings, progress, reduce: false);
  });

  testWidgets('reduce motion route is a short fade with no movement', (tester) async {
    final (settings, progress) = await stores();
    await pushAndMeasure(tester, settings, progress, reduce: true);
  });
}
