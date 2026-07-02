import 'package:flutter/material.dart';

import '../assets.dart';
import '../game/game_engine.dart';
import '../models/level.dart';
import '../theme.dart';

/// Renders the grid of terrain, placed tools and flowing lava. Handles taps.
class GameBoard extends StatelessWidget {
  const GameBoard({super.key, required this.engine, required this.pulse});

  final GameEngine engine;

  /// 0..1 animated value used to make lava shimmer.
  final double pulse;

  @override
  Widget build(BuildContext context) {
    final level = engine.level;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Chrome around the grid: padding (6*2) + border (3*2).
        const chrome = 18.0;
        final availW = constraints.maxWidth - chrome;
        final availH = constraints.maxHeight - chrome;
        final cell = (availW / level.cols < availH / level.rows
                ? availW / level.cols
                : availH / level.rows)
            .floorToDouble()
            .clamp(1.0, double.infinity);
        final boardW = cell * level.cols;
        final boardH = cell * level.rows;
        return Center(
          child: Container(
            width: boardW + chrome,
            height: boardH + chrome,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: LavaColors.stoneDark,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.black.withValues(alpha: 0.4), width: 3),
              boxShadow: const [
                BoxShadow(color: Colors.black45, blurRadius: 12, offset: Offset(0, 6)),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: boardW,
                height: boardH,
                child: Column(
                  children: [
                    for (int r = 0; r < level.rows; r++)
                      Row(
                        children: [
                          for (int c = 0; c < level.cols; c++)
                            _Cell(
                              engine: engine,
                              level: level,
                              r: r,
                              c: c,
                              size: cell,
                              pulse: pulse,
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.engine,
    required this.level,
    required this.r,
    required this.c,
    required this.size,
    required this.pulse,
  });

  final GameEngine engine;
  final LevelData level;
  final int r;
  final int c;
  final double size;
  final double pulse;

  @override
  Widget build(BuildContext context) {
    final id = level.id(r, c);
    final terrain = level.terrainAt(r, c);
    final hasLava = engine.hasLava(id);
    final isFresh = engine.freshLava.contains(id);
    final hasWall = engine.hasWall(id);
    final hasCooler = engine.hasCooler(id);
    final isFrozen = engine.isFrozen(id);
    final buildable = engine.isBuildable(id);

    final layers = <Widget>[];

    // Base terrain tile.
    String base;
    switch (terrain) {
      case Terrain.rock:
        base = A.rock;
        break;
      case Terrain.channel:
        base = A.riverbed;
        break;
      case Terrain.crater:
        base = A.riverbed;
        break;
      default:
        base = A.dirt;
    }
    layers.add(Positioned.fill(
      child: Image.asset(base, fit: BoxFit.cover, gaplessPlayback: true),
    ));

    // Lava overlay.
    if (hasLava && terrain != Terrain.rock) {
      layers.add(Positioned.fill(
        child: Opacity(
          opacity: isFresh ? 0.72 + 0.28 * pulse : 0.94,
          child: Image.asset(A.lava, fit: BoxFit.cover, gaplessPlayback: true),
        ),
      ));
      layers.add(Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: LavaColors.lavaGlow.withValues(alpha: 0.35 + 0.25 * pulse),
                blurRadius: size * 0.25,
              ),
            ],
          ),
        ),
      ));
    }

    // Frozen tint.
    if (isFrozen) {
      layers.add(Positioned.fill(
        child: Container(
          color: LavaColors.ice.withValues(alpha: 0.45),
        ),
      ));
      layers.add(Positioned.fill(
        child: Icon(Icons.ac_unit,
            color: Colors.white.withValues(alpha: 0.8), size: size * 0.5),
      ));
    }

    // Structures.
    if (terrain == Terrain.crater) {
      layers.add(_sprite(A.crater, 1.06));
    } else if (terrain == Terrain.hut) {
      layers.add(_sprite(A.villageHut, hasLava ? 0.85 : 0.98));
      if (hasLava) {
        layers.add(Positioned.fill(
          child: Icon(Icons.local_fire_department,
              color: LavaColors.lavaGlow, size: size * 0.6),
        ));
      }
    }
    if (hasWall) layers.add(_sprite(A.damWall, 1.02));
    if (hasCooler) layers.add(_sprite(A.iceCooler, 1.02));

    // Buildable hint highlight.
    if (buildable && !hasWall && !hasCooler) {
      layers.add(Positioned.fill(
        child: Container(
          margin: EdgeInsets.all(size * 0.08),
          decoration: BoxDecoration(
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.18),
              width: 1.2,
            ),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ));
    }

    return GestureDetector(
      onTap: () => engine.tapCell(id),
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(fit: StackFit.expand, children: layers),
      ),
    );
  }

  Widget _sprite(String asset, double scale) {
    return Center(
      child: SizedBox(
        width: size * scale,
        height: size * scale,
        child: Image.asset(asset, fit: BoxFit.contain, gaplessPlayback: true),
      ),
    );
  }
}
