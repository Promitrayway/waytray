import '../engine/layout.dart';

/// The eight terrace layouts (GDD §6.3 — the source of truth).
const Map<String, List<String>> kLayoutRows = {
  'bakery_a': ['###H###', '...S...', '.......', '.T...T.', '.......', '..#.#..', '.......', '.T...T.', '.......', '..T#T..'],
  'bakery_b': ['##H####', '..S....', '.T.#.T.', '.......', 'T.....T', '...#...', '.T...T.', '.......', '#.....#', '..T.T..'],
  'fountain_a': ['###H###', '...S...', '.T...T.', '...#...', '.T.#.T.', '...#...', '.T...T.', '.......', 'T.....T', '...T...'],
  'fountain_b': ['H######', 'S......', '..T.T..', '.#...#.', 'T.....T', '..###..', 'T.....T', '.#...#.', '..T.T..', '.......'],
  'garden_a': ['###H###', '...S...', '.T.~.T.', '..~.~..', 'T.....T', '.#.~.#.', 'T..~..T', '..~.~..', '.T...T.', '...T...'],
  'garden_b': ['##H##.#', '..S..~.', 'T..#..T', '.~...~.', '.T.#.T.', '..~.~..', 'T..#..T', '.~...~.', '.T...T.', '..T.T..'],
  'harbor_a': ['#H###D#', '.S.....', '.T...T.', '.......', 'T.#.#.T', '.......', '.T.~.T.', '...#...', 'T.....T', '..T.T..'],
  'harbor_b': ['H#####D', 'S......', '..T.T..', 'T.....T', '..#~#..', 'T.....T', '..T.T..', '.#...#.', 'T.....T', '.T...T.'],
};

final Map<String, Layout> _cache = {};

/// Parsed layout by id (cached).
Layout layoutById(String id) =>
    _cache.putIfAbsent(id, () => Layout.parse(id, kLayoutRows[id]!));
