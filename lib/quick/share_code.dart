import '../core/game_config.dart';
import '../core/seeded_random.dart';
import '../puzzle/bank_puzzle_source.dart';
import '../puzzle/classic_generator.dart';
import '../puzzle/difficulty.dart';
import '../puzzle/layout.dart';
import 'puzzle_source.dart';

/// Crockford Base32 without I, L, O, U so a code is easy to read aloud.
const String _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

/// Share-code format version. Version 3 stores width and height.
const int shareCodeVersion = 3;

class ShareCode {
  const ShareCode({
    required this.seed,
    required this.language,
    required this.difficulty,
    this.layout = '9x9',
  });

  final int seed;
  final String language;
  final String difficulty;
  final String layout;

  OpponentStrength get strength => switch (difficulty) {
        'easy' => OpponentStrength.easy,
        'hard' => OpponentStrength.hard,
        'expert' => OpponentStrength.expert,
        _ => OpponentStrength.medium,
      };

  /// Version 3 codes look like `3-IS-M-9X11-500010-K3`.
  /// Version 1 and 2 codes still parse.
  String encode() {
    final lang = language == 'en' ? 'EN' : 'IS';
    final diff = switch (difficulty) {
      'easy' => 'E',
      'hard' => 'H',
      'expert' => 'X',
      _ => 'M',
    };
    final size = boardSizeFor(layout, seed, parseDifficulty(difficulty));
    final sizeCode = '${size.$1}X${size.$2}';
    return '$shareCodeVersion-$lang-$diff-$sizeCode-$seed-${checksumV3(language, difficulty, seed, size.$1, size.$2)}';
  }

  static ShareCode? tryParse(String raw) {
    final normalized = normalizeShareCode(raw);
    if (normalized.isEmpty) return null;
    final parts = normalized.split('-');
    if (parts.length == 4) return _parseV1(parts);
    if (parts.length == 6 && parts[0] == '2') return _parseV2(parts);
    if (parts.length == 6 && parts[0] == '3') return _parseV3(parts);
    return null;
  }

  static ShareCode? _parseV1(List<String> parts) {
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
    return ShareCode(
      seed: seed,
      language: language,
      difficulty: difficulty,
      layout: '9x9',
    );
  }

  static ShareCode? _parseV2(List<String> parts) {
    final language = switch (parts[1]) {
      'IS' => 'is',
      'EN' => 'en',
      _ => null,
    };
    final difficulty = switch (parts[2]) {
      'E' => 'easy',
      'M' => 'medium',
      'H' => 'hard',
      'X' => 'expert',
      _ => null,
    };
    final layout = layoutFromCode(parts[3]);
    if (language == null || difficulty == null || layout == null) return null;
    final seed = int.tryParse(parts[4]);
    if (seed == null || seed < 0) return null;
    final expected = checksumToken(
      language,
      difficulty,
      seed,
      layout: layout.code,
    );
    if (parts[5] != expected) return null;
    return ShareCode(
      seed: seed,
      language: language,
      difficulty: difficulty,
      layout: layout.id,
    );
  }

  static ShareCode? _parseV3(List<String> parts) {
    final language = switch (parts[1]) {
      'IS' => 'is',
      'EN' => 'en',
      _ => null,
    };
    final difficulty = switch (parts[2]) {
      'E' => 'easy',
      'M' => 'medium',
      'H' => 'hard',
      'X' => 'expert',
      _ => null,
    };
    final size = parseBoardSize(parts[3].toLowerCase());
    if (language == null || difficulty == null || size == null) return null;
    final seed = int.tryParse(parts[4]);
    if (seed == null || seed < 0) return null;
    final expected = checksumV3(language, difficulty, seed, size.$1, size.$2);
    if (parts[5] != expected) return null;
    return ShareCode(
      seed: seed,
      language: language,
      difficulty: difficulty,
      layout: '${size.$1}x${size.$2}',
    );
  }
}

String checksumV3(String language, String difficulty, int seed, int cols, int rows) {
  final mixed = mixSeed([
    language == 'en' ? 2 : 1,
    puzzleDifficulties.indexOf(difficulty) + 1,
    seed,
    cols,
    rows,
    3,
    0x51A7E,
  ]);
  final hi = (mixed >> 5) & 31;
  final lo = mixed & 31;
  return '${_alphabet[hi]}${_alphabet[lo]}';
}

String normalizeShareCode(String raw) {
  final upper = raw.trim().toUpperCase().replaceAll(RegExp(r'[\s_]+'), '-');
  final collapsed = upper.replaceAll(RegExp(r'-+'), '-');
  return collapsed.replaceAll(RegExp(r'^-|-$'), '');
}

/// Two-character checksum. Version 1 covers language, difficulty and seed.
/// Version 2 also covers the layout code.
String checksumToken(
  String language,
  String difficulty,
  int seed, {
  String? layout,
}) {
  if (!isPuzzleLanguage(language) || !isPuzzleDifficulty(difficulty)) {
    throw ArgumentError('checksum needs a known language and difficulty');
  }
  final mixed = mixSeed([
    language == 'en' ? 2 : 1,
    puzzleDifficulties.indexOf(difficulty) + 1,
    seed,
    0x51A7E,
    if (layout != null) parseLayout(layout).index + 1,
    if (layout != null) shareCodeVersion,
  ]);
  final hi = (mixed >> 5) & 31;
  final lo = mixed & 31;
  return '${_alphabet[hi]}${_alphabet[lo]}';
}

ShareCode shareCodeFor({
  required int seed,
  required String language,
  required OpponentStrength strength,
  String layout = '9x9',
}) {
  return ShareCode(
    seed: seed,
    language: language == 'en' ? 'en' : 'is',
    difficulty: strength.name,
    layout: layout,
  );
}
