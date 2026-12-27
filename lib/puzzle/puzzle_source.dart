import 'layout.dart';
import 'puzzle.dart';

/// Builds one puzzle from a seed. Daily play, quick match and share codes
/// all talk to this interface. The same seed, language, difficulty and
/// layout always rebuild the same board.
abstract class PuzzleSource {
  Puzzle generate({
    required int seed,
    required String language,
    required String difficulty,
    String layout = 'random',
  });
}

/// Difficulty names used by share codes and [PuzzleSource.generate].
const List<String> puzzleDifficulties = ['easy', 'medium', 'hard', 'expert'];

/// Puzzle languages used by share codes and [PuzzleSource.generate].
const List<String> puzzleLanguages = ['is', 'en'];

bool isPuzzleLanguage(String language) => puzzleLanguages.contains(language);

bool isPuzzleDifficulty(String difficulty) =>
    puzzleDifficulties.contains(difficulty);

String resolveLayoutId(String layout, int seed) {
  if (layout != 'random' && isPlayLayout(layout) && layout != 'random') {
    return parseLayout(layout).id;
  }
  return playLayouts[seed.abs() % playLayouts.length].id;
}
