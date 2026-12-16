import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trayway/app.dart';
import 'package:trayway/audio/sound.dart';
import 'package:trayway/data/shifts.dart';
import 'package:trayway/state/progress_store.dart';
import 'package:trayway/state/settings_store.dart';
import 'package:trayway/widgets/paper.dart';

void main() {
  testWidgets('app boots', (tester) async {
    Sound.disabled = true;
    PaperBackground.grain = false;
    SharedPreferences.setMockInitialValues({});
    final settings = await SettingsStore.load();
    final progress = await ProgressStore.load();
    await tester.pumpWidget(TraywayApp(progress: progress, settings: settings));
    await tester.pump();
    expect(find.byType(TraywayApp), findsOneWidget);
  });

  test('ramp gives the GDD counts', () {
    expect(kShiftCountsMatch, isTrue);
    expect(kShifts.length, 43);
  });
}
