import '../models/level.dart';

/// A horizontal rock band that fully separates the canyon except for the
/// listed open (gap) columns.
class _Band {
  const _Band(this.row, this.gaps);
  final int row;
  final List<int> gaps;
}

/// Declarative configuration for one level. A guaranteed solution
/// (sealWalls / sealCoolers on sealRow) is stored so the whole set can be
/// automatically verified as solvable.
class _Cfg {
  const _Cfg({
    required this.rows,
    required this.cols,
    required this.sources,
    required this.huts,
    required this.bands,
    required this.walls,
    required this.coolers,
    required this.sealRow,
    this.sealWalls = const [],
    this.sealCoolers = const [],
  });

  final int rows;
  final int cols;
  final List<int> sources; // columns on row 0
  final List<int> huts; // columns on last row
  final List<_Band> bands;
  final int walls;
  final int coolers;
  final int sealRow;
  final List<int> sealWalls;
  final List<int> sealCoolers;
}

/// Builds a playable [LevelData] (with terrain grid + guaranteed hint
/// solution) from a declarative [_Cfg].
LevelData _build(int index, _Cfg c) {
  final rows = c.rows;
  final cols = c.cols;

  // Base: rock canyon walls on the far left / right, ground everywhere else.
  final grid = List.generate(
    rows,
    (r) => List.generate(cols, (col) {
      if (col == 0 || col == cols - 1) return '#';
      return '.';
    }),
  );

  // Paint a lava riverbed (visual channel) down from every crater column.
  for (final sc in c.sources) {
    for (int r = 1; r < rows - 1; r++) {
      if (grid[r][sc] == '.') grid[r][sc] = '~';
    }
  }

  // Rock bands with their gap channels.
  for (final b in c.bands) {
    for (int col = 0; col < cols; col++) {
      grid[b.row][col] = '#';
    }
    for (final g in b.gaps) {
      grid[b.row][g] = '~';
    }
  }

  // Craters on the top row.
  for (final sc in c.sources) {
    grid[0][sc] = 'S';
  }
  // Huts on the bottom row.
  for (final h in c.huts) {
    grid[rows - 1][h] = 'H';
  }

  final map = grid.map((r) => r.join()).toList();

  final level = LevelData.fromMap(
    index: index,
    map: map,
    walls: c.walls,
    coolers: c.coolers,
  );

  for (final col in c.sealWalls) {
    level.hintWalls.add(c.sealRow * cols + col);
  }
  for (final col in c.sealCoolers) {
    level.hintCoolers.add(c.sealRow * cols + col);
  }
  return level;
}

