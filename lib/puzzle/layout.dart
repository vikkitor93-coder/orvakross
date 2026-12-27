/// Board shapes the generator can build. [wordSquare] keeps the original
/// packed 3x3/4x4 Scandinavian squares. The others are freeform arrow boards.
enum PuzzleLayout {
  wordSquare,
  small7,
  medium9,
  tall,
  large12,
  silhouette,
}

extension PuzzleLayoutInfo on PuzzleLayout {
  String get id => name;

  /// Short token used in share codes.
  String get code => switch (this) {
        PuzzleLayout.wordSquare => 'SQ',
        PuzzleLayout.small7 => 'S7',
        PuzzleLayout.medium9 => 'M9',
        PuzzleLayout.tall => 'TL',
        PuzzleLayout.large12 => 'L12',
        PuzzleLayout.silhouette => 'IR',
      };

  int get cols => switch (this) {
        PuzzleLayout.wordSquare => 8,
        PuzzleLayout.small7 => 8,
        PuzzleLayout.medium9 => 9,
        PuzzleLayout.tall => 10,
        PuzzleLayout.large12 => 12,
        PuzzleLayout.silhouette => 9,
      };

  int get rows => switch (this) {
        PuzzleLayout.wordSquare => 12,
        PuzzleLayout.small7 => 8,
        PuzzleLayout.medium9 => 9,
        PuzzleLayout.tall => 12,
        PuzzleLayout.large12 => 12,
        PuzzleLayout.silhouette => 9,
      };

  bool get irregular => this == PuzzleLayout.silhouette;
}

const List<PuzzleLayout> playLayouts = PuzzleLayout.values;

PuzzleLayout parseLayout(String? raw) {
  if (raw == null || raw.isEmpty || raw == 'random') {
    return PuzzleLayout.medium9;
  }
  for (final layout in PuzzleLayout.values) {
    if (layout.name == raw || layout.code == raw.toUpperCase()) return layout;
  }
  return PuzzleLayout.medium9;
}

PuzzleLayout? layoutFromCode(String code) {
  final upper = code.toUpperCase();
  for (final layout in PuzzleLayout.values) {
    if (layout.code == upper || layout.name.toUpperCase() == upper) {
      return layout;
    }
  }
  return null;
}

bool isPlayLayout(String value) =>
    value == 'random' ||
    PuzzleLayout.values.any((l) => l.name == value || l.code == value.toUpperCase());

/// Daily layout rotates with the date seed so each day has a fixed shape.
PuzzleLayout dailyLayoutFor(int dateSeed) {
  return playLayouts[dateSeed.abs() % playLayouts.length];
}

/// True when [col],[row] is inside the silhouette for [layout].
bool layoutMask(PuzzleLayout layout, int col, int row) {
  if (col < 0 || row < 0 || col >= layout.cols || row >= layout.rows) {
    return false;
  }
  if (!layout.irregular) return true;
  // Cut the four corners of the 9x9 board so the outline is irregular.
  final edge = (col == 0 || col == layout.cols - 1) &&
      (row == 0 || row == layout.rows - 1);
  final nearCorner = (col <= 1 || col >= layout.cols - 2) &&
      (row <= 1 || row >= layout.rows - 2);
  if (edge) return false;
  if (nearCorner && (col == 0 || row == 0 || col == layout.cols - 1 || row == layout.rows - 1)) {
    return false;
  }
  return true;
}
