import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trayway/app.dart';
import 'package:trayway/audio/sound.dart';
import 'package:trayway/engine/bot.dart';
import 'package:trayway/engine/engine.dart';
import 'package:trayway/screens/check_pad_screen.dart';
import 'package:trayway/screens/daily_board_screen.dart';
import 'package:trayway/screens/first_day_screen.dart';
import 'package:trayway/screens/locker_screen.dart';
import 'package:trayway/screens/night_service_screen.dart';
import 'package:trayway/screens/pass_screen.dart';
import 'package:trayway/screens/privacy_screen.dart';
import 'package:trayway/screens/sachet_tin_screen.dart';
import 'package:trayway/screens/shift_screen.dart';
import 'package:trayway/screens/staff_room_screen.dart';
import 'package:trayway/state/progress_store.dart';
import 'package:trayway/state/settings_store.dart';
import 'package:trayway/game/sprites.dart';
import 'package:trayway/widgets/paper.dart';

Future<void> frames(WidgetTester tester, [int n = 30]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<ProgressStore> boot(WidgetTester tester, {Size size = const Size(390, 844)}) async {
  Sound.disabled = true;
  PaperBackground.grain = false;
  Sprites.enabled = false;
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({
    'tw_unlocked': 12,
    'tw_pocket': 900,
    'tw_first_day_done': true,
    'tw_reduce_motion': true,
    'tw_saucers': '{"1":3,"2":2,"3":1,"9":1}',
    'tw_best': '{"1":420,"2":380,"3":300,"9":250}',
    'tw_sachets': '{"first_plate":"2026-12-01"}',
    'tw_new_sachet': true,
  });
  final settings = await SettingsStore.load();
  final progress = await ProgressStore.load();
  await tester.pumpWidget(TraywayApp(progress: progress, settings: settings));
  // Splash holds 700 ms under reduce motion, then the Pass.
  await tester.pump(const Duration(milliseconds: 800));
  await frames(tester);
  return progress;
}

Future<void> back(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel('Back to Home').last);
  await frames(tester);
}

