import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trayway/app.dart';
import 'package:trayway/audio/sound.dart';
import 'package:trayway/engine/layout.dart';
import 'package:trayway/game/sprites.dart';
import 'package:trayway/screens/first_day_screen.dart';
import 'package:trayway/screens/pass_screen.dart';
import 'package:trayway/screens/shift_screen.dart';
import 'package:trayway/state/progress_store.dart';
import 'package:trayway/state/settings_store.dart';
import 'package:trayway/widgets/paper.dart';

Future<void> _frames(WidgetTester tester, double seconds) async {
  final n = (seconds * 1000 / 16).ceil();
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Pumps 16 ms frames until [done] (or [maxSeconds] pass).
Future<void> _until(WidgetTester tester, bool Function() done, {double maxSeconds = 12}) async {
  final n = (maxSeconds * 1000 / 16).ceil();
  for (var i = 0; i < n && !done(); i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  setUp(() {
    Sprites.enabled = false;
    PaperBackground.grain = false;
    Sound.disabled = true;
  });

  /// Boots the real app: Splash → First Day (first launch).
  Future<(ProgressStore, FirstDayScreenState)> boot(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'tw_reduce_motion': true});
    final settings = await SettingsStore.load();
    final progress = await ProgressStore.load();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(TraywayApp(progress: progress, settings: settings));
    await _frames(tester, 1.4);
    expect(find.byType(FirstDayScreen), findsOneWidget);
    return (progress, tester.state<FirstDayScreenState>(find.byType(FirstDayScreen)));
  }

  Offset global(WidgetTester tester, FirstDayScreenState s, Pos p) {
    final origin = tester.getTopLeft(find.byKey(const ValueKey('board')));
    return origin + s.view!.geometry!.cellCenter(p);
  }

  Future<void> drawTo(WidgetTester tester, FirstDayScreenState s, Pos target) async {
    final e = s.engine;
    final route = e.layout.routeTo(e.juno, target)!;
    final gesture = await tester.startGesture(global(tester, s, e.juno));
    for (final cell in route) {
      await gesture.moveTo(global(tester, s, cell));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 16));
  }

  testWidgets('First Day: all six steps, then back to the Pass', (tester) async {
    final (progress, s) = await boot(tester);
    final e = s.engine;
    final hatch = e.layout.hatch;
    final t1 = e.layout.tables[0];
    final t2 = e.layout.tables[1];

    // Step 1: Juno stands away from the hatch; a plate for table 1 is ready.
    expect(s.step, 1);
    expect(find.text('Draw a line from Juno to the hatch.'), findsOneWidget);
    expect(find.text('Skip Tutorial'), findsOneWidget);
    expect(e.juno.isNextTo(hatch), isFalse);
    await _frames(tester, 0.2);
    expect(e.hatchCounter.map((p) => p.tableNumber), [1]);
    expect(e.timeLeft, isNull);
    await drawTo(tester, s, hatch);
    await _until(tester, () => s.step == 2);
    expect(e.tray.map((p) => p.tableNumber), [1]);
    expect(find.text('Now draw to table 1.'), findsOneWidget);

    // Step 2: draw to table 1 → delivered.
    await drawTo(tester, s, t1);
    await _until(tester, () => s.step == 3);
    expect(e.served, 1);
    expect(find.text('Tap a table to walk there too.'), findsOneWidget);
    expect(find.text('Pick up the plate, then tap table 2.'), findsOneWidget);

    // Step 3: tap the hatch, then tap table 2.
    await _frames(tester, 0.1);
    expect(e.hatchCounter.map((p) => p.tableNumber), [2]);
    await tester.tapAt(global(tester, s, hatch));
    await _until(tester, () => e.tray.isNotEmpty);
    await tester.tapAt(global(tester, s, t2));
    await _until(tester, () => s.step == 4);
    expect(e.served, 2);
    expect(find.text('Fast deliveries make a Hot Streak.'), findsOneWidget);

    // Step 4, attempt 1: too slow (> 4 s between plates) → one repeat.
    await _frames(tester, 0.1);
    expect(e.hatchCounter.length, 2);
    await tester.tapAt(global(tester, s, hatch));
    await _until(tester, () => e.tray.length == 2);
    await tester.tapAt(global(tester, s, t1));
    await _until(tester, () => e.served == 3);
    s.debugFastForward(4.5); // dawdle
    await tester.pump();
    await tester.tapAt(global(tester, s, t2));
    await _until(tester, () => s.attempt == 2 && e.hatchCounter.length == 2);
    expect(s.step, 4);
    expect(find.text('Close! Try again quicker.'), findsOneWidget);
    expect(e.huffs, 0);

    // Attempt 2: a quick sweep through both tables.
    await tester.tapAt(global(tester, s, hatch));
    await _until(tester, () => e.tray.length == 2);
    await drawTo(tester, s, t1);
    final r = e.layout.routeTo(e.path.isEmpty ? e.juno : e.path.last, t2)!;
    e.setPath([...e.path, ...r]);
    await _until(tester, () => s.step == 5);
    expect(e.served, 6);
    expect(e.bestStreak, greaterThanOrEqualTo(2));

    // Step 5: the ring drains to 30 % (display only); nobody huffs.
    expect(find.text('Watch the patience ring. Three upset guests end the level.'), findsOneWidget);
    await _frames(tester, 3.3);
    final g = e.guests[t1]!;
    expect(g.patienceFraction, closeTo(0.3, 0.02));
    expect(e.hatchCounter, isEmpty);
    expect(e.huffs, 0);
    await tester.tap(find.text('Got it'));
    await _frames(tester, 0.3);

    // Step 6: the two endings.
    expect(s.step, 6);
    expect(find.text('Ready for Level 1?'), findsOneWidget);
    expect(find.text('Play Level 1'), findsOneWidget);
    expect(progress.firstDayDone, isFalse);
    await tester.tap(find.text('Back to Home'));
    await _frames(tester, 0.8);
    expect(progress.firstDayDone, isTrue);
    expect(find.byType(PassScreen), findsOneWidget);
    expect(find.byType(FirstDayScreen), findsNothing);
  });

  testWidgets('Skip First Day marks the day done and lands on the Pass', (tester) async {
    final (progress, s) = await boot(tester);
    await _frames(tester, 0.3);
    expect(s.step, 1);
    await tester.tap(find.text('Skip Tutorial'));
    await _frames(tester, 0.8);
    expect(progress.firstDayDone, isTrue);
    expect(find.byType(PassScreen), findsOneWidget);
    expect(find.byType(FirstDayScreen), findsNothing);
  });

  testWidgets('Serve sitting 1 opens sitting 1 over the Pass', (tester) async {
    final (progress, s) = await boot(tester);
    // Drive steps 1–4 through the engine's own routes.
    final e = s.engine;
    final hatch = e.layout.hatch;
    final t1 = e.layout.tables[0];
    final t2 = e.layout.tables[1];
    Future<void> walk(Pos to, bool Function() done) async {
      e.routeTo(to);
      await _until(tester, done);
      expect(done(), isTrue);
    }

    await walk(hatch, () => s.step == 2);
    await walk(t1, () => s.step == 3);
    await walk(hatch, () => e.tray.isNotEmpty);
    await walk(t2, () => s.step == 4);
    await walk(hatch, () => e.tray.length == 2);
    await walk(t1, () => e.served == 3);
    await walk(t2, () => s.step == 5);
    expect(s.attempt, 1);
    await tester.tap(find.text('Got it'));
    await _frames(tester, 0.3);
    await tester.tap(find.text('Play Level 1'));
    await _frames(tester, 0.8);
    expect(progress.firstDayDone, isTrue);
    expect(find.byType(ShiftScreen), findsOneWidget);
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    expect(nav.canPop(), isTrue); // the Pass is underneath
  });

  testWidgets('pause on background; back to the floor resumes', (tester) async {
    final (_, s) = await boot(tester);
    await _frames(tester, 0.3);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.text('Resume'), findsOneWidget);
    final t = s.engine.time;
    await _frames(tester, 0.5);
    expect(s.engine.time, t);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.tap(find.text('Resume'));
    await _frames(tester, 0.3);
    expect(find.text('Resume'), findsNothing);
    expect(s.engine.time, greaterThan(t));
  });
}
