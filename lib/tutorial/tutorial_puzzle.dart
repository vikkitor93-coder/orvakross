import '../core/game_config.dart';
import '../game/match.dart';
import '../game/scoring.dart';
import '../puzzle/puzzle.dart';

/// Fixed tutorial seed. The board never depends on the campaign generator.
const int tutorialSeed = 42;

/// Target cell for the drag-and-submit steps: the second letter of the first word.
const List<int> tutorialDragCell = [2, 1];

Puzzle tutorialPuzzle(String language) {
  return language == 'en' ? _englishPuzzle() : _icelandicPuzzle();
}

MatchState tutorialMatch(String language) {
  final puzzle = tutorialPuzzle(language);
  final needed = puzzle.cellAt(tutorialDragCell[0], tutorialDragCell[1]).solution!;
  final rackLetters = language == 'en'
      ? <String>[needed, 'N', 'E', 'B', 'T']
      : <String>[needed, 'S', 'R', 'B', 'L'];
  final remaining = <String>[];
  for (final pos in puzzle.letterCells) {
    if (pos[0] == puzzle.starters.first[0] && pos[1] == puzzle.starters.first[1]) {
      continue;
    }
    remaining.add(puzzle.cellAt(pos[0], pos[1]).solution!);
  }
  for (final letter in rackLetters) {
    remaining.remove(letter);
  }

  var nextId = 1;
  final playerRack = <Tile>[
    for (var slot = 0; slot < rackLetters.length; slot++)
      Tile(nextId++, rackLetters[slot], slot),
  ];
  final bag = <Tile>[
    for (final letter in remaining) Tile(nextId++, letter),
  ];
  final opponentRack = <Tile>[
    for (var slot = 0; slot < GameConfig.rackSize; slot++)
      Tile(nextId++, language == 'en' ? 'A' : 'A', slot),
  ];

  return MatchState(
    id: 'tutorial',
    mode: MatchMode.quick,
    seed: tutorialSeed,
    puzzle: puzzle,
    strength: OpponentStrength.easy,
    playerRack: playerRack,
    opponentRack: opponentRack,
    bag: bag,
    locked: {cellKey(puzzle.starters.first[0], puzzle.starters.first[1])},
    pending: {},
    playerScore: 0,
    opponentScore: 0,
    playerTurn: true,
    hintsLeft: GameConfig.startingHints,
    turnNumber: 1,
    finished: false,
    pack: null,
    level: null,
    dailyKey: null,
    consecutivePasses: 0,
  );
}

Puzzle _icelandicPuzzle() {
  // RÓS / ÓRÓ / SÓL, with matching down words.
  return _squarePuzzle(
    id: 'tutorial-is',
    language: 'is',
    rows: const ['RÓS', 'ÓRÓ', 'SÓL'],
    acrossClues: const ['Blóm', 'Óró', 'Sólskin'],
    downClues: const ['Blóm', 'Óró', 'Sólskin'],
    pictureIds: const [null, null, 'sun'],
  );
}

Puzzle _englishPuzzle() {
  // SUN / USE / NET, with matching down words.
  return _squarePuzzle(
    id: 'tutorial-en',
    language: 'en',
    rows: const ['SUN', 'USE', 'NET'],
    acrossClues: const ['Day star', 'Apply', 'Mesh'],
    downClues: const ['Day star', 'Apply', 'Mesh'],
    pictureIds: const ['sun', null, null],
  );
}

Puzzle _squarePuzzle({
  required String id,
  required String language,
  required List<String> rows,
  required List<String> acrossClues,
  required List<String> downClues,
  required List<String?> pictureIds,
}) {
  const cols = 4;
  const gridRows = 4;
  final cells = List<PuzzleCell>.filled(cols * gridRows, PuzzleCell.block());
  for (var i = 0; i < 3; i++) {
    cells[i + 1] = PuzzleCell.clue([
      ClueText(dir: ArrowDir.down, text: downClues[i], pictureId: pictureIds[i]),
    ]);
    cells[(i + 1) * cols] = PuzzleCell.clue([
      ClueText(dir: ArrowDir.right, text: acrossClues[i], pictureId: pictureIds[i]),
    ]);
  }
  final words = <WordSlot>[];
  for (var r = 0; r < 3; r++) {
    final acrossCells = <List<int>>[];
    for (var c = 0; c < 3; c++) {
      cells[(r + 1) * cols + (c + 1)] = PuzzleCell.letter(rows[r][c]);
      acrossCells.add([c + 1, r + 1]);
    }
    words.add(WordSlot(
      answer: rows[r],
      clue: acrossClues[r],
      dir: ArrowDir.right,
      cells: acrossCells,
      pictureId: pictureIds[r],
    ));
  }
  for (var c = 0; c < 3; c++) {
    final downCells = <List<int>>[];
    final letters = StringBuffer();
    for (var r = 0; r < 3; r++) {
      downCells.add([c + 1, r + 1]);
      letters.write(rows[r][c]);
    }
    words.add(WordSlot(
      answer: letters.toString(),
      clue: downClues[c],
      dir: ArrowDir.down,
      cells: downCells,
      pictureId: pictureIds[c],
    ));
  }
  return Puzzle(
    id: id,
    seed: tutorialSeed,
    language: language,
    cols: cols,
    rows: gridRows,
    cells: cells,
    words: words,
    starters: const [
      [1, 1],
    ],
  );
}
