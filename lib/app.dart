import 'package:flutter/material.dart';

import 'routes.dart';
import 'screens/check_pad_screen.dart';
import 'screens/daily_board_screen.dart';
import 'screens/first_day_screen.dart';
import 'screens/locker_screen.dart';
import 'screens/night_service_screen.dart';
import 'screens/pass_screen.dart';
import 'screens/privacy_screen.dart';
import 'screens/sachet_tin_screen.dart';
import 'screens/shift_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/staff_room_screen.dart';
import 'state/progress_store.dart';
import 'state/settings_store.dart';
import 'theme/theme.dart';
import 'widgets/app_scope.dart';

class TraywayApp extends StatelessWidget {
  const TraywayApp({super.key, required this.progress, required this.settings});

  final ProgressStore progress;
  final SettingsStore settings;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      progress: progress,
      settings: settings,
      child: MaterialApp(
        title: 'Trayway',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        initialRoute: Routes.splash,
        onGenerateRoute: _route,
      ),
    );
  }

  static Route<dynamic> _route(RouteSettings s) {
    final Widget page = switch (s.name) {
      Routes.splash => const SplashScreen(),
      Routes.pass => const PassScreen(),
      Routes.checkPad => CheckPadScreen(args: s.arguments! as CheckPadArgs),
      Routes.shift => ShiftScreen(args: s.arguments! as ShiftArgs),
      Routes.firstDay => const FirstDayScreen(),
      Routes.locker => const LockerScreen(),
      Routes.sachetTin => const SachetTinScreen(),
      Routes.dailyBoard => const DailyBoardScreen(),
      Routes.nightService => const NightServiceScreen(),
      Routes.staffRoom => const StaffRoomScreen(),
      Routes.privacy => const PrivacyScreen(),
      _ => const PassScreen(),
    };
    return pageRoute(page, s);
  }

  /// Screen transition: paper sliding across the counter (shared-axis
  /// horizontal slide, 220 ms). Reduce motion → a 120 ms fade, no movement.
  static Route<dynamic> pageRoute(Widget page, RouteSettings s) => PageRouteBuilder<dynamic>(
        settings: s,
        transitionDuration: pageTransition,
        reverseTransitionDuration: pageTransition,
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: paperSlide,
      );

  static const Duration pageTransition = Duration(milliseconds: 220);

  /// Incoming paper slides in from the right and fades up; the page under it
  /// drifts a little left. Under reduce motion only the first 120 ms fade.
  static Widget paperSlide(
      BuildContext context, Animation<double> anim, Animation<double> secondary, Widget child) {
    if (AppScope.reduceMotion(context)) {
      return FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: const Interval(0, 120 / 220)),
        child: child,
      );
    }
    final inT = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    final outT = CurvedAnimation(parent: secondary, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return SlideTransition(
      position: Tween(begin: Offset.zero, end: const Offset(-0.08, 0)).animate(outT),
      child: SlideTransition(
        position: Tween(begin: const Offset(0.18, 0), end: Offset.zero).animate(inT),
        child: FadeTransition(
          opacity: CurvedAnimation(parent: anim, curve: const Interval(0, 0.7, curve: Curves.easeOut)),
          child: child,
        ),
      ),
    );
  }
}
