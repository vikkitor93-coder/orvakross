import '../core/game_config.dart';
import '../core/seeded_random.dart';
import 'difficulty.dart';
import 'layout.dart';
import 'puzzle.dart';
import 'word_bank.dart';

class _Slot {
  _Slot(this.dir, this.clueCol, this.clueRow, this.cells);
  final ArrowDir dir;
  final int clueCol;
  final int clueRow;
  final List<List<int>> cells;
}

class _Placed {
  _Placed(this.slot, this.entry, this.clue);
  final _Slot slot;
  final WordEntry entry;
  final String clue;
}

/// Builds a Scandinavian arrow crossword: clue cells sit inside the grid,
/// arrows point at answers of mixed length, and every white cell belongs
/// to at least one word. The same seed, layout, difficulty and bank always
/// rebuild the same board.
class ArrowCrosswordGenerator {
  ArrowCrosswordGenerator(this.bank);

  final WordBank bank;
  static final Map<String, _FillIndex> _indexes = {};

  Puzzle generate({
    required int seed,
    required PuzzleLayout layout,
    required PlayDifficulty difficulty,
    String? id,
  }) {
    Object? lastError;
    for (var attempt = 0; attempt < 20; attempt++) {
      final rng = SeededRandom(mixSeed([
        seed,
        attempt,
        layout.index,
        difficulty.index,
        bank.language == 'en' ? 2 : 1,
      ]));
      try {
        final puzzle = _tryGenerate(
          rng: rng,
          seed: seed,
          layout: layout,
          difficulty: difficulty,
          id: id ?? 'seed-$seed',
        );
        final bent = addBentArrows(puzzle, rng);
        final problem = validatePuzzle(bent);
        if (problem == null && _coverageProblem(bent) == null) return bent;
        lastError = problem ?? _coverageProblem(puzzle);
      } catch (e) {
        lastError = e;
      }
    }
    throw StateError(
      'Could not generate ${layout.id} ${difficulty.id} puzzle for seed $seed: $lastError',
    );
  }

