import 'package:flutter/widgets.dart';

import '../state/progress_store.dart';
import '../state/settings_store.dart';

/// Gives every screen the two stores. Rebuilds dependents when either changes.
class AppScope extends InheritedNotifier<Listenable> {
  AppScope({super.key, required this.progress, required this.settings, required super.child})
      : super(notifier: Listenable.merge([progress, settings]));

  final ProgressStore progress;
  final SettingsStore settings;

  static AppScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  /// Read without subscribing to rebuilds.
  static AppScope read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!;

  /// True when the setting or the platform asks for less motion.
  /// Safe without an AppScope or MediaQuery above (falls back to "no").
  static bool reduceMotion(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    return (scope?.settings.reduceMotion ?? false) ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
  }
}
