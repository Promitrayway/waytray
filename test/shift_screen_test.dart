import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trayway/audio/sound.dart';
import 'package:trayway/data/shifts.dart';
import 'package:trayway/engine/engine.dart';
import 'package:trayway/engine/layout.dart';
import 'package:trayway/game/board_input.dart';
import 'package:trayway/game/sprites.dart';
import 'package:trayway/routes.dart';
import 'package:trayway/screens/shift_screen.dart';
import 'package:trayway/state/progress_store.dart';
import 'package:trayway/state/settings_store.dart';
import 'package:trayway/widgets/app_scope.dart';
import 'package:trayway/widgets/paper.dart';

Future<void> _frames(WidgetTester tester, double seconds) async {
  final n = (seconds * 1000 / 16).ceil();
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  setUp(() {
    Sprites.enabled = false;
    PaperBackground.grain = false;
    Sound.disabled = true;
  });

  Future<ShiftScreenState> pumpSitting(WidgetTester tester, int number) async {
    SharedPreferences.setMockInitialValues({'tw_reduce_motion': true});
    final settings = await SettingsStore.load();
    final progress = await ProgressStore.load();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(AppScope(
      progress: progress,
      settings: settings,
      child: MaterialApp(home: ShiftScreen(args: ShiftArgs(shiftConfig(number)))),
    ));
    await tester.pump();
    return tester.state<ShiftScreenState>(find.byType(ShiftScreen));
  }

  Offset global(WidgetTester tester, ShiftScreenState s, Pos p) {
    final origin = tester.getTopLeft(find.byKey(const ValueKey('board')));
    return origin + s.view!.geometry!.cellCenter(p);
  }

  testWidgets('sitting 1: draw, serve, receipt', (tester) async {
    final s = await pumpSitting(tester, 1);
    final engine = s.engine;
    expect(find.text('0:60'), findsNothing);
    expect(find.text('1:00'), findsOneWidget);

    // Let the first guest arrive and the plate come up; Juno starts next to
    // the hatch, so the plate goes onto the tray by itself.
    await _frames(tester, 5.5);
    expect(engine.time, greaterThan(5));
    expect(engine.tray, isNotEmpty);

    // Drag from Juno across toward the hatch side and down the terrace.
    final start = global(tester, s, engine.juno);
    final gesture = await tester.startGesture(start);
    final target = engine.tray.first.table;
    final route = engine.layout.routeTo(engine.juno, target)!;
    for (final cell in route) {
      await gesture.moveTo(global(tester, s, cell));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    expect(engine.path.isNotEmpty || engine.junoNext != null, isTrue);

    // Walk and deliver.
    for (var i = 0; i < 300 && engine.beans == 0; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(engine.beans, greaterThan(0));
    expect(engine.served, 1);

    // Tap: route to the hatch.
    await tester.tapAt(global(tester, s, engine.layout.hatch));
    await tester.pump(const Duration(milliseconds: 16));
    expect(engine.path.isNotEmpty || engine.junoNext != null || engine.juno.isNextTo(engine.layout.hatch), isTrue);

    // Fast-forward to the end: the receipt prints.
    s.debugFastForward(70);
    await tester.pump();
    await tester.pump();
    expect(engine.isOver, isTrue);
    expect(find.text('BEANS'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Again'), findsOneWidget);
  });

  testWidgets('pause opens the Break Room and freezes time', (tester) async {
    final s = await pumpSitting(tester, 9);
    await _frames(tester, 1);
    await tester.tap(find.bySemanticsLabel('Pause'));
    await tester.pump();
    expect(find.text('Paused'), findsWidgets);
    expect(find.text('Fountain Court · Level 9'), findsOneWidget);
    final t = s.engine.time;
    await _frames(tester, 1);
    expect(s.engine.time, t);
    await tester.tap(find.text('Resume'));
    await tester.pump();
    await _frames(tester, 0.5);
    expect(s.engine.time, greaterThan(t));
    expect(find.text('Paused'), findsNothing);
  });

  testWidgets('backgrounding and system back pause into the Break Room', (tester) async {
    final s = await pumpSitting(tester, 2);
    await _frames(tester, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.text('Paused'), findsWidgets);
    final t = s.engine.time;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _frames(tester, 1);
    expect(s.engine.time, t); // stays paused on return
    // Back = "Back to the floor"; back again opens the Break Room.
    await tester.binding.handlePopRoute();
    await _frames(tester, 0.3);
    expect(find.text('Paused'), findsNothing);
    expect(s.engine.time, greaterThan(t));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Paused'), findsWidgets);
    expect(find.byType(ShiftScreen), findsOneWidget);
  });

  test('taps near a table resolve to the table', () {
    final g = BoardGeometry.fit(const Size(390, 600));
    final layout = shiftConfig(1).layoutId;
    expect(layout, 'bakery_a');
    final c = g.cellCenter(const Pos(1, 3));
    final e = ShiftEngine(shiftConfig(1), _layout());
    expect(g.resolveTap(c + Offset(g.tile * 0.6, 0), e.layout), const Pos(1, 3));
    expect(g.resolveTap(g.cellCenter(const Pos(2, 5)), e.layout), isNull); // planter
    expect(g.cellAt(c), const Pos(1, 3));
  });
}

Layout _layout() => Layout.parse('bakery_a', const [
      '###H###',
      '...S...',
      '.......',
      '.T...T.',
      '.......',
      '..#.#..',
      '.......',
      '.T...T.',
      '.......',
      '..T#T..',
    ]);