// ---------------------------------------------------------------------------
// 40 hand-tuned levels, easy -> hard. Every level ships with a verified
// guaranteed solution (see test/levels_solvable_test.dart).
// ---------------------------------------------------------------------------
final List<_Cfg> _configs = <_Cfg>[
  // ---- Tier 1: learn the dam wall (7 wide) ----
  _Cfg(rows: 9, cols: 7, sources: [3], huts: [3], walls: 2, coolers: 0,
      bands: [_Band(4, [3])], sealRow: 4, sealWalls: [3]),
  _Cfg(rows: 9, cols: 7, sources: [3], huts: [3], walls: 2, coolers: 0,
      bands: [_Band(4, [3, 4])], sealRow: 4, sealWalls: [3, 4]),
  _Cfg(rows: 9, cols: 7, sources: [3], huts: [3], walls: 3, coolers: 0,
      bands: [_Band(4, [2, 3, 4])], sealRow: 4, sealWalls: [2, 3, 4]),
  _Cfg(rows: 9, cols: 7, sources: [3], huts: [3], walls: 2, coolers: 0,
      bands: [_Band(3, [2, 3]), _Band(6, [3, 4])],
      sealRow: 3, sealWalls: [2, 3]),
  _Cfg(rows: 9, cols: 7, sources: [3], huts: [3], walls: 3, coolers: 0,
      bands: [_Band(4, [1, 3, 5])], sealRow: 4, sealWalls: [1, 3, 5]),
  _Cfg(rows: 10, cols: 7, sources: [2, 4], huts: [3], walls: 3, coolers: 0,
      bands: [_Band(5, [2, 3, 4])], sealRow: 5, sealWalls: [2, 3, 4]),
  _Cfg(rows: 10, cols: 7, sources: [2], huts: [5], walls: 2, coolers: 0,
      bands: [_Band(3, [1, 2]), _Band(6, [4, 5])],
      sealRow: 3, sealWalls: [1, 2]),
  _Cfg(rows: 10, cols: 7, sources: [3], huts: [3], walls: 4, coolers: 0,
      bands: [_Band(5, [2, 3, 4, 5])], sealRow: 5, sealWalls: [2, 3, 4, 5]),

  // ---- Tier 2: the ice cooler (freezes a plus of cells) ----
  _Cfg(rows: 10, cols: 7, sources: [3], huts: [3], walls: 1, coolers: 1,
      bands: [_Band(5, [2, 3, 4])], sealRow: 5, sealCoolers: [3]),
  _Cfg(rows: 10, cols: 8, sources: [3], huts: [4], walls: 1, coolers: 2,
      bands: [_Band(5, [1, 2, 3, 4, 5, 6])],
      sealRow: 5, sealCoolers: [2, 5]),
  _Cfg(rows: 11, cols: 8, sources: [3], huts: [4], walls: 1, coolers: 1,
      bands: [_Band(6, [2, 3, 4, 5])],
      sealRow: 6, sealWalls: [5], sealCoolers: [3]),
  _Cfg(rows: 11, cols: 8, sources: [4], huts: [4], walls: 1, coolers: 1,
      bands: [_Band(4, [3, 4, 5]), _Band(7, [2, 3])],
      sealRow: 4, sealCoolers: [4]),
  _Cfg(rows: 11, cols: 8, sources: [2, 5], huts: [4], walls: 1, coolers: 2,
      bands: [_Band(6, [2, 3, 4, 5, 6])],
      sealRow: 6, sealCoolers: [3, 5]),
  _Cfg(rows: 12, cols: 8, sources: [3], huts: [4], walls: 1, coolers: 2,
      bands: [_Band(5, [1, 2, 5, 6])],
      sealRow: 5, sealCoolers: [1, 5]),
  _Cfg(rows: 12, cols: 8, sources: [2, 5], huts: [4], walls: 2, coolers: 1,
      bands: [_Band(6, [2, 3, 4, 5])],
      sealRow: 6, sealWalls: [5], sealCoolers: [3]),
  _Cfg(rows: 12, cols: 8, sources: [4], huts: [4], walls: 2, coolers: 1,
      bands: [_Band(4, [3, 4, 5]), _Band(8, [2, 3])],
      sealRow: 4, sealCoolers: [4]),

  // ---- Tier 3: wider canyons, multiple craters (9 wide) ----
  _Cfg(rows: 12, cols: 9, sources: [4], huts: [4], walls: 1, coolers: 1,
      bands: [_Band(6, [3, 4, 5])], sealRow: 6, sealCoolers: [4]),
  _Cfg(rows: 12, cols: 9, sources: [2, 6], huts: [2, 6], walls: 1, coolers: 2,
      bands: [_Band(6, [2, 3, 4, 5, 6])],
      sealRow: 6, sealCoolers: [3, 5]),
  _Cfg(rows: 13, cols: 9, sources: [2], huts: [6], walls: 3, coolers: 1,
      bands: [_Band(5, [1, 2, 3]), _Band(9, [5, 6, 7])],
      sealRow: 5, sealCoolers: [2]),
  _Cfg(rows: 13, cols: 9, sources: [4], huts: [2, 6], walls: 1, coolers: 2,
      bands: [_Band(7, [1, 2, 3, 4, 5, 6, 7])],
      sealRow: 7, sealWalls: [7], sealCoolers: [2, 5]),
  _Cfg(rows: 13, cols: 9, sources: [2, 6], huts: [4], walls: 1, coolers: 3,
      bands: [_Band(7, [1, 2, 3, 4, 5, 6, 7])],
      sealRow: 7, sealCoolers: [2, 5, 7]),
  _Cfg(rows: 13, cols: 9, sources: [4], huts: [4], walls: 2, coolers: 1,
      bands: [_Band(6, [2, 3, 4, 5, 6]), _Band(10, [3, 4, 5])],
      sealRow: 10, sealCoolers: [4]),
  _Cfg(rows: 13, cols: 9, sources: [1, 4, 7], huts: [4], walls: 3, coolers: 2,
      bands: [_Band(7, [1, 2, 3, 4, 5, 6, 7])],
      sealRow: 7, sealWalls: [4], sealCoolers: [2, 6]),
  _Cfg(rows: 14, cols: 9, sources: [3, 5], huts: [4], walls: 2, coolers: 2,
      bands: [_Band(5, [2, 3, 4, 5]), _Band(9, [3, 4, 5, 6])],
      sealRow: 5, sealWalls: [5], sealCoolers: [3]),
  _Cfg(rows: 14, cols: 9, sources: [2, 4, 6], huts: [2, 4, 6],
      walls: 3, coolers: 2,
      bands: [_Band(8, [1, 2, 3, 4, 5, 6, 7])],
      sealRow: 8, sealWalls: [4], sealCoolers: [2, 6]),
  _Cfg(rows: 14, cols: 9, sources: [3], huts: [5], walls: 3, coolers: 2,
      bands: [_Band(6, [1, 2, 4, 5, 7])],
      sealRow: 6, sealWalls: [7], sealCoolers: [1, 4]),
  _Cfg(rows: 14, cols: 9, sources: [1, 4, 7], huts: [4], walls: 2, coolers: 2,
      bands: [_Band(7, [1, 2, 3, 4, 5, 6, 7])],
      sealRow: 7, sealWalls: [4], sealCoolers: [2, 6]),
  _Cfg(rows: 14, cols: 9, sources: [3], huts: [3], walls: 2, coolers: 1,
      bands: [_Band(5, [3, 4, 5]), _Band(10, [2, 3, 4])],
      sealRow: 10, sealCoolers: [3]),

  // ---- Tier 4: the crucible ----
  _Cfg(rows: 14, cols: 9, sources: [2, 4, 6], huts: [2, 4, 6],
      walls: 3, coolers: 2,
      bands: [_Band(7, [1, 2, 3, 4, 5, 6, 7])],
      sealRow: 7, sealWalls: [4], sealCoolers: [2, 6]),
  _Cfg(rows: 14, cols: 9, sources: [4], huts: [4], walls: 2, coolers: 2,
      bands: [_Band(6, [2, 3, 4, 5, 6]), _Band(10, [2, 3, 4, 5, 6])],
      sealRow: 6, sealCoolers: [3, 5]),
  _Cfg(rows: 14, cols: 9, sources: [1, 3, 5, 7], huts: [4],
      walls: 1, coolers: 3,
      bands: [_Band(8, [1, 2, 3, 4, 5, 6, 7])],
      sealRow: 8, sealCoolers: [2, 5, 7]),
  _Cfg(rows: 14, cols: 9, sources: [4], huts: [4], walls: 2, coolers: 2,
      bands: [_Band(5, [2, 3, 4, 5]), _Band(9, [3, 4, 5, 6]),
        _Band(12, [2, 3, 4, 5])],
      sealRow: 5, sealWalls: [5], sealCoolers: [3]),
  _Cfg(rows: 14, cols: 9, sources: [2, 6], huts: [1, 4, 7],
      walls: 3, coolers: 2,
      bands: [_Band(8, [1, 2, 3, 4, 5, 6, 7])],
      sealRow: 8, sealWalls: [4], sealCoolers: [2, 6]),
  _Cfg(rows: 14, cols: 9, sources: [4], huts: [4], walls: 2, coolers: 3,
      bands: [_Band(6, [1, 2, 4, 5, 6, 7])],
      sealRow: 6, sealCoolers: [1, 5, 7]),
  _Cfg(rows: 14, cols: 9, sources: [3, 5], huts: [3, 5], walls: 2, coolers: 3,
      bands: [_Band(5, [1, 2, 3, 4, 5, 6, 7]),
        _Band(10, [1, 2, 3, 4, 5, 6, 7])],
      sealRow: 5, sealWalls: [4], sealCoolers: [2, 5, 7]),
  _Cfg(rows: 14, cols: 9, sources: [1, 4, 7], huts: [1, 4, 7],
      walls: 3, coolers: 2,
      bands: [_Band(7, [1, 2, 3, 4, 5, 6, 7])],
      sealRow: 7, sealWalls: [4], sealCoolers: [2, 6]),
  _Cfg(rows: 14, cols: 9, sources: [2, 4, 6], huts: [4], walls: 2, coolers: 2,
      bands: [_Band(6, [2, 3, 4, 5, 6]), _Band(10, [2, 3, 4, 5, 6])],
      sealRow: 6, sealCoolers: [3, 5]),
  _Cfg(rows: 14, cols: 9, sources: [1, 4, 7], huts: [1, 4, 7],
      walls: 3, coolers: 2,
      bands: [_Band(8, [1, 2, 3, 4, 5, 6, 7])],
      sealRow: 8, sealWalls: [4], sealCoolers: [2, 6]),
  _Cfg(rows: 14, cols: 9, sources: [2, 6], huts: [2, 4, 6],
      walls: 3, coolers: 2,
      bands: [_Band(5, [2, 3, 4, 5]), _Band(9, [3, 4, 5, 6]),
        _Band(12, [2, 3, 4, 5])],
      sealRow: 5, sealWalls: [5], sealCoolers: [3]),
  _Cfg(rows: 14, cols: 9, sources: [1, 4, 7], huts: [1, 4, 7],
      walls: 3, coolers: 3,
      bands: [_Band(7, [1, 2, 3, 4, 5, 6, 7]),
        _Band(11, [2, 3, 4, 5, 6])],
      sealRow: 7, sealCoolers: [2, 5, 7]),
];

List<LevelData>? _cache;

List<LevelData> get levels {
  _cache ??= [
    for (int i = 0; i < _configs.length; i++) _build(i, _configs[i]),
  ];
  return _cache!;
}

int get levelCount => _configs.length;
