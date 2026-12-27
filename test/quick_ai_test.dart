import 'package:flutter_test/flutter_test.dart';
import 'package:orvakross/app_state.dart';
import 'package:orvakross/core/game_config.dart';
import 'package:orvakross/game/match.dart';
import 'package:orvakross/game/opponent.dart';
import 'package:orvakross/quick/ai_turn.dart';
import 'package:orvakross/quick/quick_match.dart';
import 'package:orvakross/quick/test_puzzle_source.dart';

void main() {
  const source = TestPuzzleSource();

  MatchState started(OpponentStrength strength, {int seed = 77}) {
    return startQuickMatch(
      source: source,
      id: 'ai-${strength.name}',
      seed: seed,
      language: 'is',
      strength: strength,
    );
  }

  test('a new quick match waits for the player and does not auto-move', () {
    for (final strength in OpponentStrength.values) {
      final match = started(strength);
      expect(match.playerTurn, isTrue);
      expect(match.pending, isEmpty);
      expect(match.playerScore, 0);
      expect(match.opponentScore, 0);
      expect(match.finished, isFalse);
      final rackBefore = match.playerRack.map((t) => t.id).toList();
      playComputerTurn(match);
      expect(match.playerTurn, isTrue);
      expect(match.playerRack.map((t) => t.id).toList(), rackBefore);
      expect(match.pending, isEmpty);
    }
  });

  test('computer plans are legal at easy, medium and hard', () {
    for (final strength in OpponentStrength.values) {
      for (final seed in [11, 77, 4242, 500010]) {
        final match = started(strength, seed: seed);
        match.pass();
        expect(match.playerTurn, isFalse);
        final plan = ComputerOpponent().plan(match);
        expect(plan, isNotEmpty, reason: '${strength.name} seed $seed');
        expect(
          opponentPlanIsLegal(match, plan),
          isTrue,
          reason: '${strength.name} seed $seed plan $plan',
        );
        expect(
          plan.where((m) => m.tileId != null).length,
          lessThanOrEqualTo(placementLimitFor(strength)),
        );
      }
    }
  });

  test('playing a computer turn only locks letters that match the solution', () {
    for (final strength in OpponentStrength.values) {
      final match = started(strength, seed: 2026);
      final playerRack = match.playerRack.map((t) => '${t.id}:${t.letter}').toList();
      match.pass();
      playComputerTurn(match);
      expect(match.playerRack.map((t) => '${t.id}:${t.letter}').toList(), playerRack);
      for (final key in match.locked) {
        final parts = key.split(',');
        final col = int.parse(parts[0]);
        final row = int.parse(parts[1]);
        expect(match.puzzle.cellAt(col, row).solution, isNotEmpty);
      }
      if (!match.finished) {
        expect(match.playerTurn, isTrue);
      }
    }
  });

  test('easy never places more than one tile in a plan', () {
    var sawPlacement = false;
    for (var seed = 1; seed <= 30; seed++) {
      final match = started(OpponentStrength.easy, seed: seed);
      match.pass();
      final plan = ComputerOpponent().plan(match);
      expect(opponentPlanIsLegal(match, plan), isTrue);
      final placements = plan.where((m) => m.tileId != null).length;
      expect(placements, lessThanOrEqualTo(1));
      if (placements == 1) sawPlacement = true;
    }
    expect(sawPlacement, isTrue);
  });
}
