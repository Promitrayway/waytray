/// One terrace (chapter). GDD §5.
class Terrace {
  const Terrace({
    required this.id,
    required this.name,
    required this.tip,
    required this.firstShift,
    required this.lastShift,
    required this.layoutA,
    required this.layoutB,
  });
  final String id;
  final String name;

  /// Order Pad tip line (copy sheet).
  final String tip;
  final int firstShift;
  final int lastShift;
  final String layoutA;
  final String layoutB;

  int get shiftCount => lastShift - firstShift + 1;
  bool contains(int shift) => shift >= firstShift && shift <= lastShift;
}

const List<Terrace> kTerraces = [
  Terrace(id: 'bakery', name: 'Bakery Corner', tip: 'Sweep two tables per trip.', firstShift: 1, lastShift: 8, layoutA: 'bakery_a', layoutB: 'bakery_b'),
  Terrace(id: 'fountain', name: 'Fountain Court', tip: 'Biscuit naps where she likes. Walk around.', firstShift: 9, lastShift: 18, layoutA: 'fountain_a', layoutB: 'fountain_b'),
  Terrace(id: 'garden', name: 'Rain Garden', tip: 'Puddles slow you down. Go round.', firstShift: 19, lastShift: 30, layoutA: 'garden_a', layoutB: 'garden_b'),
  Terrace(id: 'harbor', name: 'Harbor Deck', tip: 'VIPs tip double but wait less. Desserts come from the bar.', firstShift: 31, lastShift: 43, layoutA: 'harbor_a', layoutB: 'harbor_b'),
];

const int kShiftCount = 43;

/// Every saucer in the campaign (3 per sitting).
const int kSaucerCount = kShiftCount * 3;

/// Terrace index (0..3) of a campaign sitting.
int terraceIndexOf(int shift) => kTerraces.indexWhere((t) => t.contains(shift));
