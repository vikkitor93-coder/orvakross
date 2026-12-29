import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:orvakross/puzzle/classic_generator.dart';
import 'package:orvakross/puzzle/difficulty.dart';
import 'package:orvakross/puzzle/puzzle.dart';
import 'package:orvakross/puzzle/word_bank.dart';
import 'package:orvakross/quick/share_code.dart';

void main() {
  late WordBank icelandic;
  late WordBank english;

  setUpAll(() {
    icelandic = WordBank.parseBytes(File('assets/words/is.json.gz').readAsBytesSync());
    english = WordBank.parseBytes(File('assets/words/en.json.gz').readAsBytesSync());
  });

  void expectFilled(Puzzle puzzle) {
    expect(validatePuzzle(puzzle), isNull);
    expect(puzzle.cells.every((cell) => cell.kind != CellKind.block), isTrue);
    expect(puzzle.letterCells, isNotEmpty);
    for (final pos in puzzle.letterCells) {
      final owners = puzzle.words.where(
        (word) => word.cells.any((cell) => cell[0] == pos[0] && cell[1] == pos[1]),
      );
      expect(owners, isNotEmpty, reason: 'uncovered ${pos[0]},${pos[1]}');
    }
    expect(puzzle.cells.any((cell) => cell.kind == CellKind.clue && cell.clues.isNotEmpty), isTrue);
  }

  test('3x3 and 4x4 boards are full, valid and deterministic', () {
    for (final bank in [icelandic, english]) {
      for (final size in [3, 4]) {
        final a = ClassicCrosswordGenerator(bank).generate(
          seed: 77,
          cols: size,
          rows: size,
          difficulty: PlayDifficulty.easy,
        );
        final b = ClassicCrosswordGenerator(bank).generate(
          seed: 77,
          cols: size,
          rows: size,
          difficulty: PlayDifficulty.easy,
        );
        expectFilled(a);
        expect(a.cols, size);
        expect(a.rows, size);
        expect(a.words.map((w) => w.answer).toList(), b.words.map((w) => w.answer).toList());
        expect(a.starters, b.starters);
      }
    }
  });

  test('9x9 boards cover every letter cell in both languages', () {
    for (final bank in [icelandic, english]) {
      final puzzle = ClassicCrosswordGenerator(bank).generate(
        seed: 4242,
        cols: 9,
        rows: 9,
        difficulty: PlayDifficulty.medium,
      );
      expectFilled(puzzle);
    }
  });

  test('share codes carry size, difficulty, language and seed', () {
    const code = ShareCode(
      seed: 4242,
      language: 'en',
      difficulty: 'hard',
      layout: '4x7',
    );
    final parsed = ShareCode.tryParse(code.encode());
    expect(parsed, isNotNull);
    expect(parsed!.seed, 4242);
    expect(parsed.language, 'en');
    expect(parsed.difficulty, 'hard');
    expect(parsed.layout, '4x7');
    expect(ShareCode.tryParse('IS-M-500010-${checksumToken('is', 'medium', 500010)}'), isNotNull);
  });
}