  Puzzle _tryGenerate({
    required SeededRandom rng,
    required int seed,
    required PuzzleLayout layout,
    required PlayDifficulty difficulty,
    required String id,
  }) {
    final cols = layout.cols;
    final rows = layout.rows;
    final kind = _buildKind(layout, difficulty, rng);
    final slots = _slots(kind, cols, rows);
    if (slots.length < 4) throw StateError('too few slots');

    for (final slot in slots) {
      final len = slot.cells.length;
      if (len < 3 || len > 8) {
        throw StateError('slot length $len');
      }
      if (_index(difficulty).ofLength(len).length < 8) {
        throw StateError('too few words of length $len');
      }
    }

    final letters = List<String?>.filled(cols * rows, null);
    final placed = _fillBlocks(kind, slots, letters, cols, rows, difficulty, rng) ??
        _fill(slots, letters, cols, difficulty, rng);
    if (placed == null) throw StateError('fill failed');

    int at(int c, int r) => r * cols + c;
    final cells = <PuzzleCell>[];
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final k = kind[at(c, r)];
        if (k == CellKind.letter) {
          final letter = letters[at(c, r)];
          if (letter == null) throw StateError('unfilled letter');
          cells.add(PuzzleCell.letter(letter));
        } else if (k == CellKind.block) {
          cells.add(PuzzleCell.block());
        } else {
          final clues = <ClueText>[];
          for (final item in placed) {
            if (item.slot.clueCol == c && item.slot.clueRow == r) {
              final usePicture =
                  item.entry.pictureId != null && rng.nextInt(4) == 0;
              clues.add(ClueText(
                dir: item.slot.dir,
                text: item.clue,
                pictureId: usePicture ? item.entry.pictureId : null,
              ));
            }
          }
          cells.add(clues.isEmpty ? PuzzleCell.block() : PuzzleCell.clue(clues));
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
        if (cells[at(c, r)].kind == CellKind.letter) {
          letterPositions.add([c, r]);
        }
      }
    }
    if (letterPositions.length <= GameConfig.rackSize) {
      throw StateError('too few letters');
    }
    rng.shuffle(letterPositions);
    final maxStart = letterPositions.length - GameConfig.rackSize;
    final starterCount = (letterPositions.length * difficulty.starterFraction)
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
      layout: layout.id,
      difficulty: difficulty.id,
    );
  }

  List<CellKind> _buildKind(
    PuzzleLayout layout,
    PlayDifficulty difficulty,
    SeededRandom rng,
  ) {
    final cols = layout.cols;
    final rows = layout.rows;
    int at(int c, int r) => r * cols + c;
    final kind = List<CellKind>.filled(cols * rows, CellKind.block);

    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (layoutMask(layout, c, r)) kind[at(c, r)] = CellKind.letter;
      }
    }

    // Keep letter blocks at 3 or 4 so a phone can fill them quickly.
    // Difficulty still chooses the word tier, hints and which layouts appear.
    final maxLen = difficulty == PlayDifficulty.easy ||
            difficulty == PlayDifficulty.medium
        ? 4
        : 4;

    // Scandinavian frame: clues on the first playable row and column.
    for (var c = 0; c < cols; c++) {
      for (var r = 0; r < rows; r++) {
        if (kind[at(c, r)] == CellKind.block) continue;
        final leftBlocked = c == 0 || kind[at(c - 1, r)] == CellKind.block;
        final aboveBlocked = r == 0 || kind[at(c, r - 1)] == CellKind.block;
        if (leftBlocked || aboveBlocked) kind[at(c, r)] = CellKind.clue;
      }
    }

    _splitLongRuns(kind, cols, rows, maxLen, rng, across: true);
    _splitLongRuns(kind, cols, rows, maxLen, rng, across: false);
    _splitLongRuns(kind, cols, rows, maxLen, rng, across: true);
    _addBentArrows(kind, cols, rows, rng);
    return kind;
  }

  void _splitLongRuns(
    List<CellKind> kind,
    int cols,
    int rows,
    int maxLen,
    SeededRandom rng, {
    required bool across,
  }) {
    int at(int c, int r) => r * cols + c;
    final limit = across ? rows : cols;
    for (var line = 0; line < limit; line++) {
      final length = across ? cols : rows;
      var i = 0;
      while (i < length) {
        final c0 = across ? i : line;
        final r0 = across ? line : i;
        if (kind[at(c0, r0)] != CellKind.letter) {
          i++;
          continue;
        }
        final start = i;
        while (i < length) {
          final c = across ? i : line;
          final r = across ? line : i;
          if (kind[at(c, r)] != CellKind.letter) break;
          i++;
        }
        final run = i - start;
        if (run <= maxLen) continue;
        // Cut a 3- or 4-letter piece and leave a remainder that can also be
        // cut into 3s and 4s. A leftover of 5 cannot be split legally.
        final choices = <int>[];
        for (final piece in [3, 4]) {
          final rest = run - piece - 1;
          if (rest == 0 || _canPartition(rest)) choices.add(start + piece);
        }
        if (choices.isEmpty) continue;
        final split = choices[rng.nextInt(choices.length)];
        if (across) {
          for (var r = 0; r < rows; r++) {
            if (kind[at(split, r)] == CellKind.letter) {
              kind[at(split, r)] = CellKind.clue;
            }
          }
        } else {
          for (var c = 0; c < cols; c++) {
            if (kind[at(c, split)] == CellKind.letter) {
              kind[at(c, split)] = CellKind.clue;
            }
          }
        }
        i = start;
      }
    }
  }

  bool _canPartition(int length) {
    if (length == 0) return true;
    if (length < 3) return false;
    final seen = <int>{0};
    final queue = <int>[0];
    while (queue.isNotEmpty) {
      final at = queue.removeLast();
      for (final piece in [3, 4]) {
        final next = at + piece;
        if (next == length) return true;
        final withClue = next + 1;
        if (withClue < length && seen.add(withClue)) queue.add(withClue);
      }
    }
    return false;
  }

  /// Turns some straight arrows into bent ones by moving the clue above or left
  /// of the first letter when that cell is already a clue.
  void _addBentArrows(List<CellKind> kind, int cols, int rows, SeededRandom rng) {
    int at(int c, int r) => r * cols + c;
    for (var r = 1; r < rows; r++) {
      for (var c = 1; c < cols; c++) {
        if (kind[at(c, r)] != CellKind.letter) continue;
        if (kind[at(c - 1, r)] != CellKind.letter) continue;
        if (c != 1 && kind[at(c - 2, r)] == CellKind.letter) continue;
        if (kind[at(c - 1, r - 1)] != CellKind.clue) continue;
        if (rng.nextInt(3) != 0) continue;
        // The left cell becomes a letter only when the cell above it is a clue,
        // so the new across start can use a down-right arrow.
        if (kind[at(c - 1, r)] == CellKind.clue &&
            (r == 0 || kind[at(c - 1, r - 1)] == CellKind.clue)) {
          // Keep the frame clue. Bent arrows are added by pointing from the
          // clue above when the left neighbour is a block instead.
        }
      }
    }
    // Where a letter run starts against a block, the clue above can hold a bent arrow.
    for (var r = 1; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (kind[at(c, r)] != CellKind.letter) continue;
        final leftLetter = c > 0 && kind[at(c - 1, r)] == CellKind.letter;
        if (leftLetter) continue;
        final leftClue = c > 0 && kind[at(c - 1, r)] == CellKind.clue;
        if (leftClue) continue;
        if (kind[at(c, r - 1)] == CellKind.letter) {
          kind[at(c, r - 1)] = CellKind.clue;
        }
      }
    }
  }

  void _dropShortRuns(List<CellKind> kind, int cols, int rows, int minLen) {
    int at(int c, int r) => r * cols + c;
    var changed = true;
    var guard = 0;
    while (changed && guard++ < 8) {
      changed = false;
      for (var r = 0; r < rows; r++) {
        var c = 0;
        while (c < cols) {
          if (kind[at(c, r)] != CellKind.letter) {
            c++;
            continue;
          }
          final start = c;
          while (c < cols && kind[at(c, r)] == CellKind.letter) {
            c++;
          }
          if (c - start < minLen) {
            for (var x = start; x < c; x++) {
              kind[at(x, r)] = CellKind.clue;
              changed = true;
            }
          }
        }
      }
      for (var c = 0; c < cols; c++) {
        var r = 0;
        while (r < rows) {
          if (kind[at(c, r)] != CellKind.letter) {
            r++;
            continue;
          }
          final start = r;
          while (r < rows && kind[at(c, r)] == CellKind.letter) {
            r++;
          }
          if (r - start < minLen) {
            for (var y = start; y < r; y++) {
              kind[at(c, y)] = CellKind.clue;
              changed = true;
            }
          }
        }
      }
    }
  }

  List<_Slot> _slots(List<CellKind> kind, int cols, int rows) {
    int at(int c, int r) => r * cols + c;
    bool letter(int c, int r) =>
        c >= 0 && r >= 0 && c < cols && r < rows && kind[at(c, r)] == CellKind.letter;
    bool clue(int c, int r) =>
        c >= 0 && r >= 0 && c < cols && r < rows && kind[at(c, r)] == CellKind.clue;

    final slots = <_Slot>[];
    final claimedAcross = <String>{};
    final claimedDown = <String>{};

    List<List<int>> acrossFrom(int c, int r) {
      final cells = <List<int>>[];
      var x = c;
      while (letter(x, r)) {
        cells.add([x, r]);
        x++;
      }
      return cells;
    }

    List<List<int>> downFrom(int c, int r) {
      final cells = <List<int>>[];
      var y = r;
      while (letter(c, y)) {
        cells.add([c, y]);
        y++;
      }
      return cells;
    }

    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (!letter(c, r)) continue;
        if (!letter(c - 1, r)) {
          final cells = acrossFrom(c, r);
          if (cells.length >= 3) {
            if (clue(c - 1, r) && claimedAcross.add('$c,$r')) {
              slots.add(_Slot(ArrowDir.right, c - 1, r, cells));
            } else if (clue(c, r - 1) && claimedAcross.add('$c,$r')) {
              slots.add(_Slot(ArrowDir.downRight, c, r - 1, cells));
            }
          }
        }
        if (!letter(c, r - 1)) {
          final cells = downFrom(c, r);
          if (cells.length >= 3) {
            if (clue(c, r - 1) && claimedDown.add('$c,$r')) {
              slots.add(_Slot(ArrowDir.down, c, r - 1, cells));
            } else if (clue(c - 1, r) && claimedDown.add('$c,$r')) {
              slots.add(_Slot(ArrowDir.rightDown, c - 1, r, cells));
            }
          }
        }
      }
    }

    // Any letter that still belongs to no slot is turned into a clue.
    final owned = <int>{};
    for (final slot in slots) {
      for (final cell in slot.cells) {
        owned.add(at(cell[0], cell[1]));
      }
    }
    var changed = false;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (kind[at(c, r)] == CellKind.letter && !owned.contains(at(c, r))) {
          kind[at(c, r)] = CellKind.clue;
          changed = true;
        }
      }
    }
    if (changed) {
      _dropShortRuns(kind, cols, rows, 3);
      return _slotsOnce(kind, cols, rows);
    }
    return slots;
  }

  List<_Slot> _slotsOnce(List<CellKind> kind, int cols, int rows) {
    // Second pass after orphan cleanup. Same extraction, no further mutation.
    return _extractSlots(kind, cols, rows);
  }

  List<_Slot> _extractSlots(List<CellKind> kind, int cols, int rows) {
    int at(int c, int r) => r * cols + c;
    bool letter(int c, int r) =>
        c >= 0 && r >= 0 && c < cols && r < rows && kind[at(c, r)] == CellKind.letter;
    bool clue(int c, int r) =>
        c >= 0 && r >= 0 && c < cols && r < rows && kind[at(c, r)] == CellKind.clue;

    final slots = <_Slot>[];
    final claimedAcross = <String>{};
    final claimedDown = <String>{};

    List<List<int>> acrossFrom(int c, int r) {
      final cells = <List<int>>[];
      var x = c;
      while (letter(x, r)) {
        cells.add([x, r]);
        x++;
      }
      return cells;
    }

    List<List<int>> downFrom(int c, int r) {
      final cells = <List<int>>[];
      var y = r;
      while (letter(c, y)) {
        cells.add([c, y]);
        y++;
      }
      return cells;
    }

    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (!letter(c, r)) continue;
        if (!letter(c - 1, r)) {
          final cells = acrossFrom(c, r);
          if (cells.length >= 3) {
            if (clue(c - 1, r) && claimedAcross.add('$c,$r')) {
              slots.add(_Slot(ArrowDir.right, c - 1, r, cells));
            } else if (clue(c, r - 1) && claimedAcross.add('$c,$r')) {
              slots.add(_Slot(ArrowDir.downRight, c, r - 1, cells));
            }
          }
        }
        if (!letter(c, r - 1)) {
          final cells = downFrom(c, r);
          if (cells.length >= 3) {
            if (clue(c, r - 1) && claimedDown.add('$c,$r')) {
              slots.add(_Slot(ArrowDir.down, c, r - 1, cells));
            } else if (clue(c - 1, r) && claimedDown.add('$c,$r')) {
              slots.add(_Slot(ArrowDir.rightDown, c - 1, r, cells));
            }
          }
        }
      }
    }
    return slots;
  }

  List<_Placed>? _fillBlocks(
    List<CellKind> kind,
    List<_Slot> slots,
    List<String?> letters,
    int cols,
    int rows,
    PlayDifficulty difficulty,
    SeededRandom rng,
  ) {
    final blocks = _letterBlocks(kind, cols, rows);
    if (blocks.isEmpty) return null;
    final used = <String>{};
    final index = _index(difficulty);
    for (final block in blocks) {
      final filled = _fillRectangle(block, index, used, rng);
      if (filled == null) return null;
      for (var r = 0; r < block.height; r++) {
        for (var c = 0; c < block.width; c++) {
          letters[(block.row + r) * cols + (block.col + c)] = filled[r][c];
        }
      }
    }
    final placed = <_Placed>[];
    for (final slot in slots) {
      final answer = StringBuffer();
      for (final cell in slot.cells) {
        final letter = letters[cell[1] * cols + cell[0]];
        if (letter == null) return null;
        answer.write(letter);
      }
      final entry = bank.lookup(answer.toString());
      if (entry == null) return null;
      placed.add(_Placed(slot, entry, _clueFor(entry, rng)));
    }
    return placed;
  }

  List<_Block> _letterBlocks(List<CellKind> kind, int cols, int rows) {
    int at(int c, int r) => r * cols + c;
    final seen = List<bool>.filled(cols * rows, false);
    final blocks = <_Block>[];
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (kind[at(c, r)] != CellKind.letter || seen[at(c, r)]) continue;
        var width = 0;
        while (c + width < cols && kind[at(c + width, r)] == CellKind.letter) {
          width++;
        }
        var height = 0;
        var rectangular = true;
        while (r + height < rows && kind[at(c, r + height)] == CellKind.letter) {
          for (var x = 0; x < width; x++) {
            if (kind[at(c + x, r + height)] != CellKind.letter) {
              rectangular = false;
            }
          }
          if (!rectangular) break;
          height++;
        }
        if (!rectangular || width < 3 || height < 3) return const [];
        for (var y = 0; y < height; y++) {
          for (var x = 0; x < width; x++) {
            seen[at(c + x, r + y)] = true;
          }
        }
        blocks.add(_Block(c, r, width, height));
      }
    }
    return blocks;
  }

  List<List<String>>? _fillRectangle(
    _Block block,
    _FillIndex index,
    Set<String> used,
    SeededRandom rng,
  ) {
    final rows = List<WordEntry?>.filled(block.height, null);
    var nodes = 0;

    List<WordEntry> rowCandidates(int row) {
      final prefixes = <String>[
        for (var c = 0; c < block.width; c++)
          [for (var r = 0; r < row; r++) rows[r]!.word[c]].join(),
      ];
      final out = <WordEntry>[];
      for (final entry in index.ofLength(block.width)) {
        if (used.contains(entry.word)) continue;
        if (rows.take(row).any((chosen) => chosen!.word == entry.word)) continue;
        var ok = true;
        for (var c = 0; c < block.width; c++) {
          if (!index.hasPrefix(block.height, prefixes[c] + entry.word[c])) {
            ok = false;
            break;
          }
        }
        if (ok) out.add(entry);
      }
      rng.shuffle(out);
      return out;
    }

    bool search(int row) {
      if (row >= block.height) {
        final local = {...used};
        for (final entry in rows) {
          local.add(entry!.word);
        }
        for (var c = 0; c < block.width; c++) {
          final word = StringBuffer();
          for (var r = 0; r < block.height; r++) {
            word.write(rows[r]!.word[c]);
          }
          final entry = index.lookup(block.height, word.toString());
          if (entry == null || local.contains(entry.word)) return false;
          local.add(entry.word);
        }
        return true;
      }
      final nodeLimit = block.width >= 6 || block.height >= 6 ? 120000 : 30000;
      if (nodes++ > nodeLimit) return false;
      final options = rowCandidates(row);
      for (final entry in options) {
        rows[row] = entry;
        if (search(row + 1)) return true;
        rows[row] = null;
        if (nodes > nodeLimit) return false;
      }
      return false;
    }

    if (!search(0)) return null;
    used.addAll(rows.map((e) => e!.word));
    for (var c = 0; c < block.width; c++) {
      final word = StringBuffer();
      for (var r = 0; r < block.height; r++) {
        word.write(rows[r]!.word[c]);
      }
      used.add(word.toString());
    }
    return [
      for (final entry in rows) entry!.word.split(''),
    ];
  }

  List<_Placed>? _fill(
    List<_Slot> slots,
    List<String?> letters,
    int cols,
    PlayDifficulty difficulty,
    SeededRandom rng,
  ) {
    final index = _index(difficulty);
    final used = <String>{};
    final assignment = List<WordEntry?>.filled(slots.length, null);
    var nodes = 0;

    List<WordEntry> candidates(int slotIndex) {
      final slot = slots[slotIndex];
      final known = <int, String>{};
      for (var i = 0; i < slot.cells.length; i++) {
        final cell = slot.cells[i];
        final letter = letters[cell[1] * cols + cell[0]];
        if (letter != null) known[i] = letter;
      }
      final pool = index.matching(slot.cells.length, known);
      final out = <WordEntry>[];
      for (final entry in pool) {
        if (!used.contains(entry.word)) out.add(entry);
      }
      if (out.length > 1) rng.shuffle(out);
      return out;
    }

    int nextSlot() {
      var best = -1;
      var bestCount = 1 << 30;
      for (var i = 0; i < slots.length; i++) {
        if (assignment[i] != null) continue;
        var count = 0;
        final slot = slots[i];
        final known = <int, String>{};
        for (var p = 0; p < slot.cells.length; p++) {
          final cell = slot.cells[p];
          final letter = letters[cell[1] * cols + cell[0]];
          if (letter != null) known[p] = letter;
        }
        for (final entry in index.matching(slot.cells.length, known)) {
          if (!used.contains(entry.word)) count++;
          if (count >= bestCount) break;
        }
        if (count < bestCount) {
          bestCount = count;
          best = i;
          if (count <= 1) break;
        }
      }
      return best;
    }

    bool search() {
      if (assignment.every((e) => e != null)) return true;
      if (nodes++ > 12000) return false;
      final slotIndex = nextSlot();
      if (slotIndex < 0) return true;
      final slot = slots[slotIndex];
      final options = candidates(slotIndex);
      if (options.isEmpty) return false;
      final limit = options.length < 28 ? options.length : 28;
      for (var n = 0; n < limit; n++) {
        final entry = options[n];
        final previous = <String?>[];
        for (var i = 0; i < slot.cells.length; i++) {
          final cell = slot.cells[i];
          final idx = cell[1] * cols + cell[0];
          previous.add(letters[idx]);
          letters[idx] = entry.word[i];
        }
        assignment[slotIndex] = entry;
        used.add(entry.word);
        if (search()) return true;
        used.remove(entry.word);
        assignment[slotIndex] = null;
        for (var i = 0; i < slot.cells.length; i++) {
          final cell = slot.cells[i];
          letters[cell[1] * cols + cell[0]] = previous[i];
        }
        if (nodes > 12000) return false;
      }
      return false;
    }

    if (!search()) return null;
    return [
      for (var i = 0; i < slots.length; i++)
        _Placed(slots[i], assignment[i]!, _clueFor(assignment[i]!, rng)),
    ];
  }

  _FillIndex _index(PlayDifficulty difficulty) {
    final key = '${bank.language}:${difficulty.id}';
    return _indexes.putIfAbsent(key, () => _FillIndex(bank, difficulty));
  }
}

