import '../core/game_config.dart';
import '../game/match.dart';
import 'puzzle_source.dart';
import 'share_code.dart';
import 'test_puzzle_source.dart';

/// Default source until the real word data and generator replace it.
const PuzzleSource defaultPuzzleSource = TestPuzzleSource();

MatchState startQuickMatch({
  required PuzzleSource source,
  required String id,
  required int seed,
  required String language,
  required OpponentStrength strength,
}) {
  final puzzle = source.generate(seed, language, strength.name);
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
  );
}

ShareCode codeForMatch(MatchState match) {
  return shareCodeFor(
    seed: match.seed,
    language: match.puzzle.language,
    strength: match.strength,
  );
}
