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

/// Builds an arrow-crossword from a seed. The same seed, size, block length
/// and word bank always produce the same puzzle.
///
/// The layout is a Scandinavian block grid: a clue border, then letter runs of
/// [block] separated by clue rows and columns. Every letter belongs to one
/// across word and one down word.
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

    final index = _Index(bank, block, maxDifficulty);
    final letters = List<String?>.filled(cols * rows, null);
    final used = <String>{};
    final chosen = List<WordEntry?>.filled(slots.length, null);
    var nodes = 0;

    List<WordEntry> candidates(int slotIndex) {
      final slot = slots[slotIndex];
      final constrained = <int, String>{};
      for (var i = 0; i < slot.cells.length; i++) {
        final c = slot.cells[i][0];
        final r = slot.cells[i][1];
        final existing = letters[at(c, r)];
        if (existing != null) constrained[i] = existing;
      }
      final pool = index.matching(constrained);
      final out = <WordEntry>[];
      for (final entry in pool) {
        if (used.contains(entry.word)) continue;
        var ok = true;
        for (var i = 0; i < slot.cells.length; i++) {
          final c = slot.cells[i][0];
          final r = slot.cells[i][1];
          final existing = letters[at(c, r)];
          if (existing != null && existing != entry.word[i]) {
            ok = false;
            break;
          }
        }
        if (ok) out.add(entry);
      }
      return out;
    }

    bool fill(int depth) {
      if (depth >= slots.length) return true;
      if (nodes++ > 120000) return false;

      var best = depth;
      var bestCount = 1 << 30;
      for (var i = depth; i < slots.length; i++) {
        final n = candidates(i).length;
        if (n < bestCount) {
          bestCount = n;
          best = i;
        }
      }
      if (bestCount == 0) return false;
      final swap = slots[depth];
      slots[depth] = slots[best];
      slots[best] = swap;

      final slot = slots[depth];
      final options = candidates(depth);
      rng.shuffle(options);
      for (final entry in options) {
        final written = <int>[];
        for (var i = 0; i < slot.cells.length; i++) {
          final c = slot.cells[i][0];
          final r = slot.cells[i][1];
          final idx = at(c, r);
          if (letters[idx] == null) {
            letters[idx] = entry.word[i];
            written.add(idx);
          }
        }
        used.add(entry.word);
        chosen[depth] = entry;
        var blocked = false;
        for (var i = depth + 1; i < slots.length; i++) {
          if (candidates(i).isEmpty) {
            blocked = true;
            break;
          }
        }
        if (!blocked && fill(depth + 1)) return true;
        used.remove(entry.word);
        chosen[depth] = null;
        for (final idx in written) {
          letters[idx] = null;
        }
        if (nodes > 120000) return false;
      }
      return false;
    }

    if (!fill(0)) throw StateError('fill failed');

    // chosen[] follows the rearranged slot order.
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
          for (var i = 0; i < slots.length; i++) {
            final slot = slots[i];
            if (slot.clueCol == c && slot.clueRow == r) {
              final entry = chosen[i]!;
              final usePicture = entry.pictureId != null && rng.nextInt(3) == 0;
              clues.add(ClueText(
                dir: slot.dir,
                text: entry.clues.first,
                pictureId: usePicture ? entry.pictureId : null,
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

    final words = <WordSlot>[];
    for (var i = 0; i < slots.length; i++) {
      final slot = slots[i];
      final entry = chosen[i]!;
      words.add(WordSlot(
        answer: entry.word,
        clue: entry.clues.first,
        dir: slot.dir,
        cells: slot.cells,
        pictureId: entry.pictureId,
      ));
    }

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
    );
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

class _Index {
  _Index(WordBank bank, int length, int maxDifficulty) {
    entries = bank.ofLength(length, maxDifficulty);
    byPos = List.generate(length, (_) => <String, List<WordEntry>>{});
    for (final entry in entries) {
      for (var i = 0; i < entry.word.length; i++) {
        byPos[i].putIfAbsent(entry.word[i], () => <WordEntry>[]).add(entry);
      }
    }
  }

  late final List<WordEntry> entries;
  late final List<Map<String, List<WordEntry>>> byPos;

  List<WordEntry> matching(Map<int, String> constrained) {
    if (constrained.isEmpty) return entries;
    final first = constrained.entries.first;
    final base = byPos[first.key][first.value] ?? const <WordEntry>[];
    if (constrained.length == 1) return base;
    return base.where((entry) {
      for (final item in constrained.entries) {
        if (entry.word[item.key] != item.value) return false;
      }
      return true;
    }).toList();
  }
}

Puzzle generateDaily(WordBank bank, DateTime date) {
  return PuzzleGenerator(bank).generate(
    seed: GameConfig.dailySeed(date),
    cols: playCols,
    rows: playRows,
    block: playBlock,
    maxDifficulty: 2,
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
    maxDifficulty: 2,
    starterFraction: 0.2,
    id: 'quick-$seed',
  );
}