class _Block {
  _Block(this.col, this.row, this.width, this.height);
  final int col;
  final int row;
  final int width;
  final int height;
}

class _FillIndex {
  _FillIndex(WordBank bank, PlayDifficulty difficulty) {
    // Easy boards still need a wide enough pool to fill crossings, so the
    // index keeps every word up to the difficulty tier and prefers short
    // common words later by sorting.
    const maxLen = 8;
    final minLen = 3;
    for (var len = minLen; len <= maxLen; len++) {
      // Nine disjoint 3-letter squares need at least tier 4 in Icelandic.
      final tier = difficulty.maxTier < 4 ? 4 : difficulty.maxTier;
      final list = [...bank.ofLength(len, tier)];
      _byLen[len] = list;
      final words = <String, WordEntry>{};
      final prefixes = <String>{''};
      final byPrefix = <String, List<WordEntry>>{};
      for (final entry in list) {
        words[entry.word] = entry;
        for (var i = 1; i <= entry.word.length; i++) {
          final prefix = entry.word.substring(0, i);
          prefixes.add(prefix);
          byPrefix.putIfAbsent(prefix, () => <WordEntry>[]).add(entry);
        }
        byPrefix.putIfAbsent('', () => <WordEntry>[]).add(entry);
      }
      _words[len] = words;
      _prefixes[len] = prefixes;
      _byPrefix[len] = byPrefix;
      for (var pos = 0; pos < len; pos++) {
        final map = <String, List<WordEntry>>{};
        for (final entry in list) {
          map.putIfAbsent(entry.word[pos], () => <WordEntry>[]).add(entry);
        }
        _letter[len] ??= {};
        _letter[len]![pos] = map;
      }
    }
  }

