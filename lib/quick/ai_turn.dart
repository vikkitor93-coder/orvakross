import '../core/game_config.dart';
import '../game/match.dart';
import '../game/opponent.dart';
import '../game/scoring.dart';
import '../puzzle/puzzle.dart';

/// Short pause so the player can see that the computer is thinking.
const Duration computerThinkDelay = Duration(milliseconds: 700);

/// True when every planned computer action follows the duel rules.
bool opponentPlanIsLegal(MatchState match, List<OpponentMove> plan) {
  if (match.finished || match.playerTurn) return false;
  if (plan.isEmpty) return false;

  final rackIds = {for (final tile in match.opponentRack) tile.id};
  final used = <int>{};
  final claimed = <String>{};
  var sawTerminal = false;

  for (final move in plan) {
    if (sawTerminal) return false;
    if (move.pass) {
      if (plan.length != 1) return false;
      sawTerminal = true;
      continue;
    }
    if (move.swapIds.isNotEmpty) {
      if (plan.length != 1) return false;
      if (move.swapIds.length > GameConfig.rackSize) return false;
      final seen = <int>{};
      for (final id in move.swapIds) {
        if (!rackIds.contains(id) || !seen.add(id)) return false;
      }
      sawTerminal = true;
      continue;
    }
    final tileId = move.tileId;
    final col = move.col;
    final row = move.row;
    if (tileId == null || col == null || row == null) return false;
    if (!rackIds.contains(tileId) || !used.add(tileId)) return false;
    if (!match.puzzle.inBounds(col, row)) return false;
    final cell = match.puzzle.cellAt(col, row);
    if (cell.kind != CellKind.letter) return false;
    final key = cellKey(col, row);
    if (match.isLocked(col, row) || match.isPending(col, row)) return false;
    if (!claimed.add(key)) return false;
    Tile? tile;
    for (final item in match.opponentRack) {
      if (item.id == tileId) tile = item;
    }
    if (tile == null || tile.letter != cell.solution) return false;
  }

  final limit = switch (match.strength) {
    OpponentStrength.easy => 1,
    OpponentStrength.medium => 2,
    OpponentStrength.hard => GameConfig.rackSize,
    OpponentStrength.expert => GameConfig.rackSize,
  };
  final placements = plan.where((m) => m.tileId != null).length;
  if (placements > limit) return false;
  return true;
}

int placementLimitFor(OpponentStrength strength) => switch (strength) {
      OpponentStrength.easy => 1,
      OpponentStrength.medium => 2,
      OpponentStrength.hard => GameConfig.rackSize,
      OpponentStrength.expert => GameConfig.rackSize,
    };
