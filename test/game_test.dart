import 'package:flutter_test/flutter_test.dart';
import 'package:orvakross/core/game_config.dart';
import 'package:orvakross/game/match.dart';
import 'package:orvakross/game/opponent.dart';
import 'package:orvakross/game/scoring.dart';
import 'package:orvakross/puzzle/puzzle.dart';

Puzzle tinyPuzzle() {
  // 4x4 board: clue border and one 3-letter across and down crossing.
  final cells = <PuzzleCell>[
    PuzzleCell.block(),
    PuzzleCell.clue([const ClueText(dir: ArrowDir.down, text: 'A')]),
    PuzzleCell.clue([const ClueText(dir: ArrowDir.down, text: 'B')]),
    PuzzleCell.clue([const ClueText(dir: ArrowDir.down, text: 'C')]),
    PuzzleCell.clue([const ClueText(dir: ArrowDir.right, text: 'R')]),
    PuzzleCell.letter('A'),
    PuzzleCell.letter('B'),
    PuzzleCell.letter('C'),
    PuzzleCell.block(),
    PuzzleCell.letter('D'),
    PuzzleCell.letter('E'),
    PuzzleCell.letter('F'),
    PuzzleCell.block(),
    PuzzleCell.letter('G'),
    PuzzleCell.letter('H'),
    PuzzleCell.letter('I'),
  ];
  return Puzzle(
    id: 'tiny',
    seed: 1,
    language: 'en',
    cols: 4,
    rows: 4,
    cells: cells,
    words: [
      WordSlot(answer: 'ABC', clue: 'R', dir: ArrowDir.right, cells: [[1, 1], [2, 1], [3, 1]]),
      WordSlot(answer: 'DEF', clue: 'R', dir: ArrowDir.right, cells: [[1, 2], [2, 2], [3, 2]]),
      WordSlot(answer: 'GHI', clue: 'R', dir: ArrowDir.right, cells: [[1, 3], [2, 3], [3, 3]]),
      WordSlot(answer: 'ADG', clue: 'A', dir: ArrowDir.down, cells: [[1, 1], [1, 2], [1, 3]]),
      WordSlot(answer: 'BEH', clue: 'B', dir: ArrowDir.down, cells: [[2, 1], [2, 2], [2, 3]]),
      WordSlot(answer: 'CFI', clue: 'C', dir: ArrowDir.down, cells: [[3, 1], [3, 2], [3, 3]]),
    ],
    starters: [
      [1, 1],
    ],
  );
}

void main() {
  test('wrong letter is rejected and correct letter can be returned', () {
    final match = MatchState.start(
      id: 't',
      mode: MatchMode.quick,
      seed: 7,
      puzzle: tinyPuzzle(),
      strength: OpponentStrength.easy,
    );
    final empty = match.puzzle.letterCells.firstWhere(
      (p) => !match.isLocked(p[0], p[1]),
    );
    final needed = match.puzzle.cellAt(empty[0], empty[1]).solution!;
    final wrong = match.playerRack.where((t) => t.letter != needed);
    if (wrong.isNotEmpty) {
      expect(match.placeFromRack(wrong.first.id, empty[0], empty[1]), isFalse);
      expect(match.pending, isEmpty);
    }
    final right = match.playerRack.firstWhere((t) => t.letter == needed);
    expect(match.placeFromRack(right.id, empty[0], empty[1]), isTrue);
    expect(match.pending, isNotEmpty);
    expect(match.returnPending(empty[0], empty[1]), isTrue);
    expect(match.pending, isEmpty);
    expect(match.playerRack.any((t) => t.id == right.id), isTrue);
    expect(match.playerRack.firstWhere((t) => t.id == right.id).slot, right.slot);
  });

  test('a returned tile keeps its rack slot', () {
    final match = MatchState.start(
      id: 'slot',
      mode: MatchMode.quick,
      seed: 7,
      puzzle: tinyPuzzle(),
      strength: OpponentStrength.easy,
    );
    final tile = match.playerRack.first;
    final slot = tile.slot;
    final empty = match.puzzle.letterCells.firstWhere(
      (p) => !match.isLocked(p[0], p[1]) && match.puzzle.cellAt(p[0], p[1]).solution == tile.letter,
      orElse: () => match.puzzle.letterCells.firstWhere((p) => !match.isLocked(p[0], p[1])),
    );
    if (match.puzzle.cellAt(empty[0], empty[1]).solution != tile.letter) {
      final index = match.playerRack.indexWhere((t) => t.id == tile.id);
      match.playerRack[index] = Tile(tile.id, match.puzzle.cellAt(empty[0], empty[1]).solution!, slot);
    }
    expect(match.placeFromRack(tile.id, empty[0], empty[1]), isTrue);
    expect(match.playerRack.any((t) => t.slot == slot), isFalse);
    expect(match.returnPending(empty[0], empty[1]), isTrue);
    expect(match.playerRack.firstWhere((t) => t.id == tile.id).slot, slot);
  });

  test('scoring counts letters, finished words and a full rack', () {
    final puzzle = tinyPuzzle();
    final result = scoreTurn(
      puzzle: puzzle,
      lockedBefore: {'1,1'},
      placed: [
        [2, 1],
        [3, 1],
      ],
      rackSizeBefore: 5,
    );
    expect(result.letterPoints, 2 * GameConfig.pointsPerLetter);
    expect(result.completedWords, contains('ABC'));
    expect(result.wordBonus, 3 * GameConfig.wordBonusPerLetter);
    expect(result.rackBonus, 0);

    final full = scoreTurn(
      puzzle: puzzle,
      lockedBefore: {'1,1'},
      placed: [
        [2, 1],
        [3, 1],
        [1, 2],
        [2, 2],
        [3, 2],
      ],
      rackSizeBefore: 5,
    );
    expect(full.rackBonus, GameConfig.fullRackBonus);
  });

  test('computer opponent only plans legal placements', () {
    final match = MatchState.start(
      id: 't',
      mode: MatchMode.quick,
      seed: 11,
      puzzle: tinyPuzzle(),
      strength: OpponentStrength.hard,
    );
    match.pass();
    expect(match.playerTurn, isFalse);
    final plan = ComputerOpponent().plan(match);
    expect(plan, isNotEmpty);
    for (final move in plan) {
      if (move.tileId == null) continue;
      final tile = match.opponentRack.firstWhere((t) => t.id == move.tileId);
      expect(match.puzzle.cellAt(move.col!, move.row!).solution, tile.letter);
    }
  });
}