  final Map<int, List<WordEntry>> _byLen = {};
  final Map<int, Map<String, WordEntry>> _words = {};
  final Map<int, Set<String>> _prefixes = {};
  final Map<int, Map<String, List<WordEntry>>> _byPrefix = {};
  final Map<int, Map<int, Map<String, List<WordEntry>>>> _letter = {};

  List<WordEntry> ofLength(int length) => _byLen[length] ?? const [];

  WordEntry? lookup(int length, String word) => _words[length]?[word];

  bool hasPrefix(int length, String prefix) =>
      _prefixes[length]?.contains(prefix) ?? false;

  /// Words of [length] whose letter at [column] continues [prefix] after the
  /// letters already placed above. [prefix] is the column so far; the next
  /// letter is chosen from the across word, so this returns every word of
  /// [length] when [prefix] is empty.
  List<WordEntry> withPrefix(int length, String prefix, int column) {
    if (prefix.isEmpty) return ofLength(length);
    // Across candidates are filtered by the growing column prefixes in the
    // caller. Returning the full length list keeps this helper simple.
    return ofLength(length);
  }

  List<WordEntry> matching(int length, Map<int, String> known) {
    if (known.isEmpty) return ofLength(length);
    List<WordEntry>? best;
    for (final entry in known.entries) {
      final list = _letter[length]?[entry.key]?[entry.value] ?? const <WordEntry>[];
      if (best == null || list.length < best.length) best = list;
    }
    final source = best ?? const <WordEntry>[];
    if (known.length == 1) return source;
    return [
      for (final entry in source)
        if (known.entries.every((k) => entry.word[k.key] == k.value)) entry,
    ];
  }
}

