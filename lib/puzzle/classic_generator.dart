import '../core/game_config.dart';
import '../core/seeded_random.dart';
import 'difficulty.dart';
import 'puzzle.dart';
import 'word_bank.dart';

/// Smallest board the new-game screen offers. A 3×3 board holds one
/// 3-letter answer. The banks have no shorter words.
const int minBoardSide = 3;

/// Largest side the generator fills. Banks stop at 8-letter words, so a
/// longer line is split by clue cells. 15 keeps every block inside that limit.
const int maxBoardSide = 15;

class _Block {
  _Block(this.col, this.row, this.width, this.height);
  final int col;
  final int row;
  final int width;
  final int height;
}

class _PlacedWord {
  _PlacedWord(this.answer, this.clue, this.dir, this.clueCol, this.clueRow, this.cells, this.pictureId);
  final String answer;
  final String clue;
  final ArrowDir dir;
  final int clueCol;
  final int clueRow;
  final List<List<int>> cells;
  final String? pictureId;
}

/// Full rectangular arrow crossword: clue cells on the top row, the left
/// column and on the lines between answer blocks. Every white cell belongs
/// to a word. The same seed and settings always rebuild the same board.
class ClassicCrosswordGenerator {
  ClassicCrosswordGenerator(this.bank);

  final WordBank bank;
  static final Map<String, _Index> _indexes = {};

  Puzzle generate({
    required int seed,
    required int cols,
    required int rows,
    required PlayDifficulty difficulty,
    String? id,
  }) {
    if (cols < minBoardSide ||
        rows < minBoardSide ||
        cols > maxBoardSide ||
        rows > maxBoardSide) {
      throw ArgumentError('board $cols x $rows is outside $minBoardSide-$maxBoardSide');
    }
    Object? lastError;
    // Stay on the easier tiers when they can fill the board.
    final caps = difficulty == PlayDifficulty.expert ? <int>[5] : <int>[4, 5];
    for (final cap in caps) {
    for (var attempt = 0; attempt < 8; attempt++) {
      final rng = SeededRandom(mixSeed([
        seed,
        attempt,
        cols,
        rows,
        difficulty.index,
        bank.language == 'en' ? 2 : 1,
      ]));
      try {
        final puzzle = _tryGenerate(
          rng: rng,
          seed: seed,
          cols: cols,
          rows: rows,
          difficulty: difficulty,
          tierCap: cap,
          id: id ?? 'seed-$seed',
        );
        final problem = validatePuzzle(puzzle) ?? _coverageProblem(puzzle);
        if (problem == null) return puzzle;
        lastError = problem;
      } catch (e) {
        lastError = e;
      }
    }
    }
    throw StateError('Could not generate $cols x $rows seed $seed: $lastError');
  }

