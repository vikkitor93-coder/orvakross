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

  Puzzle generate({
    required int seed,
    required PuzzleLayout layout,
    required PlayDifficulty difficulty,
    String? id,
  }) {
    Object? lastError;
    for (var attempt = 0; attempt < 36; attempt++) {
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
        final problem = validatePuzzle(puzzle);
        if (problem == null) return puzzle;
        lastError = problem;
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
    var slots = _slots(kind, cols, rows);
    _coverOrphans(kind, cols, rows, slots, difficulty);
    slots = _slots(kind, cols, rows);
    if (slots.isEmpty) throw StateError('no slots');

    for (final slot in slots) {
      final len = slot.cells.length;
      if (len < difficulty.minWordLength || len > difficulty.maxWordLength) {
        throw StateError('slot length $len');
      }
      if (bank.ofLength(len, difficulty.maxTier).length < 6) {
        throw StateError('too few words of length $len');
      }
    }

    final letters = List<String?>.filled(cols * rows, null);
    final placed = _fill(slots, letters, cols, difficulty, rng);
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
    final kind = List<CellKind>.filled(cols * rows, CellKind.letter);
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (!layoutMask(layout, c, r)) kind[at(c, r)] = CellKind.block;
      }
    }

    final minLen = difficulty.minWordLength;
    final maxLen = difficulty.maxWordLength;

    for (var r = 0; r < rows; r++) {
      var c = 0;
      while (c < cols) {
        if (kind[at(c, r)] == CellKind.block) {
          c++;
          continue;
        }
        kind[at(c, r)] = CellKind.clue;
        c++;
        final remaining = _runRoom(kind, cols, rows, c, r, true);
        if (remaining < minLen) {
          for (var x = c; x < cols && kind[at(x, r)] != CellKind.block; x++) {
            kind[at(x, r)] = CellKind.clue;
          }
          break;
        }
        final len = _pickLength(rng, minLen, maxLen, remaining);
        for (var i = 0; i < len && c < cols && kind[at(c, r)] != CellKind.block; i++) {
          kind[at(c, r)] = CellKind.letter;
          c++;
        }
      }
    }

    _repairColumns(kind, cols, rows, minLen, maxLen, rng);
    _repairRows(kind, cols, rows, minLen, maxLen, rng);
    _repairColumns(kind, cols, rows, minLen, maxLen, rng);
    return kind;
  }

  int _runRoom(
    List<CellKind> kind,
    int cols,
    int rows,
    int c,
    int r,
    bool across,
  ) {
    var n = 0;
    if (across) {
      while (c + n < cols && kind[r * cols + c + n] != CellKind.block) {
        n++;
      }
    } else {
      while (r + n < rows && kind[(r + n) * cols + c] != CellKind.block) {
        n++;
      }
    }
    return n;
  }

  int _pickLength(SeededRandom rng, int minLen, int maxLen, int remaining) {
    var hi = maxLen < remaining ? maxLen : remaining;
    if (hi < minLen) return remaining;
    // Avoid leaving a stub shorter than minLen unless nothing remains.
    for (var tries = 0; tries < 8; tries++) {
      final len = minLen + rng.nextInt(hi - minLen + 1);
      final left = remaining - len;
      if (left == 0 || left >= minLen + 1) return len;
    }
    if (remaining - minLen >= minLen + 1 || remaining - minLen == 0) {
      return minLen;
    }
    return hi;
  }

  void _repairColumns(
    List<CellKind> kind,
    int cols,
    int rows,
    int minLen,
    int maxLen,
    SeededRandom rng,
  ) {
    int at(int c, int r) => r * cols + c;
    for (var c = 0; c < cols; c++) {
      var r = 0;
      while (r < rows) {
        while (r < rows && kind[at(c, r)] != CellKind.letter) {
          r++;
        }
        if (r >= rows) break;
        final start = r;
        while (r < rows && kind[at(c, r)] == CellKind.letter) {
          r++;
        }
        var len = r - start;
        if (len < minLen) {
          for (var y = start; y < r; y++) {
            kind[at(c, y)] = CellKind.clue;
          }
          continue;
        }
        final above = start - 1;
        final hasClue = above >= 0 && kind[at(c, above)] == CellKind.clue;
        final sideClue = c > 0 && kind[at(c - 1, start)] == CellKind.clue;
        if (!hasClue && !sideClue) {
          kind[at(c, start)] = CellKind.clue;
          len--;
          if (len < minLen) {
            for (var y = start + 1; y < r; y++) {
              kind[at(c, y)] = CellKind.clue;
            }
            continue;
          }
        }
        if (len > maxLen) {
          var y = start + (hasClue || sideClue ? 0 : 1);
          while (r - y > maxLen) {
            final split = y + minLen + rng.nextInt(maxLen - minLen + 1);
            if (split >= r) break;
            kind[at(c, split)] = CellKind.clue;
            y = split + 1;
          }
        }
      }
    }
  }

  void _repairRows(
    List<CellKind> kind,
    int cols,
    int rows,
    int minLen,
    int maxLen,
    SeededRandom rng,
  ) {
    int at(int c, int r) => r * cols + c;
    for (var r = 0; r < rows; r++) {
      var c = 0;
      while (c < cols) {
        while (c < cols && kind[at(c, r)] != CellKind.letter) {
          c++;
        }
        if (c >= cols) break;
        final start = c;
        while (c < cols && kind[at(c, r)] == CellKind.letter) {
          c++;
        }
        var len = c - start;
        if (len < minLen) {
          for (var x = start; x < c; x++) {
            kind[at(x, r)] = CellKind.clue;
          }
          continue;
        }
        final left = start - 1;
        final hasClue = left >= 0 && kind[at(left, r)] == CellKind.clue;
        final aboveClue = r > 0 && kind[at(start, r - 1)] == CellKind.clue;
        if (!hasClue && !aboveClue) {
          kind[at(start, r)] = CellKind.clue;
          len--;
          if (len < minLen) {
            for (var x = start + 1; x < c; x++) {
              kind[at(x, r)] = CellKind.clue;
            }
            continue;
          }
        }
        if (len > maxLen) {
          var x = start + (hasClue || aboveClue ? 0 : 1);
          while (c - x > maxLen) {
            final split = x + minLen + rng.nextInt(maxLen - minLen + 1);
            if (split >= c) break;
            kind[at(split, r)] = CellKind.clue;
            x = split + 1;
          }
        }
      }
    }
  }

  void _coverOrphans(
    List<CellKind> kind,
    int cols,
    int rows,
    List<_Slot> slots,
    PlayDifficulty difficulty,
  ) {
    int at(int c, int r) => r * cols + c;
    final owned = <int>{};
    for (final slot in slots) {
      for (final cell in slot.cells) {
        owned.add(at(cell[0], cell[1]));
      }
    }
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (kind[at(c, r)] == CellKind.letter && !owned.contains(at(c, r))) {
          kind[at(c, r)] = CellKind.clue;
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
        final startsAcross = !letter(c - 1, r);
        final startsDown = !letter(c, r - 1);
        if (startsAcross) {
          final cells = acrossFrom(c, r);
          if (cells.length >= 2) {
            if (clue(c - 1, r) && claimedAcross.add('$c,$r')) {
              slots.add(_Slot(ArrowDir.right, c - 1, r, cells));
            } else if (clue(c, r - 1) && claimedAcross.add('$c,$r')) {
              slots.add(_Slot(ArrowDir.downRight, c, r - 1, cells));
            }
          }
        }
        if (startsDown) {
          final cells = downFrom(c, r);
          if (cells.length >= 2) {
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

  List<_Placed>? _fill(
    List<_Slot> slots,
    List<String?> letters,
    int cols,
    PlayDifficulty difficulty,
    SeededRandom rng,
  ) {
    final index = _FillIndex(bank, difficulty);
    final used = <String>{};
    final assignment = List<WordEntry?>.filled(slots.length, null);
    var nodes = 0;

    String patternOf(int slotIndex) {
      final buf = StringBuffer();
      for (final cell in slots[slotIndex].cells) {
        buf.write(letters[cell[1] * cols + cell[0]] ?? '.');
      }
      return buf.toString();
    }

    List<WordEntry> candidates(int slotIndex) {
      final slot = slots[slotIndex];
      final pattern = patternOf(slotIndex);
      final pool = index.ofLength(slot.cells.length);
      final out = <WordEntry>[];
      for (final entry in pool) {
        if (used.contains(entry.word)) continue;
        var ok = true;
        for (var i = 0; i < pattern.length; i++) {
          if (pattern[i] != '.' && pattern[i] != entry.word[i]) {
            ok = false;
            break;
          }
        }
        if (ok) out.add(entry);
      }
      rng.shuffle(out);
      if (difficulty == PlayDifficulty.easy || difficulty == PlayDifficulty.medium) {
        out.sort((a, b) => a.difficulty.compareTo(b.difficulty));
      }
      return out;
    }

    int nextSlot() {
      var best = -1;
      var bestCount = 1 << 30;
      for (var i = 0; i < slots.length; i++) {
        if (assignment[i] != null) continue;
        final count = candidates(i).length;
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
      if (nodes++ > 25000) return false;
      final slotIndex = nextSlot();
      if (slotIndex < 0) return true;
      final slot = slots[slotIndex];
      final options = candidates(slotIndex);
      if (options.isEmpty) return false;
      final limit = options.length < 40 ? options.length : 40;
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
        if (nodes > 25000) return false;
      }
      return false;
    }

    if (!search()) return null;
    return [
      for (var i = 0; i < slots.length; i++)
        _Placed(slots[i], assignment[i]!, _clueFor(assignment[i]!, rng)),
    ];
  }
}

class _FillIndex {
  _FillIndex(WordBank bank, PlayDifficulty difficulty) {
    for (var len = difficulty.minWordLength; len <= difficulty.maxWordLength; len++) {
      _byLen[len] = bank.ofLength(len, difficulty.maxTier);
    }
  }

  final Map<int, List<WordEntry>> _byLen = {};

  List<WordEntry> ofLength(int length) => _byLen[length] ?? const [];
}

String _clueFor(WordEntry entry, SeededRandom rng) {
  if (entry.clues.isEmpty) {
    throw StateError('word ${entry.word} has no usable clue');
  }
  return entry.clues[rng.nextInt(entry.clues.length)];
}
