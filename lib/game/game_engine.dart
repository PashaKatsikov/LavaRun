import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/level.dart';

enum ToolType { wall, cooler }

enum GamePhase { planning, flowing, won, lost }

/// Holds all mutable state for a single level playthrough and runs the
/// tick-based lava flood simulation.
class GameEngine extends ChangeNotifier {
  GameEngine(this.level) {
    _reset();
  }

  final LevelData level;

  ToolType selectedTool = ToolType.wall;
  GamePhase phase = GamePhase.planning;

  final Set<int> walls = <int>{};
  final Set<int> coolers = <int>{};
  final Set<int> _frozen = <int>{};
  final Set<int> lava = <int>{};

  /// Newest lava cells added on the last tick (for animating the edge).
  Set<int> freshLava = <int>{};

  Set<int> get frozen => _frozen;

  Timer? _timer;

  int get wallsLeft => level.walls - walls.length;
  int get coolersLeft => level.coolers - coolers.length;

  bool get isPlanning => phase == GamePhase.planning;
  bool get isFlowing => phase == GamePhase.flowing;
  bool get isFinished => phase == GamePhase.won || phase == GamePhase.lost;

  void _reset() {
    walls.clear();
    coolers.clear();
    _frozen.clear();
    lava.clear();
    freshLava = <int>{};
    lava.addAll(level.startLava);
    phase = GamePhase.planning;
  }

  void restart() {
    _timer?.cancel();
    _timer = null;
    _reset();
    notifyListeners();
  }

  bool _isTerrainBuildable(int r, int c) {
    final t = level.terrainAt(r, c);
    return t == Terrain.ground || t == Terrain.channel;
  }

  /// Whether the player may place / remove a tool on this cell right now.
  bool isBuildable(int id) {
    if (phase != GamePhase.planning) return false;
    final r = level.rowOf(id);
    final c = level.colOf(id);
    if (!_isTerrainBuildable(r, c)) return false;
    if (level.startLava.contains(id)) return false;
    return true;
  }

  bool hasWall(int id) => walls.contains(id);
  bool hasCooler(int id) => coolers.contains(id);
  bool isFrozen(int id) => _frozen.contains(id);
  bool hasLava(int id) => lava.contains(id);

  /// Cells a cooler at [id] would freeze (orthogonal neighbours that are
  /// plain ground/channel and not sources/huts).
  List<int> _coolerFreezeTargets(int id) {
    final r = level.rowOf(id);
    final c = level.colOf(id);
    final result = <int>[];
    const dirs = [
      [-1, 0],
      [1, 0],
      [0, -1],
      [0, 1],
    ];
    for (final d in dirs) {
      final nr = r + d[0];
      final nc = c + d[1];
      if (nr < 0 || nr >= level.rows || nc < 0 || nc >= level.cols) continue;
      if (!_isTerrainBuildable(nr, nc)) continue;
      result.add(level.id(nr, nc));
    }
    return result;
  }

  void _recomputeFrozen() {
    _frozen.clear();
    for (final id in coolers) {
      for (final t in _coolerFreezeTargets(id)) {
        // A cell holding a wall/cooler stays as that structure visually,
        // but frozen still contributes to blocking; keep sets separate.
        _frozen.add(t);
      }
    }
    // Frozen never overrides an actual placed structure cell.
    _frozen.removeAll(coolers);
    _frozen.removeAll(walls);
  }

  /// Handle a tap on [id] during the planning phase.
  void tapCell(int id) {
    if (!isBuildable(id)) return;

    if (selectedTool == ToolType.wall) {
      if (walls.contains(id)) {
        walls.remove(id);
      } else if (coolers.contains(id)) {
        // Replace a cooler with a wall if a wall is what's selected.
        if (wallsLeft <= 0) return;
        coolers.remove(id);
        walls.add(id);
        _recomputeFrozen();
      } else {
        if (wallsLeft <= 0) return;
        walls.add(id);
      }
    } else {
      if (coolers.contains(id)) {
        coolers.remove(id);
        _recomputeFrozen();
      } else if (walls.contains(id)) {
        if (coolersLeft <= 0) return;
        walls.remove(id);
        coolers.add(id);
        _recomputeFrozen();
      } else {
        if (coolersLeft <= 0) return;
        coolers.add(id);
        _recomputeFrozen();
      }
    }
    notifyListeners();
  }