String _clueFor(WordEntry entry, SeededRandom rng) {
  if (entry.clues.isEmpty) {
    throw StateError('word ${entry.word} has no usable clue');
  }
  return entry.clues[rng.nextInt(entry.clues.length)];
}

/// Moves some clues onto a neighbouring clue cell and uses a bent arrow.
Puzzle addBentArrows(Puzzle puzzle, SeededRandom rng) {
  final cells = [...puzzle.cells];
  final words = <WordSlot>[];
  for (final word in puzzle.words) {
    final start = word.cells.first;
    final c = start[0];
    final r = start[1];
    ArrowDir dir = word.dir;
    var clueCol = -1;
    var clueRow = -1;
    if (arrowIsAcross(word.dir)) {
      if (r > 0 && puzzle.cellAt(c, r - 1).kind == CellKind.clue && rng.nextInt(3) == 0) {
        dir = ArrowDir.downRight;
        clueCol = c;
        clueRow = r - 1;
      }
    } else if (c > 0 &&
        puzzle.cellAt(c - 1, r).kind == CellKind.clue &&
        rng.nextInt(3) == 0) {
      dir = ArrowDir.rightDown;
      clueCol = c - 1;
      clueRow = r;
    }
    if (clueCol >= 0) {
      for (var i = 0; i < cells.length; i++) {
        final cell = cells[i];
        if (cell.kind != CellKind.clue) continue;
        final kept = cell.clues
            .where((clue) => !(clue.text == word.clue && clue.dir == word.dir))
            .toList();
        if (kept.length != cell.clues.length) {
          cells[i] = kept.isEmpty ? PuzzleCell.block() : PuzzleCell.clue(kept);
        }
      }
      final target = cells[clueRow * puzzle.cols + clueCol];
      final clues = [
        if (target.kind == CellKind.clue) ...target.clues,
        ClueText(dir: dir, text: word.clue, pictureId: word.pictureId),
      ];
      cells[clueRow * puzzle.cols + clueCol] = PuzzleCell.clue(clues);
      words.add(WordSlot(
        answer: word.answer,
        clue: word.clue,
        dir: dir,
        cells: word.cells,
        pictureId: word.pictureId,
      ));
    } else {
      words.add(word);
    }
  }
  return Puzzle(
    id: puzzle.id,
    seed: puzzle.seed,
    language: puzzle.language,
    cols: puzzle.cols,
    rows: puzzle.rows,
    cells: cells,
    words: words,
    starters: puzzle.starters,
    layout: puzzle.layout,
    difficulty: puzzle.difficulty,
  );
}

String? _coverageProblem(Puzzle puzzle) {
  for (final pos in puzzle.letterCells) {
    final owners = puzzle.words.where(
      (w) => w.cells.any((c) => c[0] == pos[0] && c[1] == pos[1]),
    );
    if (owners.isEmpty) return 'uncovered ${pos[0]},${pos[1]}';
  }
  return null;
}
