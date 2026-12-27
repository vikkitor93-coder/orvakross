import 'dart:io';

import 'package:orvakross/puzzle/bank_puzzle_source.dart';
import 'package:orvakross/puzzle/difficulty.dart';
import 'package:orvakross/puzzle/layout.dart';
import 'package:orvakross/puzzle/puzzle.dart';
import 'package:orvakross/puzzle/word_bank.dart';

void main() {
  final icelandic =
      WordBank.parseBytes(File('assets/words/is.json.gz').readAsBytesSync());
  final english =
      WordBank.parseBytes(File('assets/words/en.json.gz').readAsBytesSync());
  for (final bank in [icelandic, english]) {
    for (final layout in PuzzleLayout.values) {
      for (final difficulty in PlayDifficulty.values) {
        final sw = Stopwatch()..start();
        try {
          final puzzle = generateLaidOut(
            bank: bank,
            seed: 4242,
            layout: layout,
            difficulty: difficulty,
          );
          sw.stop();
          final uncovered = puzzle.letterCells.where((pos) {
            return puzzle.words.every(
              (w) => w.cells.every((c) => c[0] != pos[0] || c[1] != pos[1]),
            );
          }).length;
          stdout.writeln(
            '${bank.language} ${layout.id} ${difficulty.id}: '
            '${puzzle.cols}x${puzzle.rows} words=${puzzle.words.length} '
            'letters=${puzzle.letterCells.length} uncovered=$uncovered '
            'valid=${validatePuzzle(puzzle)} ${sw.elapsedMilliseconds}ms',
          );
        } catch (e) {
          sw.stop();
          stdout.writeln(
            '${bank.language} ${layout.id} ${difficulty.id}: FAIL $e ${sw.elapsedMilliseconds}ms',
          );
        }
      }
    }
  }
}