  bool _blocksLava(int id) {
    final r = level.rowOf(id);
    final c = level.colOf(id);
    if (level.terrainAt(r, c) == Terrain.rock) return true;
    if (walls.contains(id)) return true;
    if (coolers.contains(id)) return true;
    if (_frozen.contains(id)) return true;
    return false;
  }

  bool _canLavaEnter(int id) {
    if (_blocksLava(id)) return false;
    final r = level.rowOf(id);
    final c = level.colOf(id);
    final t = level.terrainAt(r, c);
    // Lava spreads across ground, channels, huts (destroying them) and craters.
    return t == Terrain.ground ||
        t == Terrain.channel ||
        t == Terrain.hut ||
        t == Terrain.crater;
  }

  /// Begin the flood. Returns immediately; state updates over time.
  void startFlow() {
    if (phase != GamePhase.planning) return;
    phase = GamePhase.flowing;
    notifyListeners();
    _timer = Timer.periodic(const Duration(milliseconds: 320), (_) => _step());
  }

  void _step() {
    final next = <int>{};
    const dirs = [
      [-1, 0],
      [1, 0],
      [0, -1],
      [0, 1],
    ];
    for (final id in lava) {
      final r = level.rowOf(id);
      final c = level.colOf(id);
      for (final d in dirs) {
        final nr = r + d[0];
        final nc = c + d[1];
        if (nr < 0 || nr >= level.rows || nc < 0 || nc >= level.cols) continue;
        final nid = level.id(nr, nc);
        if (lava.contains(nid)) continue;
        if (_canLavaEnter(nid)) next.add(nid);
      }
    }

    if (next.isEmpty) {
      _finishSimulation();
      return;
    }

    freshLava = next;
    lava.addAll(next);

    // Immediate defeat if lava touched a hut.
    for (final id in next) {
      final r = level.rowOf(id);
      final c = level.colOf(id);
      if (level.terrainAt(r, c) == Terrain.hut) {
        _timer?.cancel();
        _timer = null;
        phase = GamePhase.lost;
        notifyListeners();
        return;
      }
    }
    notifyListeners();
  }

  /// Apply the level's guaranteed hint solution (clears current placements).
  void applyHint() {
    if (phase != GamePhase.planning) return;
    walls
      ..clear()
      ..addAll(level.hintWalls);
    coolers
      ..clear()
      ..addAll(level.hintCoolers);
    _recomputeFrozen();
    notifyListeners();
  }

  /// Place a specific solution and run the flood synchronously. Returns the
  /// resulting [GamePhase] without any animation. Used for tests.
  GamePhase simulateInstant(Set<int> placeWalls, Set<int> placeCoolers) {
    walls
      ..clear()
      ..addAll(placeWalls);
    coolers
      ..clear()
      ..addAll(placeCoolers);
    _recomputeFrozen();
    lava
      ..clear()
      ..addAll(level.startLava);

    const dirs = [
      [-1, 0],
      [1, 0],
      [0, -1],
      [0, 1],
    ];
    bool changed = true;
    while (changed) {
      changed = false;
      final next = <int>{};
      for (final id in lava) {
        final r = level.rowOf(id);
        final c = level.colOf(id);
        for (final d in dirs) {
          final nr = r + d[0];
          final nc = c + d[1];
          if (nr < 0 || nr >= level.rows || nc < 0 || nc >= level.cols) {
            continue;
          }
          final nid = level.id(nr, nc);
          if (lava.contains(nid)) continue;
          if (_canLavaEnter(nid)) next.add(nid);
        }
      }
      if (next.isNotEmpty) {
        lava.addAll(next);
        changed = true;
      }
    }

    for (int r = 0; r < level.rows; r++) {
      for (int c = 0; c < level.cols; c++) {
        if (level.terrainAt(r, c) == Terrain.hut &&
            lava.contains(level.id(r, c))) {
          return GamePhase.lost;
        }
      }
    }
    return GamePhase.won;
  }

  void _finishSimulation() {
    _timer?.cancel();
    _timer = null;
    freshLava = <int>{};
    bool anyHutHit = false;
    for (int r = 0; r < level.rows; r++) {
      for (int c = 0; c < level.cols; c++) {
        if (level.terrainAt(r, c) == Terrain.hut && lava.contains(level.id(r, c))) {
          anyHutHit = true;
        }
      }
    }
    phase = anyHutHit ? GamePhase.lost : GamePhase.won;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
