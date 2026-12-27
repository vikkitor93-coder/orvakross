import '../core/game_config.dart';
import '../core/seeded_random.dart';
import 'puzzle.dart';
import 'word_bank.dart';

class _Slot {
  _Slot(this.dir, this.clueCol, this.clueRow, this.cells);
  final ArrowDir dir;
  final int clueCol;
  final int clueRow;
  final List<List<int>> cells;
}

class _PlacedWord {
  _PlacedWord(this.slot, this.entry, this.clue);
  final _Slot slot;
  final WordEntry entry;
  final String clue;
}

/// Builds an arrow-crossword from a seed. The same seed, size, block length
/// and word bank always produce the same puzzle.
///
/// The layout is a Scandinavian block grid: a clue border, then letter runs of
/// [block] separated by clue rows and columns. Every letter belongs to one
/// across word and one down word. Each letter block is filled as a word square.
class PuzzleGenerator {
  PuzzleGenerator(this.bank);

  final WordBank bank;

  Puzzle generate({
    required int seed,
    required int cols,
    required int rows,
    required int block,
    required int maxDifficulty,
    required double starterFraction,
    String? id,
  }) {
    Object? lastError;
    for (var attempt = 0; attempt < 40; attempt++) {
      final rng = SeededRandom(mixSeed([seed, attempt, cols, rows, block]));
      try {
        final puzzle = _tryGenerate(
          rng: rng,
          seed: seed,
          cols: cols,
          rows: rows,
          block: block,
          maxDifficulty: maxDifficulty,
          starterFraction: starterFraction,
          id: id ?? 'seed-$seed',
        );
        final problem = validatePuzzle(puzzle);
        if (problem == null) return puzzle;
        lastError = problem;
      } catch (e) {
        lastError = e;
      }
    }
    throw StateError('Could not generate puzzle for seed $seed: $lastError');
  }

