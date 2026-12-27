/// All tunable game numbers live here. Change a value once; every rule reads it.
library;

class GameConfig {
  GameConfig._();

  static const String appName = 'Örvakross';
  static const String appVersion = '0.2.0';
  static const int buildNumber = 4;

  /// Save format written by this build. Older versions are migrated on import.
  static const int saveFormatVersion = 1;

  static const int rackSize = 5;
  static const int startingHints = 3;

  /// Points for each correctly placed letter, counted when the turn is submitted.
  static const int pointsPerLetter = 1;

  /// Completing a word adds this many points per letter in that word.
  static const int wordBonusPerLetter = 1;

  /// Extra points when the player places every tile from a full rack in one turn.
  static const int fullRackBonus = 3;

  /// A wrong letter is never accepted. There is no penalty; the tile returns.
  static const bool rejectWrongLetters = true;

  static const int campaignPacks = 10;
  static const int levelsPerPack = 10;

  /// Daily puzzle seed is the calendar date as YYYYMMDD, for example 20261227.
  static int dailySeed(DateTime date) =>
      date.year * 10000 + date.month * 100 + date.day;

  /// Campaign seed. Pack and level are 1-based.
  static int campaignSeed(int pack, int level) => mixCampaign(pack, level);

  static int mixCampaign(int pack, int level) {
    // Stable, documented formula. Do not change without a save migration note.
    return 100000 + pack * 1000 + level * 17 + pack * level;
  }

  /// Quick match seed from the match counter, so the seed can be shown and replayed.
  static int quickMatchSeed(int matchCounter, int strengthIndex) =>
      500000 + matchCounter * 10 + strengthIndex;
}

enum OpponentStrength { easy, medium, hard, expert }

extension OpponentStrengthLabel on OpponentStrength {
  int get indexValue => OpponentStrength.values.indexOf(this);
}

class PackSpec {
  const PackSpec({
    required this.pack,
    required this.cols,
    required this.rows,
    required this.block,
    required this.maxDifficulty,
    required this.starterFraction,
    required this.layout,
    required this.difficulty,
  });

  final int pack;
  final int cols;
  final int rows;

  /// Letter-run length used by the word-square generator.
  final int block;
  final int maxDifficulty;
  final double starterFraction;
  final String layout;
  final String difficulty;
}

/// Campaign grows harder: mixed layouts, higher word tiers, fewer starters.
/// Packs 1-2 are easy, 3-4 medium, 5-7 hard, 8-10 expert.
const List<PackSpec> campaignPacks = [
  PackSpec(pack: 1, cols: 8, rows: 8, block: 3, maxDifficulty: 4, starterFraction: 0.28, layout: 'small7', difficulty: 'easy'),
  PackSpec(pack: 2, cols: 8, rows: 12, block: 3, maxDifficulty: 4, starterFraction: 0.24, layout: 'wordSquare', difficulty: 'easy'),
  PackSpec(pack: 3, cols: 9, rows: 9, block: 3, maxDifficulty: 4, starterFraction: 0.22, layout: 'medium9', difficulty: 'medium'),
  PackSpec(pack: 4, cols: 9, rows: 9, block: 3, maxDifficulty: 4, starterFraction: 0.20, layout: 'silhouette', difficulty: 'medium'),
  PackSpec(pack: 5, cols: 10, rows: 12, block: 3, maxDifficulty: 4, starterFraction: 0.18, layout: 'tall', difficulty: 'hard'),
  PackSpec(pack: 6, cols: 8, rows: 12, block: 3, maxDifficulty: 4, starterFraction: 0.16, layout: 'wordSquare', difficulty: 'hard'),
  PackSpec(pack: 7, cols: 12, rows: 12, block: 3, maxDifficulty: 4, starterFraction: 0.14, layout: 'large12', difficulty: 'hard'),
  PackSpec(pack: 8, cols: 10, rows: 12, block: 3, maxDifficulty: 5, starterFraction: 0.13, layout: 'tall', difficulty: 'expert'),
  PackSpec(pack: 9, cols: 11, rows: 11, block: 4, maxDifficulty: 5, starterFraction: 0.12, layout: 'wordSquare', difficulty: 'expert'),
  PackSpec(pack: 10, cols: 12, rows: 12, block: 3, maxDifficulty: 5, starterFraction: 0.10, layout: 'large12', difficulty: 'expert'),
];

PackSpec packSpec(int pack) => campaignPacks[pack - 1];

/// Daily and quick matches use the early campaign board.
const int playCols = 8;
const int playRows = 12;
const int playBlock = 3;
