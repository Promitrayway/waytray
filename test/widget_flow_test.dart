// Whole-game flow (Phase 10): splash → First Day → sitting 1 → Receipt →
// the Pass → Check Pad → Locker → restart → Staff Room → Hand in apron.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trayway/app.dart';
import 'package:trayway/audio/sound.dart';
import 'package:trayway/engine/bot.dart';
import 'package:trayway/engine/engine.dart';
import 'package:trayway/engine/layout.dart';
import 'package:trayway/game/sprites.dart';
import 'package:trayway/screens/check_pad_screen.dart';
import 'package:trayway/screens/first_day_screen.dart';
import 'package:trayway/screens/locker_screen.dart';
import 'package:trayway/screens/pass_screen.dart';
import 'package:trayway/screens/shift_screen.dart';
import 'package:trayway/screens/staff_room_screen.dart';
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

/// Boots the real app from whatever the mock prefs hold (a "launch").
Future<ProgressStore> _launch(WidgetTester tester) async {
  final settings = await SettingsStore.load();
  final progress = await ProgressStore.load();
  await tester.pumpWidget(TraywayApp(progress: progress, settings: settings));
  await _frames(tester, 1.4); // splash: 700 ms under reduce motion
  return progress;
}

/// Pass screens anywhere in the tree, offstage included.
Finder get _allPasses => find.byType(PassScreen, skipOffstage: false);

String _beans(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '$b beans';
}

