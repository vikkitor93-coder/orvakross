import '../puzzle/puzzle.dart';

/// Builds one puzzle from a seed. Daily play talks only to this interface so
/// the real word list and grid generator can replace the test source later.
abstract class PuzzleSource {
  Puzzle generate({
    required int seed,
    required String language,
    required int difficulty,
  });
}
