import '../core/game_config.dart';
import '../puzzle/puzzle.dart';

class ScoreResult {
  const ScoreResult({
    required this.letterPoints,
    required this.wordBonus,
    required this.rackBonus,
    required this.completedWords,
  });

  final int letterPoints;
  final int wordBonus;
  final int rackBonus;
  final List<String> completedWords;

  int get total => letterPoints + wordBonus + rackBonus;
}

String cellKey(int col, int row) => '$col,$row';

/// Scores one submitted turn. [lockedBefore] is the set of cells already locked
/// before this turn. [placed] is the cells locked by this turn.
ScoreResult scoreTurn({
  required Puzzle puzzle,
  required Set<String> lockedBefore,
  required List<List<int>> placed,
  required int rackSizeBefore,
}) {
  final letterPoints = placed.length * GameConfig.pointsPerLetter;
  final lockedAfter = {...lockedBefore};
  for (final cell in placed) {
    lockedAfter.add(cellKey(cell[0], cell[1]));
  }

  final completed = <String>[];
  var wordBonus = 0;
  for (final word in puzzle.words) {
    final wasDone = word.cells.every(
      (c) => lockedBefore.contains(cellKey(c[0], c[1])),
    );
    final nowDone = word.cells.every(
      (c) => lockedAfter.contains(cellKey(c[0], c[1])),
    );
    if (!wasDone && nowDone) {
      completed.add(word.answer);
      wordBonus += word.answer.length * GameConfig.wordBonusPerLetter;
    }
  }

  final rackBonus = rackSizeBefore == GameConfig.rackSize &&
          placed.length == GameConfig.rackSize
      ? GameConfig.fullRackBonus
      : 0;

  return ScoreResult(
    letterPoints: letterPoints,
    wordBonus: wordBonus,
    rackBonus: rackBonus,
    completedWords: completed,
  );
}