void main() {
  testWidgets('Pass shows pocket and tickets', (tester) async {
    await boot(tester);
    expect(find.byType(PassScreen), findsOneWidget);
    expect(find.bySemanticsLabel('900 beans'), findsOneWidget);
    expect(find.text('Bakery Corner'), findsOneWidget);
    expect(find.text('Fountain Court'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Daily Challenge')), findsOneWidget);
    expect(find.bySemanticsLabel('Shop'), findsOneWidget);
    expect(find.bySemanticsLabel('Settings'), findsOneWidget);
    expect(find.bySemanticsLabel('Achievements, new achievement'), findsOneWidget);
    expect(find.textContaining("Juno's shift"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pass fits a 360 x 640 phone', (tester) async {
    await boot(tester, size: const Size(360, 640));
    expect(find.byType(PassScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Check Pad opens and goes back', (tester) async {
    await boot(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('^Fountain Court\\. Levels')));
    await frames(tester);
    expect(find.byType(CheckPadScreen), findsOneWidget);
    expect(find.text('Level 9'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Win Level 12 first')), findsOneWidget);
    await back(tester);
    expect(find.byType(PassScreen), findsOneWidget);
  });

  testWidgets('Locker buys Sneakers', (tester) async {
    final progress = await boot(tester);
    await tester.tap(find.bySemanticsLabel('Shop'));
    await frames(tester);
    expect(find.byType(LockerScreen), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp('^Buy Sneakers')));
    await frames(tester);
    expect(progress.pocket, 600);
    expect(progress.upgradeLevel('sneakers'), 1);
    expect(find.bySemanticsLabel('600 beans'), findsOneWidget);
    // Wide Tray now costs 500 of 600: still buyable; Sneakers Lv 2 (700) is short.
    expect(find.text('Need 100 more'), findsOneWidget);
    await back(tester);
    expect(find.bySemanticsLabel('600 beans'), findsOneWidget);
  });

  testWidgets('Sachet Tin tabs and clears the dot', (tester) async {
    final progress = await boot(tester);
    await tester.tap(find.bySemanticsLabel('Achievements, new achievement'));
    await frames(tester);
    expect(find.byType(SachetTinScreen), findsOneWidget);
    expect(progress.hasNewSachet, isFalse);
    expect(find.text('First Plate'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Stats'));
    await frames(tester);
    expect(find.text('Plates served'), findsOneWidget);
    expect(find.text('Night Service best'), findsOneWidget);
    await back(tester);
    expect(find.bySemanticsLabel('Achievements'), findsOneWidget);
  });

  testWidgets('Daily Board and Night Service picker', (tester) async {
    await boot(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('^Daily Challenge')));
    await frames(tester);
    expect(find.byType(DailyBoardScreen), findsOneWidget);
    expect(find.textContaining('Today: '), findsOneWidget);
    expect(find.bySemanticsLabel('Play'), findsOneWidget);
    await back(tester);

    await tester.tap(find.bySemanticsLabel('Night Service'));
    await frames(tester);
    expect(find.byType(NightServiceScreen), findsOneWidget);
    expect(find.text('Pick a chapter'), findsOneWidget);
    expect(find.bySemanticsLabel('Rain Garden. Opens with Rain Garden'), findsOneWidget);
    await back(tester);
    expect(find.byType(PassScreen), findsOneWidget);
  });

  testWidgets('Staff Room, Privacy note, Hand in apron', (tester) async {
    final progress = await boot(tester);
    await tester.tap(find.bySemanticsLabel('Settings'));
    await frames(tester);
    expect(find.byType(StaffRoomScreen), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Privacy Policy'));
    await frames(tester);
    expect(find.byType(PrivacyScreen), findsOneWidget);
    expect(find.textContaining('does not collect'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Back to Settings'));
    await frames(tester);
    expect(find.byType(StaffRoomScreen), findsOneWidget);

    // Keep my apron: nothing changes.
    await tester.tap(find.bySemanticsLabel('Reset Progress'));
    await frames(tester);
    expect(find.text('Reset all progress?'), findsWidgets);
    await tester.tap(find.bySemanticsLabel('Cancel'));
    await frames(tester);
    expect(progress.pocket, 900);

    await tester.tap(find.bySemanticsLabel('Reset Progress'));
    await frames(tester);
    await tester.tap(find.bySemanticsLabel('Reset'));
    await frames(tester);
    expect(progress.pocket, 0);
    expect(progress.firstDayDone, isFalse);
    expect(find.byType(PassScreen), findsOneWidget);
    expect(find.bySemanticsLabel('0 beans'), findsOneWidget);
  });

  /// Scrolls every list on screen to its end so lazily built rows lay out too.
  Future<void> scrollAll(WidgetTester tester) async {
    final lists = find.byType(Scrollable);
    for (var i = 0; i < lists.evaluate().length; i++) {
      final l = lists.at(i);
      final state = tester.state<ScrollableState>(l);
      if (state.position.axis != Axis.vertical) continue;
      state.position.jumpTo(state.position.maxScrollExtent);
      await frames(tester, 3);
    }
    expect(tester.takeException(), isNull);
  }

  for (final size in const [Size(360, 640), Size(430, 930)]) {
    final tag = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('every screen fits $tag', (tester) async {
      final progress = await boot(tester, size: size);
      expect(find.byType(PassScreen), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Check Pads of both open terraces.
      for (final name in ['Bakery Corner', 'Fountain Court']) {
        await tester.tap(find.bySemanticsLabel(RegExp('^$name\\. Levels')), warnIfMissed: false);
        await frames(tester);
        if (find.byType(CheckPadScreen).evaluate().isEmpty) {
          // Off the rail's viewport: swipe the rail and try again.
          await tester.drag(find.byType(PageView), const Offset(-160, 0));
          await frames(tester);
          await tester.tap(find.bySemanticsLabel(RegExp('^$name\\. Levels')));
          await frames(tester);
        }
        expect(find.byType(CheckPadScreen), findsOneWidget);
        await scrollAll(tester);
        await back(tester);
      }

      Future<void> visit(String label, Type screen) async {
        await tester.tap(find.bySemanticsLabel(RegExp('^$label')).first);
        await frames(tester);
        expect(find.byType(screen), findsOneWidget);
        await scrollAll(tester);
      }

      await visit('Shop', LockerScreen);
      await back(tester);
      await visit('Achievements', SachetTinScreen);
      await tester.tap(find.bySemanticsLabel('Stats'));
      await frames(tester);
      await scrollAll(tester);
      await back(tester);
      await visit('Daily Challenge', DailyBoardScreen);
      await back(tester);
      await visit('Night Service', NightServiceScreen);
      await back(tester);

      await visit('Settings', StaffRoomScreen);
      await tester.tap(find.bySemanticsLabel('Privacy Policy'));
      await frames(tester);
      expect(find.byType(PrivacyScreen), findsOneWidget);
      await scrollAll(tester);
      await tester.tap(find.bySemanticsLabel('Back to Settings'));
      await frames(tester);
      await tester.tap(find.bySemanticsLabel('Reset Progress'));
      await frames(tester);
      expect(find.text('Reset all progress?'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.tap(find.bySemanticsLabel('Cancel'));
      await frames(tester);
      await tester.tap(find.bySemanticsLabel('Replay Tutorial'));
      await frames(tester);
      expect(find.byType(FirstDayScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Skip Tutorial'));
      await frames(tester, 50);
      expect(find.byType(PassScreen), findsOneWidget);

      // A sitting: HUD, Break Room, Receipt.
      await tester.tap(find.bySemanticsLabel(RegExp(r'^Bakery Corner\. Levels')));
      await frames(tester);
      await tester.tap(find.text('Level 1'));
      await frames(tester);
      final s = tester.state<ShiftScreenState>(find.byType(ShiftScreen));
      expect(tester.takeException(), isNull);
      await tester.tap(find.bySemanticsLabel('Pause'));
      await frames(tester, 5);
      expect(find.text('Quit Level'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Resume'));
      await frames(tester, 5);
      s.debugFastForward(80);
      await frames(tester, 10);
      expect(find.text('BEANS'), findsOneWidget);
      await scrollAll(tester);
      expect(progress.unlocked, 12);
    });
  }

  testWidgets('double taps never stack screens', (tester) async {
    await boot(tester);
    final locker = find.bySemanticsLabel('Shop');
    await tester.tap(locker);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.tap(locker, warnIfMissed: false);
    await frames(tester);
    expect(find.byType(LockerScreen, skipOffstage: false), findsOneWidget);

    // Back twice: only the Locker goes.
    await tester.tap(find.bySemanticsLabel('Back to Home').last);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.tap(find.bySemanticsLabel('Back to Home').last, warnIfMissed: false);
    await frames(tester);
    expect(find.byType(LockerScreen, skipOffstage: false), findsNothing);
    expect(find.byType(PassScreen), findsOneWidget);
  });

  testWidgets('Receipt: a double tap on To the Pass leaves once', (tester) async {
    await boot(tester);
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Bakery Corner\. Levels')));
    await frames(tester);
    await tester.tap(find.text('Level 1'));
    await frames(tester);
    final s = tester.state<ShiftScreenState>(find.byType(ShiftScreen));
    s.debugFastForward(80);
    await frames(tester, 10);
    final toPass = find.text('Home');
    expect(toPass, findsOneWidget);
    await tester.tap(toPass);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.tap(toPass, warnIfMissed: false);
    await frames(tester);
    expect(find.byType(ShiftScreen, skipOffstage: false), findsNothing);
    expect(find.byType(PassScreen, skipOffstage: false), findsOneWidget);
  });

  testWidgets('Next sitting plays on, one sitting screen', (tester) async {
    final progress = await boot(tester);
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Bakery Corner\. Levels')));
    await frames(tester);
    await tester.tap(find.text('Level 1'));
    await frames(tester);
    final s = tester.state<ShiftScreenState>(find.byType(ShiftScreen));
    final e = s.engine;
    final bot = Bot(skilled: true, seed: 1);
    for (var i = 0; i < 4000 && !e.isOver; i++) {
      bot.update(e, ShiftEngine.tick);
      s.debugFastForward(ShiftEngine.tick);
    }
    await frames(tester, 10);
    final next = find.text('Next Level');
    expect(next, findsOneWidget);
    await tester.tap(next);
    await tester.pump(const Duration(milliseconds: 16));
    // The Receipt is gone at once, so a second tap has nothing to hit.
    expect(next, findsNothing);
    await frames(tester);
    expect(find.byType(ShiftScreen, skipOffstage: false), findsOneWidget);
    expect(s.engine.config.number, 2);
    expect(progress.unlocked, greaterThanOrEqualTo(2));
  });
}
