import '../core/game_config.dart';
import '../core/seeded_random.dart';
import 'match.dart';
import 'scoring.dart';

class OpponentMove {
  const OpponentMove.place(this.tileId, this.col, this.row)
      : swapIds = const [],
        pass = false;
  const OpponentMove.swap(this.swapIds)
      : tileId = null,
        col = null,
        row = null,
        pass = false;
  const OpponentMove.pass()
      : tileId = null,
        col = null,
        row = null,
        swapIds = const [],
        pass = true;

  final int? tileId;
  final int? col;
  final int? row;
  final List<int> swapIds;
  final bool pass;
}

/// Offline opponent. Every choice is drawn from the match seed and turn number.
class ComputerOpponent {
  List<OpponentMove> plan(MatchState match) {
    final rng = SeededRandom(mixSeed([match.seed, match.turnNumber, 404]));
    final strength = match.strength;
    final limit = switch (strength) {
      OpponentStrength.easy => 1,
      OpponentStrength.medium => 2,
      OpponentStrength.hard => GameConfig.rackSize,
      OpponentStrength.expert => GameConfig.rackSize,
    };

    if (strength == OpponentStrength.easy && rng.nextInt(100) < 35) {
      return const [OpponentMove.pass()];
    }

    final moves = <OpponentMove>[];
    final usedTiles = <int>{};
    final claimed = <String>{};

    for (var n = 0; n < limit; n++) {
      final choice = _bestPlacement(match, rng, usedTiles, claimed, strength);
      if (choice == null) break;
      moves.add(choice);
      usedTiles.add(choice.tileId!);
      claimed.add(cellKey(choice.col!, choice.row!));
    }

    if (moves.isEmpty) {
      if (match.bag.isNotEmpty && match.opponentRack.isNotEmpty) {
        final count = strength == OpponentStrength.hard ||
                strength == OpponentStrength.expert
            ? match.opponentRack.length
            : 1 + rng.nextInt(match.opponentRack.length);
        final ids = match.opponentRack.map((t) => t.id).toList();
        rng.shuffle(ids);
        return [OpponentMove.swap(ids.take(count).toList())];
      }
      return const [OpponentMove.pass()];
    }
    return moves;
  }

  OpponentMove? _bestPlacement(
    MatchState match,
    SeededRandom rng,
    Set<int> usedTiles,
    Set<String> claimed,
    OpponentStrength strength,
  ) {
    final options = <OpponentMove>[];
    for (final tile in match.opponentRack) {
      if (usedTiles.contains(tile.id)) continue;
      for (final pos in match.puzzle.letterCells) {
        final col = pos[0];
        final row = pos[1];
        final key = cellKey(col, row);
        if (match.isLocked(col, row) || match.isPending(col, row)) continue;
        if (claimed.contains(key)) continue;
        if (match.puzzle.cellAt(col, row).solution != tile.letter) continue;
        options.add(OpponentMove.place(tile.id, col, row));
      }
    }
    if (options.isEmpty) return null;
    if (strength == OpponentStrength.easy) {
      return options[rng.nextInt(options.length)];
    }
    options.sort((a, b) {
      final scoreB = _wordProgress(match, b.col!, b.row!, claimed);
      final scoreA = _wordProgress(match, a.col!, a.row!, claimed);
      return scoreB.compareTo(scoreA);
    });
    if (strength == OpponentStrength.medium && rng.nextBool()) {
      return options[rng.nextInt(options.length)];
    }
    if (strength == OpponentStrength.expert) {
      return options.first;
    }
    return options.first;
  }

  int _wordProgress(MatchState match, int col, int row, Set<String> claimed) {
    var best = 0;
    for (final word in match.puzzle.words) {
      final owns = word.cells.any((c) => c[0] == col && c[1] == row);
      if (!owns) continue;
      var filled = 0;
      for (final cell in word.cells) {
        final key = cellKey(cell[0], cell[1]);
        if (match.locked.contains(key) ||
            match.pending.containsKey(key) ||
            claimed.contains(key) ||
            (cell[0] == col && cell[1] == row)) {
          filled++;
        }
      }
      if (filled > best) best = filled;
    }
    return best;
  }
}
