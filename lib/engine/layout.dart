import 'dart:collection';

/// One terrace cell. See GDD §2.1.
enum Cell { floor, planter, hatch, dessertBar, table, puddle }

/// A grid position. x = column (0..6), y = row (0..9, 0 at the top).
class Pos {
  const Pos(this.x, this.y);
  final int x;
  final int y;

  bool isNextTo(Pos o) => (x - o.x).abs() + (y - o.y).abs() == 1;

  @override
  bool operator ==(Object other) => other is Pos && other.x == x && other.y == y;
  @override
  int get hashCode => x * 31 + y;
  @override
  String toString() => '($x,$y)';
}

const List<Pos> kDirs = [Pos(1, 0), Pos(-1, 0), Pos(0, 1), Pos(0, -1)];

/// A parsed terrace layout (GDD §6.3 strings).
class Layout {
  Layout._(this.id, this.rows, this._cells, this.start, this.tables,
      this.hatch, this.dessertBar);

  /// Parses rows of `.#HDT~S`. Tables are numbered 1..n in reading order.
  factory Layout.parse(String id, List<String> rows) {
    final cells = <List<Cell>>[];
    Pos? start;
    Pos? hatch;
    Pos? bar;
    final tables = <Pos>[];
    for (var y = 0; y < rows.length; y++) {
      final row = <Cell>[];
      for (var x = 0; x < rows[y].length; x++) {
        final c = rows[y][x];
        switch (c) {
          case '.':
            row.add(Cell.floor);
          case 'S':
            row.add(Cell.floor);
            start = Pos(x, y);
          case '#':
            row.add(Cell.planter);
          case 'H':
            row.add(Cell.hatch);
            hatch = Pos(x, y);
          case 'D':
            row.add(Cell.dessertBar);
            bar = Pos(x, y);
          case 'T':
            row.add(Cell.table);
            tables.add(Pos(x, y));
          case '~':
            row.add(Cell.puddle);
          default:
            throw FormatException('Unknown cell "$c" in layout $id');
        }
      }
      cells.add(row);
    }
    if (start == null || hatch == null) {
      throw FormatException('Layout $id needs S and H');
    }
    return Layout._(id, List.unmodifiable(rows), cells, start, tables, hatch, bar);
  }

  final String id;
  final List<String> rows;
  final List<List<Cell>> _cells;
  final Pos start;

  /// Every table in reading order; table number = index + 1.
  final List<Pos> tables;
  final Pos hatch;
  final Pos? dessertBar;

  int get width => _cells.first.length;
  int get height => _cells.length;

  bool inside(Pos p) => p.x >= 0 && p.y >= 0 && p.x < width && p.y < height;
  Cell cellAt(Pos p) => _cells[p.y][p.x];

  /// Floor or puddle (walkable).
  bool isWalkable(Pos p) =>
      inside(p) && (cellAt(p) == Cell.floor || cellAt(p) == Cell.puddle);

  List<Pos> get walkableCells => [
        for (var y = 0; y < height; y++)
          for (var x = 0; x < width; x++)
            if (isWalkable(Pos(x, y))) Pos(x, y),
      ];

  /// Walkable cells reachable from the start (spawns for Biscuit and the
  /// Quick Cup use only these; garden_a has walled-off floor).
  late final Set<Pos> reachableFromStart = () {
    final seen = <Pos>{start};
    final q = Queue<Pos>()..add(start);
    while (q.isNotEmpty) {
      final c = q.removeFirst();
      for (final d in kDirs) {
        final n = Pos(c.x + d.x, c.y + d.y);
        if (isWalkable(n) && seen.add(n)) q.add(n);
      }
    }
    return seen;
  }();

  /// Shortest walkable route from [from] (exclusive) to a cell satisfying
  /// [isGoal]. Returns null when unreachable; [] when [from] already is a goal.
  List<Pos>? bfs(Pos from, bool Function(Pos) isGoal) {
    final prev = <Pos, Pos?>{from: null};
    final q = Queue<Pos>()..add(from);
    while (q.isNotEmpty) {
      final c = q.removeFirst();
      if (isGoal(c)) {
        final out = <Pos>[];
        var cur = c;
        while (cur != from) {
          out.add(cur);
          cur = prev[cur]!;
        }
        return out.reversed.toList();
      }
      for (final d in kDirs) {
        final n = Pos(c.x + d.x, c.y + d.y);
        if (!prev.containsKey(n) && isWalkable(n)) {
          prev[n] = c;
          q.add(n);
        }
      }
    }
    return null;
  }

  /// Route to a walkable cell next to [target] (for tables, hatch, bar), or to
  /// [target] itself when it is walkable.
  List<Pos>? routeTo(Pos from, Pos target) => isWalkable(target)
      ? bfs(from, (p) => p == target)
      : bfs(from, (p) => p.isNextTo(target));
}
