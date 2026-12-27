import '../core/game_config.dart';
import 'arrow_generator.dart';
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
    final resolved = layout == 'random' || layout.isEmpty
        ? playLayouts[seed.abs() % playLayouts.length]
        : parseLayout(layout);
    return generateLaidOut(
      bank: bankFor(language),
      seed: seed,
      layout: resolved,
      difficulty: parseDifficulty(difficulty),
    );
  }
}

Puzzle generateLaidOut({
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
    final puzzle = PuzzleGenerator(bank).generate(
      seed: seed,
      cols: cols,
      rows: rows,
      block: block,
      maxDifficulty: difficulty.maxTier,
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
  return ArrowCrosswordGenerator(bank).generate(
    seed: seed,
    layout: layout,
    difficulty: difficulty,
    id: id,
  );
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