  Puzzle _tryGenerate({
    required SeededRandom rng,
    required int seed,
    required int cols,
    required int rows,
    required PlayDifficulty difficulty,
    required int tierCap,
    required String id,
  }) {
    final index = _index(difficulty, tierCap);
    final letters = List<String?>.filled(cols * rows, null);
    final placed = <_PlacedWord>[];
    final blocks = (cols == 3 || rows == 3)
        ? _tinyBlocks(cols, rows, rng)
        : _blocks(cols, rows, difficulty, rng);

    for (final block in blocks) {
      final filled = _fillBlock(block, index, rng);
      if (filled == null) throw StateError('block fill failed');
      for (var r = 0; r < block.height; r++) {
        for (var c = 0; c < block.width; c++) {
          letters[(block.row + r) * cols + (block.col + c)] = filled[r][c];
        }
      }
      placed.addAll(_wordsForBlock(block, filled, cols, rows, rng, index));
    }
    if (placed.isEmpty) throw StateError('too few slots');

    int at(int c, int r) => r * cols + c;
    final cells = <PuzzleCell>[];
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final letter = letters[at(c, r)];
        if (letter != null) {
          cells.add(PuzzleCell.letter(letter));
        } else {
          final clues = <ClueText>[
            for (final word in placed)
              if (word.clueCol == c && word.clueRow == r)
                ClueText(
                  dir: word.dir,
                  text: word.clue,
                  pictureId: word.pictureId != null && rng.nextInt(5) == 0
                      ? word.pictureId
                      : null,
                ),
          ];
          cells.add(PuzzleCell.clue(clues));
        }
      }
    }

    final words = <WordSlot>[
      for (final word in placed)
        WordSlot(
          answer: word.answer,
          clue: word.clue,
          dir: word.dir,
          cells: word.cells,
          pictureId: word.pictureId,
        ),
    ];

    final letterPositions = <List<int>>[
      for (var r = 0; r < rows; r++)
        for (var c = 0; c < cols; c++)
          if (cells[at(c, r)].kind == CellKind.letter) [c, r],
    ];
    if (letterPositions.isEmpty) throw StateError('too few letters');
    rng.shuffle(letterPositions);
    final reserve = letterPositions.length > GameConfig.rackSize
        ? GameConfig.rackSize
        : 1;
    final maxStart = letterPositions.length - reserve;
    final starterCount = letterPositions.length <= 3
        ? 0
        : (letterPositions.length * difficulty.starterFraction)
            .round()
            .clamp(1, maxStart < 1 ? 1 : maxStart);

    return Puzzle(
      id: id,
      seed: seed,
      language: bank.language,
      cols: cols,
      rows: rows,
      cells: cells,
      words: words,
      starters: letterPositions.take(starterCount).map((e) => [e[0], e[1]]).toList(),
      layout: '${cols}x$rows',
      difficulty: difficulty.id,
    );
  }

  /// Letter spans between clue lines. Each span is 3..max letters.
  List<_Block> _blocks(int cols, int rows, PlayDifficulty difficulty, SeededRandom rng) {
    // Keep blocks at 5 letters or less. Longer rectangles are slow to fill
    // and 6-letter squares are not reliable in these banks.
    final maxLen = 5;
    final colCuts = _bands(cols, maxLen, rng);
    final rowCuts = _bands(rows, maxLen, rng);
    // A 6×6 letter square did not fill from these banks. Split the taller side.
    final splitRows = colCuts.length == 1 &&
        rowCuts.length == 1 &&
        colCuts.first >= 6 &&
        rowCuts.first >= 6;
    final heights = splitRows ? <int>[3, rowCuts.first - 4] : rowCuts;
    if (splitRows && heights.last < 2) throw StateError('cannot split tall side');
    final blocks = <_Block>[];
    var row = 1;
    for (final height in heights) {
      var col = 1;
      for (final width in colCuts) {
        blocks.add(_Block(col, row, width, height));
        col += width + 1;
      }
      row += height + 1;
    }
    return blocks;
  }

  /// Letter bands after the opening clue line.
  List<int> _bands(int side, int maxLen, SeededRandom rng) {
    if (side == 7) return const [6];
    return _cuts(side - 1, maxLen, rng);
  }

  /// Width or height 3 cannot keep a clue border and a 3-letter word on the
  /// short side. Full 3-letter answers sit between clue rows or columns.
  List<_Block> _tinyBlocks(int cols, int rows, SeededRandom rng) {
    if (cols == 3 && rows == 3) {
      final row = 1 + rng.nextInt(2);
      return [_Block(0, row, 3, 1)];
    }
    if (cols == 3) {
      return [
        for (var r = 1; r < rows; r += 2) _Block(0, r, 3, 1),
      ];
    }
    return [
      for (var c = 1; c < cols; c += 2) _Block(c, 0, 1, 3),
    ];
  }

  /// Split [span] cells into letter runs of 3..[maxLen], with one clue cell
  /// between runs. [span] is the board side minus the opening clue line.
  List<int> _cuts(int span, int maxLen, SeededRandom rng) {
    final parts = _partition(span, maxLen, rng);
    if (parts == null || parts.isEmpty) throw StateError('cannot split $span');
    return parts;
  }

  List<int>? _partition(int span, int maxLen, SeededRandom rng) {
    if (span < 3) return null;
    final options = <List<int>>[];
    if (span <= maxLen) options.add([span]);
    final hi = maxLen < span - 4 ? maxLen : span - 4;
    for (var take = 3; take <= hi; take++) {
      final rest = _partition(span - take - 1, maxLen, rng);
      if (rest != null) options.add([take, ...rest]);
    }
    if (options.isEmpty) return null;
    // Prefer shorter runs. They fill faster and still cross.
    final short = options.where((part) => part.every((n) => n <= 5)).toList();
    final pool = short.isNotEmpty ? short : options;
    return pool[rng.nextInt(pool.length)];
  }

  List<List<String>>? _fillBlock(_Block block, _Index index, SeededRandom rng) {
    if (block.height == 1) {
      final words = index.ofLength(block.width);
      if (words.isEmpty) return null;
      final word = words[rng.nextInt(words.length)].word;
      return [word.split('')];
    }
    if (block.width == 1) {
      final words = index.ofLength(block.height);
      if (words.isEmpty) return null;
      final word = words[rng.nextInt(words.length)].word;
      return [
        for (final ch in word.split('')) [ch],
      ];
    }

    // A band of height 2 is covered by across words only.
    if (block.height == 2) {
      final grid = <List<String>>[];
      final used = <String>{};
      for (var r = 0; r < 2; r++) {
        final words = index.ofLength(block.width);
        if (words.isEmpty) return null;
        WordEntry? pick;
        for (var n = 0; n < 40; n++) {
          final entry = words[rng.nextInt(words.length)];
          if (used.add(entry.word)) {
            pick = entry;
            break;
          }
        }
        if (pick == null) return null;
        grid.add(pick.word.split(''));
      }
      return grid;
    }
    if (block.width == 2) {
      final columns = <String>[];
      final used = <String>{};
      for (var c = 0; c < 2; c++) {
        final words = index.ofLength(block.height);
        if (words.isEmpty) return null;
        WordEntry? pick;
        for (var n = 0; n < 40; n++) {
          final entry = words[rng.nextInt(words.length)];
          if (used.add(entry.word)) {
            pick = entry;
            break;
          }
        }
        if (pick == null) return null;
        columns.add(pick.word);
      }
      return [
        for (var r = 0; r < block.height; r++)
          [for (final word in columns) word[r]],
      ];
    }

    final grid = List.generate(block.height, (_) => List<String?>.filled(block.width, null));
    final used = <String>{};
    var nodes = 0;
    var fallbackStart = false;

    bool search(int row) {
      if (row == block.height) {
        final columns = <String>{};
        for (var c = 0; c < block.width; c++) {
          final word = StringBuffer();
          for (var r = 0; r < block.height; r++) {
            word.write(grid[r][c]);
          }
          final text = word.toString();
          if (!columns.add(text) || !index.contains(text)) {
            return false;
          }
        }
        return true;
      }
      if (nodes++ > (fallbackStart ? 50000 : 2500)) return false;
      final prefixes = <String>[
        for (var c = 0; c < block.width; c++)
          [for (var r = 0; r < row; r++) grid[r][c]!].join(),
      ];
      final options = index.rowCandidates(block.width, block.height, prefixes);
      if (options.isEmpty) return false;
      // Stay near the front of the preferred list so a square is found quickly.
      // The seed still changes which opening word is tried first.
      final window = options.length < 48 ? options.length : 48;
      final start = fallbackStart || window <= 1 ? 0 : rng.nextInt(window);
      for (var n = 0; n < options.length; n++) {
        final entry = options[(start + n) % options.length];
        if (used.contains(entry.word)) continue;
        var ok = true;
        for (var c = 0; c < block.width; c++) {
          if (!index.hasPrefix(block.height, prefixes[c] + entry.word[c])) {
            ok = false;
            break;
          }
        }
        if (!ok) continue;
        for (var c = 0; c < block.width; c++) {
          grid[row][c] = entry.word[c];
        }
        used.add(entry.word);
        if (search(row + 1)) return true;
        used.remove(entry.word);
        for (var c = 0; c < block.width; c++) {
          grid[row][c] = null;
        }
        if (nodes > (fallbackStart ? 50000 : 2500)) return false;
      }
      return false;
    }

    if (!search(0)) {
      // A seed can start deep in the word list and miss a square. Retry from
      // the front of the bank so the board still fills, then keep the seed
      // only when that first search already succeeded.
      for (var r = 0; r < block.height; r++) {
        for (var c = 0; c < block.width; c++) {
          grid[r][c] = null;
        }
      }
      used.clear();
      nodes = 0;
      fallbackStart = true;
      index.bankOrder = true;
      final filled = search(0);
      index.bankOrder = false;
      if (!filled) return null;
    }
    return [
      for (final row in grid) [for (final ch in row) ch!],
    ];
  }

  List<_PlacedWord> _wordsForBlock(
    _Block block,
    List<List<String>> filled,
    int cols,
    int rows,
    SeededRandom rng,
    _Index index,
  ) {
    final words = <_PlacedWord>[];
    if (block.height == 1 || block.height == 2) {
      for (var r = 0; r < block.height; r++) {
        final answer = filled[r].join();
        final entry = index.lookup(answer)!;
        final clueCol = block.col == 0 ? 0 : block.col - 1;
        final clueRow = block.col == 0 ? block.row + r - 1 : block.row + r;
        final dir = block.col == 0 ? ArrowDir.downRight : ArrowDir.right;
        words.add(_PlacedWord(
          answer,
          _clueFor(entry, rng),
          dir,
          clueCol,
          clueRow,
          [for (var c = 0; c < block.width; c++) [block.col + c, block.row + r]],
          entry.pictureId,
        ));
      }
      return words;
    }
    if (block.width == 2) {
      for (var c = 0; c < 2; c++) {
        final answer = [for (var r = 0; r < block.height; r++) filled[r][c]].join();
        final entry = index.lookup(answer)!;
        final clueCol = block.row == 0 ? block.col + c - 1 : block.col + c;
        final clueRow = block.row == 0 ? 0 : block.row - 1;
        final dir = block.row == 0 ? ArrowDir.rightDown : ArrowDir.down;
        words.add(_PlacedWord(
          answer,
          _clueFor(entry, rng),
          dir,
          clueCol,
          clueRow,
          [for (var r = 0; r < block.height; r++) [block.col + c, block.row + r]],
          entry.pictureId,
        ));
      }
      return words;
    }
    if (block.height == 1) {
      final answer = filled[0].join();
      final entry = index.lookup(answer)!;
      final clueCol = block.col == 0 ? 0 : block.col - 1;
      final clueRow = block.col == 0 ? block.row - 1 : block.row;
      final dir = block.col == 0 ? ArrowDir.downRight : ArrowDir.right;
      words.add(_PlacedWord(
        answer,
        _clueFor(entry, rng),
        dir,
        clueCol,
        clueRow,
        [for (var c = 0; c < block.width; c++) [block.col + c, block.row]],
        entry.pictureId,
      ));
      return words;
    }
    if (block.width == 1) {
      final answer = [for (final row in filled) row[0]].join();
      final entry = index.lookup(answer)!;
      final clueCol = block.row == 0 ? block.col - 1 : block.col;
      final clueRow = block.row == 0 ? 0 : block.row - 1;
      final dir = block.row == 0 ? ArrowDir.rightDown : ArrowDir.down;
      words.add(_PlacedWord(
        answer,
        _clueFor(entry, rng),
        dir,
        clueCol,
        clueRow,
        [for (var r = 0; r < block.height; r++) [block.col, block.row + r]],
        entry.pictureId,
      ));
      return words;
    }

    for (var r = 0; r < block.height; r++) {
      final answer = filled[r].join();
      final entry = index.lookup(answer)!;
      final bend = r == 0 && rng.nextInt(4) == 0 && block.row > 0;
      words.add(_PlacedWord(
        answer,
        _clueFor(entry, rng),
        bend ? ArrowDir.downRight : ArrowDir.right,
        bend ? block.col : block.col - 1,
        bend ? block.row + r - 1 : block.row + r,
        [for (var c = 0; c < block.width; c++) [block.col + c, block.row + r]],
        entry.pictureId,
      ));
    }
    for (var c = 0; c < block.width; c++) {
      final answer = [for (var r = 0; r < block.height; r++) filled[r][c]].join();
      final entry = index.lookup(answer)!;
      final bend = c == 0 && rng.nextInt(4) == 0 && block.col > 0;
      words.add(_PlacedWord(
        answer,
        _clueFor(entry, rng),
        bend ? ArrowDir.rightDown : ArrowDir.down,
        bend ? block.col + c - 1 : block.col + c,
        bend ? block.row : block.row - 1,
        [for (var r = 0; r < block.height; r++) [block.col + c, block.row + r]],
        entry.pictureId,
      ));
    }
    return words;
  }

  _Index _index(PlayDifficulty difficulty, int tierCap) {
    final key = '${bank.language}:${difficulty.id}:$tierCap';
    return _indexes.putIfAbsent(key, () => _Index(bank, difficulty, tierCap));
  }
}