void main() {
  setUp(() {
    Sprites.enabled = false;
    PaperBackground.grain = false;
    Sound.disabled = true;
  });

  testWidgets('first launch to Hand in apron, and progress survives a restart', (tester) async {
    SharedPreferences.setMockInitialValues({'tw_reduce_motion': true});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    // ---- Splash → First Day (first launch).
    var progress = await _launch(tester);
    expect(find.byType(FirstDayScreen), findsOneWidget);
    final fd = tester.state<FirstDayScreenState>(find.byType(FirstDayScreen));
    final fe = fd.engine;
    Future<void> walk(Pos to, bool Function() done) async {
      fe.routeTo(to);
      await _until(tester, done);
      expect(done(), isTrue);
    }

    final hatch = fe.layout.hatch;
    final t1 = fe.layout.tables[0];
    final t2 = fe.layout.tables[1];
    await walk(hatch, () => fd.step == 2);
    await walk(t1, () => fd.step == 3);
    await walk(hatch, () => fe.tray.isNotEmpty);
    await walk(t2, () => fd.step == 4);
    await walk(hatch, () => fe.tray.length == 2);
    await walk(t1, () => fe.served == 3);
    await walk(t2, () => fd.step == 5);
    await tester.tap(find.text('Got it'));
    await _frames(tester, 0.3);
    expect(fd.step, 6);

    // ---- Serve sitting 1: the sitting opens over the Pass.
    await tester.tap(find.text('Play Level 1'));
    await _frames(tester, 0.8);
    expect(progress.firstDayDone, isTrue);
    expect(find.byType(ShiftScreen), findsOneWidget);
    expect(_allPasses, findsOneWidget);

    // ---- Sitting 1, played by the skilled bot to the end.
    final s = tester.state<ShiftScreenState>(find.byType(ShiftScreen));
    final e = s.engine;
    expect(e.config.number, 1);
    final bot = Bot(skilled: true, seed: 1);
    for (var i = 0; i < 4000 && !e.isOver; i++) {
      bot.update(e, ShiftEngine.tick);
      s.debugFastForward(ShiftEngine.tick);
    }
    expect(e.isOver, isTrue);
    await _frames(tester, 1.5);

    // ---- Receipt.
    expect(find.text('BEANS'), findsOneWidget);
    expect(find.text('Level complete!'), findsWidgets); // two-ink print
    expect(find.text('Next Level'), findsOneWidget);
    expect(progress.unlocked, 2);
    final earned = progress.pocket;
    expect(earned, greaterThan(0));
    expect(earned, e.beans);

    // ---- To the Pass: exactly one Pass, showing the pocket.
    await tester.tap(find.text('Home'));
    await _frames(tester, 0.6);
    expect(find.byType(ShiftScreen), findsNothing);
    expect(_allPasses, findsOneWidget);
    expect(find.bySemanticsLabel(_beans(earned)), findsOneWidget);

    // ---- Check Pad shows sitting 1 won and No. 2 open.
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Bakery Corner\. Levels')));
    await _frames(tester, 0.6);
    expect(find.byType(CheckPadScreen), findsOneWidget);
    expect(find.text('Level 1'), findsOneWidget);
    expect(find.text('Level 2'), findsOneWidget);

    // Sitting 2 → Break Room → Clock out lands on a single Check Pad, and
    // its back goes to the Pass.
    await tester.tap(find.text('Level 2'));
    await _frames(tester, 0.6);
    expect(find.byType(ShiftScreen), findsOneWidget);
    expect(tester.state<ShiftScreenState>(find.byType(ShiftScreen)).engine.config.number, 2);
    await tester.tap(find.bySemanticsLabel('Pause'));
    await _frames(tester, 0.2);
    await tester.tap(find.text('Quit Level'));
    await _frames(tester, 0.6);
    expect(find.byType(ShiftScreen), findsNothing);
    expect(find.byType(CheckPadScreen, skipOffstage: false), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Back to Home').last);
    await _frames(tester, 0.6);
    expect(find.byType(CheckPadScreen, skipOffstage: false), findsNothing);
    expect(find.byType(PassScreen), findsOneWidget);
    expect(progress.pocket, earned); // a clocked-out sitting pays nothing

    // ---- Locker: buy Sneakers (top the pocket up to the price if needed).
    if (progress.pocket < 300) await progress.prefs.setInt('tw_pocket', 300);
    final before = progress.pocket;
    await tester.tap(find.bySemanticsLabel('Shop'));
    await _frames(tester, 0.6);
    expect(find.byType(LockerScreen), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp('^Buy Sneakers')));
    await _frames(tester, 0.4);
    expect(progress.upgradeLevel('sneakers'), 1);
    expect(progress.pocket, before - 300);
    await tester.tap(find.bySemanticsLabel('Back to Home').last);
    await _frames(tester, 0.6);
    expect(find.bySemanticsLabel(_beans(before - 300)), findsOneWidget); // live update

    // ---- Restart: the same saved prefs, a fresh app.
    final pocketAfter = progress.pocket;
    await tester.pumpWidget(const SizedBox());
    progress = await _launch(tester);
    expect(find.byType(PassScreen), findsOneWidget); // First Day done: straight to the Pass
    expect(progress.unlocked, 2);
    expect(progress.pocket, pocketAfter);
    expect(progress.upgradeLevel('sneakers'), 1);
    expect(progress.firstDayDone, isTrue);
    expect(find.bySemanticsLabel(_beans(pocketAfter)), findsOneWidget);

    // ---- Staff Room → Hand in apron → the Pass with an empty pocket.
    await tester.tap(find.bySemanticsLabel('Settings'));
    await _frames(tester, 0.6);
    expect(find.byType(StaffRoomScreen), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Reset Progress'));
    await _frames(tester, 0.4);
    await tester.tap(find.bySemanticsLabel('Reset'));
    await _frames(tester, 0.6);
    expect(progress.pocket, 0);
    expect(progress.unlocked, 1);
    expect(progress.firstDayDone, isFalse);
    expect(find.byType(StaffRoomScreen, skipOffstage: false), findsNothing);
    expect(_allPasses, findsOneWidget);
    expect(find.bySemanticsLabel('0 beans'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('First Day again from the Staff Room: Skip lands on the Pass', (tester) async {
    SharedPreferences.setMockInitialValues({'tw_reduce_motion': true, 'tw_first_day_done': true});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _launch(tester);
    expect(find.byType(PassScreen), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Settings'));
    await _frames(tester, 0.6);
    await tester.tap(find.bySemanticsLabel('Replay Tutorial'));
    await _frames(tester, 0.6);
    expect(find.byType(FirstDayScreen), findsOneWidget);
    await tester.tap(find.text('Skip Tutorial'));
    await _frames(tester, 0.8);
    expect(find.byType(FirstDayScreen), findsNothing);
    expect(find.byType(StaffRoomScreen, skipOffstage: false), findsNothing);
    expect(_allPasses, findsOneWidget);
  });
}
