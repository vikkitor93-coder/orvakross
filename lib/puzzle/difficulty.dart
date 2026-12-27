/// Puzzle and duel difficulty. Easy uses common short words. Expert uses
/// rarer words, larger boards, fewer hints, and the strongest computer.
enum PlayDifficulty { easy, medium, hard, expert }

extension PlayDifficultyInfo on PlayDifficulty {
  String get id => name;

  /// Highest clue-bank tier allowed on this difficulty. Tiers run 1-5.
  int get maxTier => switch (this) {
        PlayDifficulty.easy => 2,
        PlayDifficulty.medium => 3,
        PlayDifficulty.hard => 4,
        PlayDifficulty.expert => 5,
      };

  int get minWordLength => switch (this) {
        PlayDifficulty.easy => 3,
        PlayDifficulty.medium => 3,
        PlayDifficulty.hard => 3,
        PlayDifficulty.expert => 4,
      };

  int get maxWordLength => switch (this) {
        PlayDifficulty.easy => 5,
        PlayDifficulty.medium => 6,
        PlayDifficulty.hard => 7,
        PlayDifficulty.expert => 8,
      };

  int get hints => switch (this) {
        PlayDifficulty.easy => 5,
        PlayDifficulty.medium => 3,
        PlayDifficulty.hard => 2,
        PlayDifficulty.expert => 1,
      };

  double get starterFraction => switch (this) {
        PlayDifficulty.easy => 0.28,
        PlayDifficulty.medium => 0.20,
        PlayDifficulty.hard => 0.14,
        PlayDifficulty.expert => 0.10,
      };
}

PlayDifficulty parseDifficulty(String? raw) {
  return PlayDifficulty.values.firstWhere(
    (d) => d.name == raw,
    orElse: () => PlayDifficulty.medium,
  );
}

bool isPlayDifficulty(String value) =>
    PlayDifficulty.values.any((d) => d.name == value);

/// Daily difficulty by weekday. Monday is 1. Early week is easier.
PlayDifficulty dailyDifficultyFor(DateTime date) {
  return switch (date.weekday) {
    DateTime.monday || DateTime.tuesday => PlayDifficulty.easy,
    DateTime.wednesday || DateTime.thursday => PlayDifficulty.medium,
    DateTime.friday || DateTime.saturday => PlayDifficulty.hard,
    _ => PlayDifficulty.expert,
  };
}
