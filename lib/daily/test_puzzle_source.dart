import '../core/seeded_random.dart';
import '../puzzle/puzzle.dart';
import 'puzzle_source.dart';
import 'test_word_list.dart';

/// Tiny offline generator behind [PuzzleSource]. Same seed, language and
/// difficulty always rebuild the same 4×4 arrow crossword.
class TestPuzzleSource implements PuzzleSource {
  const TestPuzzleSource();

  static const int cols = 4;
  static const int rows = 4;

  @override
  Puzzle generate({
    required int seed,
    required String language,
    required String difficulty,
    String layout = 'random',
  }) {
    final lang = language == 'en' ? 'en' : 'is';
    final maxDifficulty = switch (difficulty) {
      'easy' => 1,
      'hard' => 3,
      'expert' => 3,
      _ => 2,
    };
    final words = testWordsFor(lang)
        .where((w) => w.word.length == 3 && w.difficulty <= maxDifficulty)
        .toList();
    if (words.length < 8) {
      throw StateError('Test word list for $lang is too small');
    }
    final byWord = {for (final w in words) w.word: w};
    final prefixes = _prefixes(words);

    Object? lastError;
    for (var attempt = 0; attempt < 80; attempt++) {
      final rng = SeededRandom(mixSeed([seed, attempt, lang == 'en' ? 2 : 1, maxDifficulty]));
      try {
        final filled = _fill(words, byWord, prefixes, rng);
        return _buildPuzzle(
          seed: seed,
          language: lang,
          difficulty: maxDifficulty,
          across: filled,
          byWord: byWord,
          rng: rng,
        );
      } catch (e) {
        lastError = e;
      }
    }
    throw StateError('Could not build test puzzle for seed $seed: $lastError');
  }

  List<TestWord> _fill(
    List<TestWord> words,
    Map<String, TestWord> byWord,
    Set<String> prefixes,
    SeededRandom rng,
  ) {
    final across = <TestWord>[];
    final used = <String>{};

    bool downPrefixesOk() {
      for (var col = 0; col < 3; col++) {
        final prefix = StringBuffer();
        for (final word in across) {
          prefix.write(word.word[col]);
        }
        if (across.length < 3) {
          if (!prefixes.contains(prefix.toString())) return false;
        } else if (!byWord.containsKey(prefix.toString())) {
          return false;
        }
      }
      return true;
    }

    bool search() {
      if (across.length == 3) return downPrefixesOk();
      final options = [...words]..removeWhere((w) => used.contains(w.word));
      rng.shuffle(options);
      for (final word in options) {
        across.add(word);
        used.add(word.word);
        if (downPrefixesOk() && search()) return true;
        used.remove(word.word);
        across.removeLast();
      }
      return false;
    }

    if (!search()) throw StateError('fill failed');
    return List<TestWord>.from(across);
  }

  Puzzle _buildPuzzle({
    required int seed,
    required String language,
    required int difficulty,
    required List<TestWord> across,
    required Map<String, TestWord> byWord,
    required SeededRandom rng,
  }) {
    final letters = List<String>.filled(cols * rows, '');
    int at(int c, int r) => r * cols + c;
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        letters[at(c + 1, r + 1)] = across[r].word[c];
      }
    }

    final down = <TestWord>[];
    for (var c = 0; c < 3; c++) {
      final word = '${letters[at(c + 1, 1)]}${letters[at(c + 1, 2)]}${letters[at(c + 1, 3)]}';
      down.add(byWord[word]!);
    }

    final cells = <PuzzleCell>[];
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (c == 0 && r == 0) {
          cells.add(PuzzleCell.block());
        } else if (r == 0) {
          cells.add(PuzzleCell.clue([
            ClueText(dir: ArrowDir.down, text: down[c - 1].clue),
          ]));
        } else if (c == 0) {
          cells.add(PuzzleCell.clue([
            ClueText(dir: ArrowDir.right, text: across[r - 1].clue),
          ]));
        } else {
          cells.add(PuzzleCell.letter(letters[at(c, r)]));
        }
      }
    }

    final wordSlots = <WordSlot>[
      for (var r = 0; r < 3; r++)
        WordSlot(
          answer: across[r].word,
          clue: across[r].clue,
          dir: ArrowDir.right,
          cells: [
            [1, r + 1],
            [2, r + 1],
            [3, r + 1],
          ],
        ),
      for (var c = 0; c < 3; c++)
        WordSlot(
          answer: down[c].word,
          clue: down[c].clue,
          dir: ArrowDir.down,
          cells: [
            [c + 1, 1],
            [c + 1, 2],
            [c + 1, 3],
          ],
        ),
    ];

    final letterPositions = <List<int>>[
      for (var r = 1; r <= 3; r++)
        for (var c = 1; c <= 3; c++) [c, r],
    ];
    rng.shuffle(letterPositions);
    final starterCount = switch (difficulty) {
      1 => 3,
      3 => 1,
      _ => 2,
    };
    final starters = letterPositions.take(starterCount).map((e) => [e[0], e[1]]).toList();

    final puzzle = Puzzle(
      id: 'daily-$seed',
      seed: seed,
      language: language,
      cols: cols,
      rows: rows,
      cells: cells,
      words: wordSlots,
      starters: starters,
    );
    final problem = validatePuzzle(puzzle);
    if (problem != null) throw StateError(problem);
    return puzzle;
  }

  Set<String> _prefixes(List<TestWord> words) {
    final out = <String>{};
    for (final word in words) {
      out.add(word.word.substring(0, 1));
      out.add(word.word.substring(0, 2));
      out.add(word.word);
    }
    return out;
  }
}
