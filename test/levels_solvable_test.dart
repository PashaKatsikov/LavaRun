import 'package:flutter_test/flutter_test.dart';
import 'package:lavarun/data/levels.dart';
import 'package:lavarun/game/game_engine.dart';

void main() {
  test('there are 40 levels', () {
    expect(levels.length, 40);
  });

  for (final level in levels) {
    final n = level.displayNumber;

    test('level $n loses when nothing is placed (non-trivial)', () {
      final engine = GameEngine(level);
      expect(engine.simulateInstant(<int>{}, <int>{}), GamePhase.lost,
          reason: 'Level $n should threaten the huts with no defenses.');
      engine.dispose();
    });

    test('level $n hint solution fits the budget', () {
      expect(level.hintWalls.length, lessThanOrEqualTo(level.walls),
          reason: 'Level $n hint uses too many walls.');
      expect(level.hintCoolers.length, lessThanOrEqualTo(level.coolers),
          reason: 'Level $n hint uses too many coolers.');
    });

    test('level $n is solvable with its hint', () {
      final engine = GameEngine(level);
      expect(engine.simulateInstant(level.hintWalls, level.hintCoolers),
          GamePhase.won,
          reason: 'Level $n hint solution must protect every hut.');
      engine.dispose();
    });
  }
}
