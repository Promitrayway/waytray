/// Locker upgrades (GDD §3.8). Prices per level (index 0 = buying level 1).
class UpgradeItem {
  const UpgradeItem(this.id, this.name, this.line, this.prices);
  final String id;
  final String name;
  final String line;
  final List<int> prices;
  int get maxLevel => prices.length;
}

const List<UpgradeItem> kUpgrades = [
  UpgradeItem('sneakers', 'Sneakers', 'Walk 10% faster.', [300, 700]),
  UpgradeItem('tray', 'Wide Tray', 'Carry one more plate.', [500, 1200]),
  UpgradeItem('charm', 'Bell Charm', 'Guests wait 10% longer.', [400, 900]),
];

/// Cosmetic aprons. `price == 0` is owned from the start.
class ApronItem {
  const ApronItem(this.id, this.name, this.price);
  final String id;
  final String name;
  final int price;
}

const List<ApronItem> kAprons = [
  ApronItem('teal', 'Teal', 0),
  ApronItem('tomato', 'Tomato', 150),
  ApronItem('butter', 'Butter', 250),
  ApronItem('gingham', 'Gingham', 400),
  ApronItem('night', 'Night Stripe', 500),
  ApronItem('sachet', 'Sugar Print', 600),
];
