import 'layout.dart';

/// Six cosmetic dishes (GDD §2.3); each has its own icon.
enum Dish { noodles, croissant, fruitCup, toast, soup, cake }

/// Things that happened during one `ShiftEngine.advance` call, in order.
/// The screen turns them into sound, haptics, banners and floating bean numbers.
sealed class ShiftEvent {
  const ShiftEvent();
}

class GuestArrived extends ShiftEvent {
  const GuestArrived(this.tableNumber, {required this.vip});
  final int tableNumber;
  final bool vip;
}

class PlateReady extends ShiftEvent {
  const PlateReady(this.tableNumber, {required this.dessert});
  final int tableNumber;
  final bool dessert;
}

class PlatesPickedUp extends ShiftEvent {
  const PlatesPickedUp(this.tableNumbers, {required this.trayFull});
  final List<int> tableNumbers;
  final bool trayFull;
}

class Delivered extends ShiftEvent {
  const Delivered(this.tableNumber, this.table,
      {required this.beans, required this.streak, required this.vip, required this.rush});
  final int tableNumber;
  final Pos table;
  final int beans;
  final int streak;
  final bool vip;
  final bool rush;
}

class Huffed extends ShiftEvent {
  const Huffed(this.tableNumber, this.table, {required this.huffs});
  final int tableNumber;
  final Pos table;
  final int huffs;
}

class CatBump extends ShiftEvent {
  const CatBump();
}

class CupSpawned extends ShiftEvent {
  const CupSpawned(this.cell);
  final Pos cell;
}

class CupTaken extends ShiftEvent {
  const CupTaken();
}

class RushStarted extends ShiftEvent {
  const RushStarted();
}

class RushEnded extends ShiftEvent {
  const RushEnded();
}

class ShiftOver extends ShiftEvent {
  const ShiftOver({required this.closedEarly});
  final bool closedEarly;
}
