import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:orvakross/core/game_config.dart';
import 'package:orvakross/puzzle/bank_puzzle_source.dart';
import 'package:orvakross/puzzle/campaign.dart';
import 'package:orvakross/puzzle/difficulty.dart';
import 'package:orvakross/puzzle/layout.dart';
import 'package:orvakross/puzzle/puzzle.dart';
import 'package:orvakross/puzzle/word_bank.dart';
import 'package:orvakross/quick/share_code.dart';
import 'package:orvakross/save/backup.dart';
import 'package:orvakross/save/profile.dart';

void main() {
  late WordBank icelandic;
  late WordBank english;

  setUpAll(() {
    icelandic = WordBank.parseBytes(File('assets/words/is.json.gz').readAsBytesSync());
    english = WordBank.parseBytes(File('assets/words/en.json.gz').readAsBytesSync());
  });

  test('same seed layout and difficulty rebuild the same board', () {
    for (final bank in [icelandic, english]) {
      final a = generateLaidOut(
        bank: bank,
        seed: 4242,
        layout: PuzzleLayout.medium9,
        difficulty: PlayDifficulty.medium,
      );
      final b = generateLaidOut(
        bank: bank,
        seed: 4242,
        layout: PuzzleLayout.medium9,
        difficulty: PlayDifficulty.medium,
      );
      expect(a.words.map((w) => w.answer).toList(), b.words.map((w) => w.answer).toList());
      expect(a.starters, b.starters);
    }
  });

  test('every layout and difficulty generates a covered solvable board in both languages', () {
    for (final bank in [icelandic, english]) {
      for (final layout in PuzzleLayout.values) {
        for (final difficulty in PlayDifficulty.values) {
          final puzzle = generateLaidOut(
            bank: bank,
            seed: 20261227,
            layout: layout,
            difficulty: difficulty,
          );
          expect(validatePuzzle(puzzle), isNull, reason: '${bank.language} ${layout.id} ${difficulty.id}');
          expect(campaignLevelProblem(puzzle, bank), isNull,
              reason: '${bank.language} ${layout.id} ${difficulty.id}');
          for (final pos in puzzle.letterCells) {
            final owners = puzzle.words.where(
              (w) => w.cells.any((c) => c[0] == pos[0] && c[1] == pos[1]),
            );
            expect(owners, isNotEmpty);
          }
        }
      }
    }
  });

  test('share code round trip keeps layout difficulty and seed', () {
    const code = ShareCode(
      seed: 500010,
      language: 'is',
      difficulty: 'expert',
      layout: '10x12',
    );
    final parsed = ShareCode.tryParse(code.encode());
    expect(parsed, isNotNull);
    expect(parsed!.seed, 500010);
    expect(parsed.difficulty, 'expert');
    expect(parsed.layout, '10x12');
    expect(parsed.strength, OpponentStrength.expert);
  });

  test('campaign progress from an older save still imports', () {
    final profile = Profile.fresh();
    profile.markCampaign(1, 1);
    profile.markCampaign(2, 3);
    final preview = BackupCodec().decode(BackupCodec().encode(profile));
    expect(preview.profile.levelDone(1, 1), isTrue);
    expect(preview.profile.levelDone(2, 3), isTrue);
    expect(preview.migrated, isFalse);

    final older = Profile.fromJson({
      'format': 'orvakross-save',
      'version': 0,
      'campaignDone': {
        '1': [1, 2],
      },
      'dailyStars': {'20261227': 3},
    });
    expect(older.levelDone(1, 1), isTrue);
    expect(older.levelDone(1, 2), isTrue);
    expect(older.dailyStars['20261227'], 3);
  });
}