class _Index {
  _Index(WordBank bank, PlayDifficulty difficulty, this.tierCap) {
    _build(bank, difficulty);
  }

  final int tierCap;

  void _build(WordBank bank, PlayDifficulty difficulty) {
    // Preferred-tier words come first. The cap widens only when that list
    // cannot fill the board.
    final preferred = difficulty.maxTier < tierCap ? difficulty.maxTier : tierCap;
    for (var len = 3; len <= 8; len++) {
      final easy = bank.ofLength(len, preferred);
      final seen = {for (final entry in easy) entry.word};
      final list = [
        ...easy,
        for (final entry in bank.ofLength(len, tierCap))
          if (seen.add(entry.word)) entry,
      ];
      _byLen[len] = list;
      _bankLen[len] = bank.ofLength(len, tierCap);
      _words[len] = {for (final entry in list) entry.word};
      for (final entry in list) {
        _lookup[entry.word] = entry;
        for (var n = 1; n <= entry.word.length; n++) {
          final key = '$len:${entry.word.substring(0, n)}';
          _prefixes[key] = true;
          _prefixWords.putIfAbsent(key, () => <WordEntry>[]).add(entry);
        }
      }
    }
  }

  final Map<int, List<WordEntry>> _byLen = {};
  final Map<int, List<WordEntry>> _bankLen = {};
  bool bankOrder = false;
  final Map<int, Set<String>> _words = {};
  final Map<String, WordEntry> _lookup = {};
  final Map<String, bool> _prefixes = {};
  final Map<String, List<WordEntry>> _prefixWords = {};

