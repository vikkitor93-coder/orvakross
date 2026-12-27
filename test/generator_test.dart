import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:orvakross/puzzle/campaign.dart';
import 'package:orvakross/puzzle/generator.dart';
import 'package:orvakross/puzzle/puzzle.dart';
import 'package:orvakross/puzzle/word_bank.dart';

void main() {
  late WordBank icelandic;
  late WordBank english;

  setUpAll(() {
    icelandic = WordBank.parseBytes(File('assets/words/is.json.gz').readAsBytesSync());
    english = WordBank.parseBytes(File('assets/words/en.json.gz').readAsBytesSync());
  });

  test('same seed builds the same puzzle', () {
    final a = generateQuick(icelandic, 4242);
    final b = generateQuick(icelandic, 4242);
    expect(a.words.map((w) => w.answer).toList(), b.words.map((w) => w.answer).toList());
    expect(a.starters, b.starters);
  });

  test('every placed letter matches its across and down words', () {
    for (final bank in [icelandic, english]) {
      final puzzle = generateDaily(bank, DateTime(2026, 12, 27));
      expect(validatePuzzle(puzzle), isNull);
      for (final pos in puzzle.letterCells) {
        final letter = puzzle.cellAt(pos[0], pos[1]).solution;
        final owners = puzzle.words.where(
          (w) => w.cells.any((c) => c[0] == pos[0] && c[1] == pos[1]),
        );
        expect(owners, isNotEmpty, reason: 'letter ${pos[0]},${pos[1]} should belong to a word');
        for (final word in owners) {
          final index = word.cells.indexWhere((c) => c[0] == pos[0] && c[1] == pos[1]);
          expect(word.answer[index], letter);
        }
      }
    }
  });

  test('campaign packs grow and stay valid', () {
    final early = generateCampaign(icelandic, 1, 1);
    final late = generateCampaign(icelandic, 10, 10);
    expect(validatePuzzle(early), isNull);
    expect(validatePuzzle(late), isNull);
    expect(late.cols * late.rows, greaterThan(early.cols * early.rows));
    expect(late.difficulty, 'expert');
    expect(early.difficulty, 'easy');
  });
}