  Puzzle _tryGenerate({
    required SeededRandom rng,
    required int seed,
    required int cols,
    required int rows,
    required int block,
    required int maxDifficulty,
    required double starterFraction,
    required String id,
  }) {
    final step = block + 1;
    bool fits(int size) =>
        size >= step && (size % step == 0 || size % step == 1);
    if (!fits(cols) || !fits(rows)) {
      throw StateError('grid $cols x $rows does not fit block $block');
    }

    final kind = List<CellKind>.filled(cols * rows, CellKind.letter);
    int at(int c, int r) => r * cols + c;
    kind[at(0, 0)] = CellKind.block;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (c == 0 && r == 0) continue;
        if (c == 0 || r == 0 || c % step == 0 || r % step == 0) {
          kind[at(c, r)] = CellKind.clue;
        }
      }
    }

    final slots = _slots(kind, cols, rows);
    if (slots.isEmpty) throw StateError('no slots');
    for (final slot in slots) {
      final len = slot.cells.length;
      if (len != block) throw StateError('slot length $len');
      if (bank.ofLength(len, maxDifficulty).length < 8) {
        throw StateError('too few words of length $len');
      }
    }

    final index = _SquareIndex(bank, block, maxDifficulty);
    final letters = List<String?>.filled(cols * rows, null);
    final placed = <_PlacedWord>[];

    final blockOrigins = <List<int>>[];
    for (var r = 1; r < rows; r += step) {
      for (var c = 1; c < cols; c += step) {
        if (c + block - 1 < cols && r + block - 1 < rows) {
          blockOrigins.add([c, r]);
        }
      }
    }
    if (blockOrigins.isEmpty) throw StateError('no letter blocks');

    final chosenSquares = _chooseSquares(
      index: index,
      rng: rng,
      count: blockOrigins.length,
      maxDifficulty: maxDifficulty,
    );
    if (chosenSquares == null) throw StateError('fill failed');

    for (var b = 0; b < blockOrigins.length; b++) {
      final origin = blockOrigins[b];
      final square = chosenSquares[b];
      final originCol = origin[0];
      final originRow = origin[1];
      for (var i = 0; i < block; i++) {
        for (var j = 0; j < block; j++) {
          letters[at(originCol + j, originRow + i)] = square.rows[i].word[j];
        }
      }
      for (var i = 0; i < block; i++) {
        final across = slots.firstWhere(
          (slot) =>
              slot.dir == ArrowDir.right &&
              slot.cells.first[0] == originCol &&
              slot.cells.first[1] == originRow + i,
        );
        final down = slots.firstWhere(
          (slot) =>
              slot.dir == ArrowDir.down &&
              slot.cells.first[0] == originCol + i &&
              slot.cells.first[1] == originRow,
        );
        placed.add(_PlacedWord(across, square.rows[i], _clueFor(square.rows[i], rng)));
        placed.add(_PlacedWord(down, square.cols[i], _clueFor(square.cols[i], rng)));
      }
    }

    if (placed.length != slots.length) {
      throw StateError('placed ${placed.length} of ${slots.length} slots');
    }

    final cells = <PuzzleCell>[];
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final k = kind[at(c, r)];
        if (k == CellKind.letter) {
          cells.add(PuzzleCell.letter(letters[at(c, r)]!));
        } else if (k == CellKind.block) {
          cells.add(PuzzleCell.block());
        } else {
          final clues = <ClueText>[];
          for (final item in placed) {
            if (item.slot.clueCol == c && item.slot.clueRow == r) {
              final usePicture =
                  item.entry.pictureId != null && rng.nextInt(3) == 0;
              clues.add(ClueText(
                dir: item.slot.dir,
                text: item.clue,
                pictureId: usePicture ? item.entry.pictureId : null,
              ));
            }
          }
          if (clues.isEmpty) {
            cells.add(PuzzleCell.block());
          } else {
            cells.add(PuzzleCell.clue(clues));
          }
        }
      }
    }

    final words = <WordSlot>[
      for (final item in placed)
        WordSlot(
          answer: item.entry.word,
          clue: item.clue,
          dir: item.slot.dir,
          cells: item.slot.cells,
          pictureId: item.entry.pictureId,
        ),
    ];

    final letterPositions = <List<int>>[];
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (cells[at(c, r)].kind == CellKind.letter) letterPositions.add([c, r]);
      }
    }
    rng.shuffle(letterPositions);
    final maxStart = letterPositions.length - GameConfig.rackSize;
    final starterCount = (letterPositions.length * starterFraction)
        .round()
        .clamp(2, maxStart < 2 ? 2 : maxStart);
    final starters =
        letterPositions.take(starterCount).map((e) => [e[0], e[1]]).toList();

    return Puzzle(
      id: id,
      seed: seed,
      language: bank.language,
      cols: cols,
      rows: rows,
      cells: cells,
      words: words,
      starters: starters,
      layout: 'wordSquare',
      difficulty: maxDifficulty <= 2
          ? 'easy'
          : maxDifficulty <= 3
              ? 'medium'
              : maxDifficulty <= 4
                  ? 'hard'
                  : 'expert',
    );
  }

  List<_Square>? _chooseSquares({
    required _SquareIndex index,
    required SeededRandom rng,
    required int count,
    required int maxDifficulty,
  }) {
    final chosen = <_Square>[];
    final used = <String>{};

    if (index.length == 3) {
      final catalog = index.squares ??= _enumerateSquares(index);
      final order = [...catalog];
      rng.shuffle(order);
      if (maxDifficulty <= 3) {
        order.sort((a, b) => _squareTier(a).compareTo(_squareTier(b)));
      }
      bool search(int depth) {
        if (depth >= count) return true;
        for (final square in order) {
          if (_squareWords(square).any(used.contains)) continue;
          chosen.add(square);
          used.addAll(_squareWords(square));
          if (search(depth + 1)) return true;
          chosen.removeLast();
          used.removeAll(_squareWords(square));
        }
        return false;
      }

      if (!search(0)) return null;
      return chosen;
    }

    for (var i = 0; i < count; i++) {
      final square = _fillSquare(index, rng, used, maxDifficulty);
      if (square == null) return null;
      chosen.add(square);
      used.addAll(_squareWords(square));
    }
    return chosen;
  }

  _Square? _fillSquare(
    _SquareIndex index,
    SeededRandom rng,
    Set<String> used,
    int maxDifficulty,
  ) {
    final n = index.length;
    final rows = List<WordEntry?>.filled(n, null);
    var nodes = 0;

    List<WordEntry> rowCandidates(int row) {
      final out = <WordEntry>[];
      for (final entry in index.entries) {
        if (used.contains(entry.word)) continue;
        var ok = true;
        for (var col = 0; col < n; col++) {
          final prefix = StringBuffer();
          for (var r = 0; r < row; r++) {
            prefix.write(rows[r]!.word[col]);
          }
          prefix.write(entry.word[col]);
          if (!index.prefixes.contains(prefix.toString())) {
            ok = false;
            break;
          }
        }
        if (ok) out.add(entry);
      }
      rng.shuffle(out);
      return out;
    }

    bool fill(int row) {
      if (row >= n) {
        final cols = <WordEntry>[];
        final local = {...used, for (final entry in rows) entry!.word};
        for (var col = 0; col < n; col++) {
          final word = String.fromCharCodes([
            for (var r = 0; r < n; r++) rows[r]!.word.codeUnitAt(col),
          ]);
          final entry = index.byWord[word];
          if (entry == null || local.contains(word)) return false;
          local.add(word);
          cols.add(entry);
        }
        return true;
      }
      if (nodes++ > 80000) return false;
      for (final entry in rowCandidates(row)) {
        rows[row] = entry;
        if (fill(row + 1)) return true;
        rows[row] = null;
        if (nodes > 80000) return false;
      }
      return false;
    }

    if (!fill(0)) return null;

    final colEntries = <WordEntry>[];
    for (var col = 0; col < n; col++) {
      final word = String.fromCharCodes([
        for (var r = 0; r < n; r++) rows[r]!.word.codeUnitAt(col),
      ]);
      colEntries.add(index.byWord[word]!);
    }
    return _Square(
      rows: [for (final entry in rows) entry!],
      cols: colEntries,
    );
  }

  List<_Square> _enumerateSquares(_SquareIndex index) {
    final n = index.length;
    final rows = List<WordEntry?>.filled(n, null);
    final found = <_Square>[];
    final seen = <String>{};

    bool prefixOk(int row, WordEntry entry) {
      for (var col = 0; col < n; col++) {
        final prefix = StringBuffer();
        for (var r = 0; r < row; r++) {
          prefix.write(rows[r]!.word[col]);
        }
        prefix.write(entry.word[col]);
        if (!index.prefixes.contains(prefix.toString())) return false;
      }
      return true;
    }

    void rec(int row) {
      if (row >= n) {
        final cols = <WordEntry>[];
        final words = <String>{for (final entry in rows) entry!.word};
        for (var col = 0; col < n; col++) {
          final word = String.fromCharCodes([
            for (var r = 0; r < n; r++) rows[r]!.word.codeUnitAt(col),
          ]);
          final entry = index.byWord[word];
          if (entry == null || words.contains(word)) return;
          words.add(word);
          cols.add(entry);
        }
        final key = (words.toList()..sort()).join(',');
        if (seen.add(key)) {
          found.add(_Square(
            rows: [for (final entry in rows) entry!],
            cols: cols,
          ));
        }
        return;
      }
      for (final entry in index.entries) {
        if (rows.take(row).any((chosen) => chosen!.word == entry.word)) {
          continue;
        }
        if (!prefixOk(row, entry)) continue;
        rows[row] = entry;
        rec(row + 1);
        rows[row] = null;
      }
    }

    rec(0);
    return found;
  }

  List<_Slot> _slots(List<CellKind> kind, int cols, int rows) {
    int at(int c, int r) => r * cols + c;
    final slots = <_Slot>[];
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (kind[at(c, r)] != CellKind.clue) continue;
        if (c + 1 < cols && kind[at(c + 1, r)] == CellKind.letter) {
          final cells = <List<int>>[];
          var x = c + 1;
          while (x < cols && kind[at(x, r)] == CellKind.letter) {
            cells.add([x, r]);
            x++;
          }
          slots.add(_Slot(ArrowDir.right, c, r, cells));
        }
        if (r + 1 < rows && kind[at(c, r + 1)] == CellKind.letter) {
          final cells = <List<int>>[];
          var y = r + 1;
          while (y < rows && kind[at(c, y)] == CellKind.letter) {
            cells.add([c, y]);
            y++;
          }
          slots.add(_Slot(ArrowDir.down, c, r, cells));
        }
      }
    }
    return slots;
  }
}

