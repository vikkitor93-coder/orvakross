enum CellKind { letter, clue, block }

enum ArrowDir { right, down }

class ClueText {
  const ClueText({
    required this.dir,
    required this.text,
    this.pictureId,
  });

  final ArrowDir dir;
  final String text;
  final String? pictureId;

  Map<String, Object?> toJson() => {
        'dir': dir == ArrowDir.right ? 'right' : 'down',
        'text': text,
        if (pictureId != null) 'pictureId': pictureId,
      };

  static ClueText fromJson(Map<String, Object?> json) => ClueText(
        dir: json['dir'] == 'down' ? ArrowDir.down : ArrowDir.right,
        text: json['text'] as String? ?? '',
        pictureId: json['pictureId'] as String?,
      );
}

class PuzzleCell {
  PuzzleCell.letter(this.solution)
      : kind = CellKind.letter,
        clues = const [];

  PuzzleCell.clue(this.clues)
      : kind = CellKind.clue,
        solution = null;

  PuzzleCell.block()
      : kind = CellKind.block,
        solution = null,
        clues = const [];

  final CellKind kind;
  final String? solution;
  final List<ClueText> clues;

  Map<String, Object?> toJson() => {
        'kind': kind.name,
        if (solution != null) 'solution': solution,
        if (clues.isNotEmpty) 'clues': clues.map((c) => c.toJson()).toList(),
      };

  static PuzzleCell fromJson(Map<String, Object?> json) {
    final kind = json['kind'] as String? ?? 'block';
    if (kind == 'letter') {
      return PuzzleCell.letter(json['solution'] as String? ?? '');
    }
    if (kind == 'clue') {
      final raw = (json['clues'] as List?) ?? const [];
      return PuzzleCell.clue(
        raw
            .whereType<Map>()
            .map((e) => ClueText.fromJson(Map<String, Object?>.from(e)))
            .toList(),
      );
    }
    return PuzzleCell.block();
  }
}

class WordSlot {
  WordSlot({
    required this.answer,
    required this.clue,
    required this.dir,
    required this.cells,
    this.pictureId,
  });

  final String answer;
  final String clue;
  final ArrowDir dir;
  final List<List<int>> cells; // [col, row]
  final String? pictureId;

  Map<String, Object?> toJson() => {
        'answer': answer,
        'clue': clue,
        'dir': dir == ArrowDir.right ? 'right' : 'down',
        'cells': cells,
        if (pictureId != null) 'pictureId': pictureId,
      };

  static WordSlot fromJson(Map<String, Object?> json) => WordSlot(
        answer: json['answer'] as String? ?? '',
        clue: json['clue'] as String? ?? '',
        dir: json['dir'] == 'down' ? ArrowDir.down : ArrowDir.right,
        cells: ((json['cells'] as List?) ?? const [])
            .map((e) => (e as List).map((n) => n as int).toList())
            .toList(),
        pictureId: json['pictureId'] as String?,
      );
}

class Puzzle {
  Puzzle({
    required this.id,
    required this.seed,
    required this.language,
    required this.cols,
    required this.rows,
    required this.cells,
    required this.words,
    required this.starters,
  });

  final String id;
  final int seed;
  final String language;
  final int cols;
  final int rows;

  /// Row-major, length cols * rows.
  final List<PuzzleCell> cells;
  final List<WordSlot> words;

  /// Letter cells revealed at the start, as [col, row].
  final List<List<int>> starters;

  PuzzleCell cellAt(int col, int row) => cells[row * cols + col];

  bool inBounds(int col, int row) =>
      col >= 0 && row >= 0 && col < cols && row < rows;

  Iterable<List<int>> get letterCells sync* {
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (cellAt(c, r).kind == CellKind.letter) yield [c, r];
      }
    }
  }

  Map<String, Object?> toJson() => {
        'format': 'orvakross-puzzle',
        'version': 1,
        'id': id,
        'seed': seed,
        'language': language,
        'cols': cols,
        'rows': rows,
        'cells': cells.map((c) => c.toJson()).toList(),
        'words': words.map((w) => w.toJson()).toList(),
        'starters': starters,
      };

  static Puzzle fromJson(Map<String, Object?> json) {
    final cols = json['cols'] as int;
    final rows = json['rows'] as int;
    final rawCells = (json['cells'] as List).cast<dynamic>();
    if (rawCells.length != cols * rows) {
      throw FormatException('Puzzle cell count does not match the grid');
    }
    return Puzzle(
      id: json['id'] as String? ?? 'puzzle',
      seed: json['seed'] as int? ?? 0,
      language: json['language'] as String? ?? 'is',
      cols: cols,
      rows: rows,
      cells: rawCells
          .map((e) => PuzzleCell.fromJson(Map<String, Object?>.from(e as Map)))
          .toList(),
      words: ((json['words'] as List?) ?? const [])
          .map((e) => WordSlot.fromJson(Map<String, Object?>.from(e as Map)))
          .toList(),
      starters: ((json['starters'] as List?) ?? const [])
          .map((e) => (e as List).map((n) => n as int).toList())
          .toList(),
    );
  }
}

/// Returns a problem description, or null when the puzzle is consistent.
String? validatePuzzle(Puzzle puzzle) {
  if (puzzle.cells.length != puzzle.cols * puzzle.rows) {
    return 'cell count';
  }
  for (final word in puzzle.words) {
    if (word.cells.length != word.answer.length) {
      return 'word length ${word.answer}';
    }
    for (var i = 0; i < word.cells.length; i++) {
      final c = word.cells[i][0];
      final r = word.cells[i][1];
      if (!puzzle.inBounds(c, r)) return 'word out of bounds';
      final cell = puzzle.cellAt(c, r);
      if (cell.kind != CellKind.letter) return 'word crosses a non-letter';
      if (cell.solution != word.answer[i]) {
        return 'letter mismatch in ${word.answer}';
      }
    }
  }
  for (final pos in puzzle.letterCells) {
    final cell = puzzle.cellAt(pos[0], pos[1]);
    if (cell.solution == null || cell.solution!.isEmpty) {
      return 'empty letter cell';
    }
    final owners = puzzle.words.where(
      (w) => w.cells.any((p) => p[0] == pos[0] && p[1] == pos[1]),
    );
    if (owners.isEmpty) return 'letter cell belongs to no word';
  }
  return null;
}
