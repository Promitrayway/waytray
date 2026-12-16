import 'engine/config.dart';

/// Route names (GDD §4). Arguments use the classes below.
abstract final class Routes {
  static const splash = '/';
  static const pass = '/pass';
  static const checkPad = '/check-pad'; // CheckPadArgs
  static const shift = '/shift'; // ShiftArgs
  static const firstDay = '/first-day';
  static const locker = '/locker';
  static const sachetTin = '/sachet-tin';
  static const dailyBoard = '/daily-board';
  static const nightService = '/night-service';
  static const staffRoom = '/staff-room';
  static const privacy = '/privacy';
}

class CheckPadArgs {
  const CheckPadArgs(this.terraceIndex);
  final int terraceIndex;
}

class ShiftArgs {
  const ShiftArgs(this.config);

  /// Campaign, Daily Board or Night Service config (mode tells which).
  final ShiftConfig config;
}
