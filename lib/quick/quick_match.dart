import '../core/game_config.dart';
import '../game/match.dart';
import 'puzzle_source.dart';
import 'share_code.dart';
/// Quick matches receive a [PuzzleSource] from [AppState]. Tests may pass
/// [TestPuzzleSource]; real play uses the word-bank generator.


MatchState startQuickMatch({
  required PuzzleSource source,
  required String id,
  required int seed,
  required String language,
  required OpponentStrength strength,
  String layout = 'random',
}) {
  final puzzle = source.generate(
    seed: seed,
    language: language,
    difficulty: strength.name,
    layout: layout,
  );
  return MatchState.start(
    id: id,
    mode: MatchMode.quick,
    seed: seed,
    puzzle: puzzle,
    strength: strength,
  );
}

MatchState startMatchFromShareCode({
  required PuzzleSource source,
  required ShareCode code,
  String? id,
}) {
  return startQuickMatch(
    source: source,
    id: id ?? 'quick-code-${code.seed}-${code.language}-${code.difficulty}',
    seed: code.seed,
    language: code.language,
    strength: code.strength,
    layout: code.layout,
  );
}

ShareCode codeForMatch(MatchState match) {
  return shareCodeFor(
    seed: match.seed,
    language: match.puzzle.language,
    strength: match.strength,
    layout: match.puzzle.layout,
  );
}
