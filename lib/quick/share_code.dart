import '../core/game_config.dart';
import '../core/seeded_random.dart';
import 'puzzle_source.dart';

/// Crockford Base32 without I, L, O, U so a code is easy to read aloud.
const String _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

class ShareCode {
  const ShareCode({
    required this.seed,
    required this.language,
    required this.difficulty,
  });

  final int seed;
  final String language;
  final String difficulty;

  OpponentStrength get strength => switch (difficulty) {
        'easy' => OpponentStrength.easy,
        'hard' => OpponentStrength.hard,
        _ => OpponentStrength.medium,
      };

  /// Short text a player can copy, for example `IS-M-500010-K3`.
  String encode() {
    final lang = language == 'en' ? 'EN' : 'IS';
    final diff = switch (difficulty) {
      'easy' => 'E',
      'hard' => 'H',
      _ => 'M',
    };
    return '$lang-$diff-$seed-${checksumToken(language, difficulty, seed)}';
  }

  static ShareCode? tryParse(String raw) {
    final normalized = normalizeShareCode(raw);
    if (normalized.isEmpty) return null;
    final parts = normalized.split('-');
    if (parts.length != 4) return null;
    final language = switch (parts[0]) {
      'IS' => 'is',
      'EN' => 'en',
      _ => null,
    };
    final difficulty = switch (parts[1]) {
      'E' => 'easy',
      'M' => 'medium',
      'H' => 'hard',
      _ => null,
    };
    if (language == null || difficulty == null) return null;
    final seed = int.tryParse(parts[2]);
    if (seed == null || seed < 0) return null;
    final expected = checksumToken(language, difficulty, seed);
    if (parts[3] != expected) return null;
    return ShareCode(seed: seed, language: language, difficulty: difficulty);
  }
}

String normalizeShareCode(String raw) {
  final upper = raw.trim().toUpperCase().replaceAll(RegExp(r'[\s_]+'), '-');
  final collapsed = upper.replaceAll(RegExp(r'-+'), '-');
  return collapsed.replaceAll(RegExp(r'^-|-$'), '');
}

/// Two-character checksum over language, difficulty and seed.
String checksumToken(String language, String difficulty, int seed) {
  if (!isPuzzleLanguage(language) || !isPuzzleDifficulty(difficulty)) {
    throw ArgumentError('checksum needs a known language and difficulty');
  }
  final mixed = mixSeed([
    language == 'en' ? 2 : 1,
    puzzleDifficulties.indexOf(difficulty) + 1,
    seed,
    0x51A7E,
  ]);
  final hi = (mixed >> 5) & 31;
  final lo = mixed & 31;
  return '${_alphabet[hi]}${_alphabet[lo]}';
}

ShareCode shareCodeFor({
  required int seed,
  required String language,
  required OpponentStrength strength,
}) {
  return ShareCode(
    seed: seed,
    language: language == 'en' ? 'en' : 'is',
    difficulty: strength.name,
  );
}