  List<WordEntry> ofLength(int length) =>
      (bankOrder ? _bankLen[length] : _byLen[length]) ?? const [];
  bool contains(String word) => _words[word.length]?.contains(word) ?? false;
  WordEntry? lookup(String word) => _lookup[word];
  bool hasPrefix(int length, String prefix) => _prefixes.containsKey('$length:$prefix');

  /// Words that can still finish every column after [prefixes] letters.
  List<WordEntry> rowCandidates(int width, int height, List<String> prefixes) {
    if (prefixes.every((p) => p.isEmpty)) return ofLength(width);
    for (final prefix in prefixes) {
      // Next letter is unknown, so use the current column prefix list only
      // when it is already as long as a finished word. Otherwise scan.
      if (prefix.length >= height) continue;
      final list = _prefixWords['$height:$prefix'];
      if (list == null) return const [];
    }
    final allowed = <Set<String>>[];
    for (final prefix in prefixes) {
      final letters = <String>{};
      final list = _prefixWords['$height:$prefix'] ?? const <WordEntry>[];
      for (final entry in list) {
        if (entry.word.length > prefix.length) {
          letters.add(entry.word[prefix.length]);
        }
      }
      if (letters.isEmpty) return const [];
      allowed.add(letters);
    }
    return [
      for (final entry in ofLength(width))
        if ([
          for (var c = 0; c < width; c++) allowed[c].contains(entry.word[c]),
        ].every((ok) => ok))
          entry,
    ];
  }
}

