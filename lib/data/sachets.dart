/// Sugar Sachets — the collectibles (GDD §7.3). Conditions are evaluated in
/// ProgressStore.
class SachetInfo {
  const SachetInfo(this.id, this.name, this.condition);
  final String id;
  final String name;
  final String condition;
}

const List<SachetInfo> kSachets = [
  SachetInfo('first_plate', 'First Plate', 'Serve 1 plate.'),
  SachetInfo('full_tray', 'Full Hands', 'Carry a full tray.'),
  SachetInfo('streak5', 'Warm Streak', 'Reach a Hot Streak of 5.'),
  SachetInfo('streak8', 'Blazing Feet', 'Reach a Hot Streak of 8.'),
  SachetInfo('bus6', 'Bus Wrangler', 'Serve 6 plates during one Tour Bus.'),
  SachetInfo('no_huffs', 'Not a Hmph', 'Win a level with no upset guests.'),
  SachetInfo('cat_friend', 'Cat Friend', 'Meet Biscuit 10 times.'),
  SachetInfo('cups10', 'Quick Feet', 'Grab 10 Quick Cups.'),
  SachetInfo('vip10', 'Gold Service', 'Serve 10 VIPs.'),
  SachetInfo('bakery', 'Bakery Regular', 'Win Bakery Corner Level 8.'),
  SachetInfo('fountain', 'Fountain Regular', 'Win Fountain Court Level 18.'),
  SachetInfo('garden', 'Garden Regular', 'Win Rain Garden Level 30.'),
  SachetInfo('harbor', 'Harbor Regular', 'Win Harbor Deck Level 43.'),
  SachetInfo('saucers30', 'Saucer Stack', 'Earn 30 stars.'),
  SachetInfo('saucers129', 'Full Cupboard', 'Earn all 129 stars.'),
  SachetInfo('night1000', 'Night Owl', 'Earn 1,000 beans in one Night Service.'),
  SachetInfo('regular7', 'A True Regular', 'Keep a 7-day daily streak.'),
  SachetInfo('kitted', 'Fully Kitted', 'Own every Kit level.'),
];