class _Square {
  _Square({required this.rows, required this.cols});
  final List<WordEntry> rows;
  final List<WordEntry> cols;
}

Set<String> _squareWords(_Square square) => {
      for (final entry in square.rows) entry.word,
      for (final entry in square.cols) entry.word,
    };

int _squareTier(_Square square) {
  var total = 0;
  var count = 0;
  for (final entry in [...square.rows, ...square.cols]) {
    total += entry.difficulty;
    count++;
  }
  return count == 0 ? 0 : total;
}

class _SquareIndex {
  _SquareIndex(WordBank bank, this.length, int maxDifficulty) {
    entries = bank.ofLength(length, maxDifficulty);
    for (final entry in entries) {
      byWord[entry.word] = entry;
      for (var i = 1; i <= entry.word.length; i++) {
        final prefix = entry.word.substring(0, i);
        prefixes.add(prefix);
        byPrefix.putIfAbsent(prefix, () => <WordEntry>[]).add(entry);
      }
    }
  }

  final int length;
  late final List<WordEntry> entries;
  final Map<String, WordEntry> byWord = {};
  final Set<String> prefixes = {};
  final Map<String, List<WordEntry>> byPrefix = {};
  List<_Square>? squares;
}

String _clueFor(WordEntry entry, SeededRandom rng) {
  if (entry.clues.isEmpty) {
    throw StateError('word ${entry.word} has no usable clue');
  }
  return entry.clues[rng.nextInt(entry.clues.length)];
}

Puzzle generateDaily(WordBank bank, DateTime date) {
  return PuzzleGenerator(bank).generate(
    seed: GameConfig.dailySeed(date),
    cols: playCols,
    rows: playRows,
    block: playBlock,
    maxDifficulty: 3,
    starterFraction: 0.2,
    id: 'daily-${GameConfig.dailySeed(date)}',
  );
}

Puzzle generateCampaign(WordBank bank, int pack, int level) {
  final spec = packSpec(pack);
  return PuzzleGenerator(bank).generate(
    seed: GameConfig.campaignSeed(pack, level),
    cols: spec.cols,
    rows: spec.rows,
    block: spec.block,
    maxDifficulty: spec.maxDifficulty,
    starterFraction: spec.starterFraction,
    id: 'campaign-$pack-$level',
  );
}

Puzzle generateQuick(WordBank bank, int seed) {
  return PuzzleGenerator(bank).generate(
    seed: seed,
    cols: playCols,
    rows: playRows,
    block: playBlock,
    maxDifficulty: 3,
    starterFraction: 0.2,
    id: 'quick-$seed',
  );
}