String _clueFor(WordEntry entry, SeededRandom rng) {
  if (entry.clues.isEmpty) {
    throw StateError('word ${entry.word} has no usable clue');
  }
  return entry.clues[rng.nextInt(entry.clues.length)];
}

String? _coverageProblem(Puzzle puzzle) {
  for (var r = 0; r < puzzle.rows; r++) {
    for (var c = 0; c < puzzle.cols; c++) {
      if (puzzle.cellAt(c, r).kind == CellKind.block) {
        return 'gap at $c,$r';
      }
    }
  }
  for (final pos in puzzle.letterCells) {
    final owners = puzzle.words.where(
      (w) => w.cells.any((c) => c[0] == pos[0] && c[1] == pos[1]),
    );
    if (owners.isEmpty) return 'uncovered ${pos[0]},${pos[1]}';
  }
  return null;
}

/// Board size for a difficulty when the player does not pick one.
(int, int) defaultBoardSize(PlayDifficulty difficulty) => switch (difficulty) {
      PlayDifficulty.easy => (9, 9),
      PlayDifficulty.medium => (9, 11),
      PlayDifficulty.hard => (11, 13),
      PlayDifficulty.expert => (12, 14),
    };

/// Daily boards rotate through a few reference sizes.
String dailyBoardLayout(int dateSeed) {
  const sizes = ['8x8', '9x9', '9x11', '10x12', '12x12'];
  return sizes[dateSeed.abs() % sizes.length];
}

(int, int)? parseBoardSize(String? raw) {
  if (raw == null) return null;
  final match = RegExp(r'^(\d+)x(\d+)$').firstMatch(raw);
  if (match == null) return null;
  final cols = int.parse(match.group(1)!);
  final rows = int.parse(match.group(2)!);
  if (cols < minBoardSide || rows < minBoardSide) return null;
  if (cols > maxBoardSide || rows > maxBoardSide) return null;
  return (cols, rows);
}
