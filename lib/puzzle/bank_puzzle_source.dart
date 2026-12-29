import '../core/game_config.dart';
import '../core/seeded_random.dart';
import 'arrow_generator.dart';
import 'classic_generator.dart';
import 'difficulty.dart';
import 'generator.dart';
import 'layout.dart';
import 'puzzle.dart';
import 'puzzle_source.dart';
import 'word_bank.dart';

/// Real [PuzzleSource] backed by the shipped word banks and generators.
class BankPuzzleSource implements PuzzleSource {
  BankPuzzleSource(this.banks);

  final Map<String, WordBank> banks;

  WordBank bankFor(String language) {
    final bank = banks[language == 'en' ? 'en' : 'is'];
    if (bank == null) {
      throw StateError('Word bank for $language is not loaded');
    }
    return bank;
  }

  @override
  Puzzle generate({
    required int seed,
    required String language,
    required String difficulty,
    String layout = 'random',
  }) {
    if (!isPuzzleLanguage(language)) {
      throw ArgumentError.value(language, 'language', 'must be is or en');
    }
    if (!isPuzzleDifficulty(difficulty)) {
      throw ArgumentError.value(
        difficulty,
        'difficulty',
        'must be easy, medium, hard or expert',
      );
    }
    final size = boardSizeFor(layout, seed, parseDifficulty(difficulty));
    return ClassicCrosswordGenerator(bankFor(language)).generate(
      seed: seed,
      cols: size.$1,
      rows: size.$2,
      difficulty: parseDifficulty(difficulty),
    );
  }
}

/// Board size for a layout id, a `WxH` size, or a random pick.
(int, int) boardSizeFor(String layout, int seed, PlayDifficulty difficulty) {
  final parsed = parseBoardSize(layout);
  if (parsed != null) return parsed;
  if (layout == 'random' || layout.isEmpty) {
    return defaultBoardSize(difficulty);
  }
  final old = parseLayout(layout);
  return switch (old) {
    PuzzleLayout.wordSquare => (8, 8),
    PuzzleLayout.small7 => (8, 8),
    PuzzleLayout.medium9 => (9, 9),
    PuzzleLayout.tall => (10, 12),
    PuzzleLayout.large12 => (12, 12),
    PuzzleLayout.silhouette => (9, 11),
  };
}

Puzzle generateLaidOut({
  required WordBank bank,
  required int seed,
  required PuzzleLayout layout,
  required PlayDifficulty difficulty,
  String? id,
}) {
  final size = boardSizeFor(layout.id, seed, difficulty);
  return ClassicCrosswordGenerator(bank).generate(
    seed: seed,
    cols: size.$1,
    rows: size.$2,
    difficulty: difficulty,
    id: id,
  );
}

Puzzle generateLaidOutLegacy({
  required WordBank bank,
  required int seed,
  required PuzzleLayout layout,
  required PlayDifficulty difficulty,
  String? id,
}) {
  if (layout == PuzzleLayout.wordSquare) {
    final block = difficulty == PlayDifficulty.expert ||
            difficulty == PlayDifficulty.hard
        ? 4
        : 3;
    final cols = block == 4 ? 11 : 8;
    final rows = block == 4 ? 11 : 12;
    // 3-letter squares need at least tier 3 in both banks.
    final tier = difficulty.maxTier < 3 ? 3 : difficulty.maxTier;
    final puzzle = PuzzleGenerator(bank).generate(
      seed: seed,
      cols: cols,
      rows: rows,
      block: block,
      maxDifficulty: tier,
      starterFraction: difficulty.starterFraction,
      id: id ?? 'seed-$seed',
    );
    return Puzzle(
      id: puzzle.id,
      seed: puzzle.seed,
      language: puzzle.language,
      cols: puzzle.cols,
      rows: puzzle.rows,
      cells: puzzle.cells,
      words: puzzle.words,
      starters: puzzle.starters,
      layout: layout.id,
      difficulty: difficulty.id,
    );
  }
  if (layout == PuzzleLayout.silhouette) {
    return _silhouette(bank, seed, difficulty, id);
  }
  return ArrowCrosswordGenerator(bank).generate(
    seed: seed,
    layout: layout,
    difficulty: difficulty,
    id: id,
  );
}

Puzzle _silhouette(
  WordBank bank,
  int seed,
  PlayDifficulty difficulty,
  String? id,
) {
  final base = ArrowCrosswordGenerator(bank).generate(
    seed: seed,
    layout: PuzzleLayout.medium9,
    difficulty: difficulty,
    id: id ?? 'seed-$seed',
  );
  final cols = base.cols;
  final rows = base.rows;
  final cells = [...base.cells];
  for (var r = 0; r < rows; r++) {
    for (var c = 0; c < cols; c++) {
      if (!layoutMask(PuzzleLayout.silhouette, c, r)) {
        cells[r * cols + c] = PuzzleCell.block();
      }
    }
  }

  bool letter(int c, int r) =>
      c >= 0 &&
      r >= 0 &&
      c < cols &&
      r < rows &&
      cells[r * cols + c].kind == CellKind.letter;

  final words = <WordSlot>[];
  for (final word in base.words) {
    final kept = word.cells
        .where((cell) => letter(cell[0], cell[1]))
        .toList();
    if (kept.length != word.cells.length || kept.length < 3) continue;
    words.add(word);
  }

  final covered = <String>{
    for (final word in words)
      for (final cell in word.cells) '${cell[0]},${cell[1]}',
  };
  for (var r = 0; r < rows; r++) {
    for (var c = 0; c < cols; c++) {
      if (cells[r * cols + c].kind == CellKind.letter &&
          !covered.contains('$c,$r')) {
        cells[r * cols + c] = PuzzleCell.block();
      }
    }
  }

  // Drop clue cells that no longer start a kept word.
  for (var r = 0; r < rows; r++) {
    for (var c = 0; c < cols; c++) {
      final cell = cells[r * cols + c];
      if (cell.kind != CellKind.clue) continue;
      final clues = cell.clues.where((clue) {
        return words.any((word) => word.clue == clue.text && word.dir == clue.dir);
      }).toList();
      cells[r * cols + c] =
          clues.isEmpty ? PuzzleCell.block() : PuzzleCell.clue(clues);
    }
  }

  final starters = base.starters
      .where((pos) => cells[pos[1] * cols + pos[0]].kind == CellKind.letter)
      .toList();
  final puzzle = Puzzle(
    id: id ?? 'seed-$seed',
    seed: seed,
    language: bank.language,
    cols: cols,
    rows: rows,
    cells: cells,
    words: words,
    starters: starters.length >= 2 ? starters : [
      for (var r = 0; r < rows; r++)
        for (var c = 0; c < cols; c++)
          if (cells[r * cols + c].kind == CellKind.letter) [c, r],
    ].take(2).toList(),
    layout: PuzzleLayout.silhouette.id,
    difficulty: difficulty.id,
  );
  final bent = addBentArrows(puzzle, SeededRandom(mixSeed([seed, 77])));
  final problem = validatePuzzle(bent);
  if (problem != null || bent.words.length < 4) {
    throw StateError('silhouette failed: $problem');
  }
  return bent;
}

Puzzle generateDailyBoard(WordBank bank, DateTime date) {
  final seed = GameConfig.dailySeed(date);
  return generateLaidOut(
    bank: bank,
    seed: seed,
    layout: dailyLayoutFor(seed),
    difficulty: dailyDifficultyFor(date),
    id: 'daily-$seed',
  );
}
