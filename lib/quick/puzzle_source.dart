import '../puzzle/puzzle.dart';

/// Builds a puzzle from a seed. The same seed, language and difficulty
/// always produce the same board, so a share code can rebuild it.
///
/// The real word lists and grid generator can replace [TestPuzzleSource]
/// later without changing quick-match or share-code callers.
abstract class PuzzleSource {
  Puzzle generate(int seed, String language, String difficulty);
}

/// Difficulty names used by share codes and [PuzzleSource.generate].
const List<String> puzzleDifficulties = ['easy', 'medium', 'hard'];

/// Puzzle languages used by share codes and [PuzzleSource.generate].
const List<String> puzzleLanguages = ['is', 'en'];

bool isPuzzleLanguage(String language) => puzzleLanguages.contains(language);

bool isPuzzleDifficulty(String difficulty) =>
    puzzleDifficulties.contains(difficulty);
