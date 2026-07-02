/// Static cell terrain types parsed from a level's ASCII map.
enum Terrain {
  /// Buildable ground where lava can flow.
  ground,

  /// A lava channel / riverbed. Lava flows here; still buildable.
  channel,

  /// Solid volcanic rock. Blocks lava, cannot be built on.
  rock,

  /// Lava source (crater). Emits lava, cannot be built on.
  crater,

  /// A village hut. Must be protected. Lava reaching it means defeat.
  hut,
}

class LevelData {
  LevelData({
    required this.index,
    required this.rows,
    required this.cols,
    required this.terrain,
    required this.startLava,
    required this.walls,
    required this.coolers,
  });

  /// Zero-based level index.
  final int index;
  final int rows;
  final int cols;

  /// terrain[r][c]
  final List<List<Terrain>> terrain;

  /// Cells that already contain lava at the start (besides craters).
  final Set<int> startLava;

  /// Budget of dam wall blocks the player may place.
  final int walls;

  /// Budget of ice coolers the player may place.
  final int coolers;

  /// A guaranteed winning placement (cell ids). Used to verify solvability
  /// and to power the in-game "Hint" button.
  final Set<int> hintWalls = <int>{};
  final Set<int> hintCoolers = <int>{};

  int id(int r, int c) => r * cols + c;
  int rowOf(int id) => id ~/ cols;
  int colOf(int id) => id % cols;

  Terrain terrainAt(int r, int c) => terrain[r][c];

  int get displayNumber => index + 1;

  /// Build a level from a list of equal-length strings.
  ///
  /// Legend:
  ///   '.' ground   '~' channel   '#' rock
  ///   'S' crater (source)   'H' hut   'L' pre-filled lava
  factory LevelData.fromMap({
    required int index,
    required List<String> map,
    required int walls,
    required int coolers,
  }) {
    final int rows = map.length;
    final int cols = map[0].length;
    final terrain = <List<Terrain>>[];
    final startLava = <int>{};
    for (int r = 0; r < rows; r++) {
      final line = map[r];
      assert(line.length == cols, 'Level $index row $r width mismatch');
      final rowList = <Terrain>[];
      for (int c = 0; c < cols; c++) {
        final ch = line[c];
        switch (ch) {
          case '#':
            rowList.add(Terrain.rock);
            break;
          case '~':
            rowList.add(Terrain.channel);
            break;
          case 'S':
            rowList.add(Terrain.crater);
            startLava.add(r * cols + c);
            break;
          case 'H':
            rowList.add(Terrain.hut);
            break;
          case 'L':
            rowList.add(Terrain.channel);
            startLava.add(r * cols + c);
            break;
          case '.':
          default:
            rowList.add(Terrain.ground);
            break;
        }
      }
      terrain.add(rowList);
    }
    return LevelData(
      index: index,
      rows: rows,
      cols: cols,
      terrain: terrain,
      startLava: startLava,
      walls: walls,
      coolers: coolers,
    );
  }
}
