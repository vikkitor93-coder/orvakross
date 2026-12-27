import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:orvakross/core/game_config.dart';
import 'package:orvakross/puzzle/campaign.dart';
import 'package:orvakross/puzzle/clue_filter.dart';
import 'package:orvakross/puzzle/puzzle.dart';
import 'package:orvakross/puzzle/word_bank.dart';
import 'package:orvakross/save/backup.dart';
import 'package:orvakross/save/profile.dart';

void main() {
  late WordBank icelandic;
  late WordBank english;
  late Map<String, Puzzle> icelandicBoards;
  late Map<String, Puzzle> englishBoards;

  setUpAll(() {
    icelandic = WordBank.parseBytes(File('assets/words/is.json.gz').readAsBytesSync());
    english = WordBank.parseBytes(File('assets/words/en.json.gz').readAsBytesSync());
    icelandicBoards = parseCampaignBoards(File('assets/campaign/is.json.gz').readAsBytesSync());
    englishBoards = parseCampaignBoards(File('assets/campaign/en.json.gz').readAsBytesSync());
  });

  test('campaign catalog lists 100 levels per language', () {
    expect(campaignCatalog('is'), hasLength(100));
    expect(campaignCatalog('en'), hasLength(100));
    expect(campaignCatalog('is').first.seed, GameConfig.campaignSeed(1, 1));
    expect(campaignCatalog('is').last.seed, GameConfig.campaignSeed(10, 10));
  });

  test('same campaign seed builds the same puzzle', () {
    for (final bank in [icelandic, english]) {
      final a = generateCampaignLevel(bank, 3, 4);
      final b = generateCampaignLevel(bank, 3, 4);
      expect(a.words.map((w) => w.answer).toList(), b.words.map((w) => w.answer).toList());
      expect(a.words.map((w) => w.clue).toList(), b.words.map((w) => w.clue).toList());
      expect(a.starters, b.starters);
      expect(a.seed, GameConfig.campaignSeed(3, 4));
    }
  });

  test('every campaign level is valid and solvable in both languages', () {
    for (final bank in [icelandic, english]) {
      final boards = bank.language == 'en' ? englishBoards : icelandicBoards;
      expect(boards, hasLength(100));
      for (final item in campaignCatalog(bank.language)) {
        final puzzle = campaignBoard(boards, item.pack, item.level);
        expect(
          campaignLevelProblem(puzzle, bank),
          isNull,
          reason: '${bank.language} pack ${item.pack} level ${item.level}',
        );
        expect(puzzle.seed, item.seed);
        final spec = packSpec(item.pack);
        for (final word in puzzle.words) {
          expect(isFunctionWord(word.answer, bank.language), isFalse);
          expect(isVagueClue(word.clue, bank.language, word.answer), isFalse);
          final entry = bank.lookup(word.answer);
          expect(entry, isNotNull);
          expect(entry!.difficulty, lessThanOrEqualTo(spec.maxDifficulty));
        }
      }
    }
  });

  test('shipped campaign boards match the seeded generator', () {
    for (final bank in [icelandic, english]) {
      final boards = bank.language == 'en' ? englishBoards : icelandicBoards;
      for (final item in [
        campaignCatalog(bank.language).first,
        campaignCatalog(bank.language)[44],
        campaignCatalog(bank.language).last,
      ]) {
        final generated = generateCampaignLevel(bank, item.pack, item.level);
        final shipped = campaignBoard(boards, item.pack, item.level);
        expect(
          shipped.words.map((w) => w.answer).toList(),
          generated.words.map((w) => w.answer).toList(),
        );
        expect(shipped.starters, generated.starters);
      }
    }
  });

  test('early packs stay on easier tiers than the last pack', () {
    final early = generateCampaign(icelandic, 1, 1);
    final late = generateCampaign(icelandic, 10, 10);
    final earlyMax = early.words
        .map((w) => icelandic.lookup(w.answer)!.difficulty)
        .reduce((a, b) => a > b ? a : b);
    expect(early.difficulty, 'easy');
    expect(earlyMax, lessThanOrEqualTo(4));
    final mid = generateCampaign(icelandic, 5, 1);
    final midMax = mid.words
        .map((w) => icelandic.lookup(w.answer)!.difficulty)
        .reduce((a, b) => a > b ? a : b);
    expect(mid.difficulty, 'hard');
    expect(midMax, lessThanOrEqualTo(4));
    expect(late.difficulty, 'expert');
    expect(late.cols * late.rows, greaterThan(early.cols * early.rows));
  });

  test('function words and QUALITY vague clues stay out of the banks', () {
    expect(icelandic.lookup('EKKI'), isNull);
    expect(english.lookup('THE'), isNull);
    expect(english.lookup('AND'), isNull);
    for (final bank in [icelandic, english]) {
      for (final entry in bank.words) {
        expect(isFunctionWord(entry.word, bank.language), isFalse);
        expect(entry.clues, isNotEmpty);
        for (final clue in entry.clues) {
          expect(isVagueClue(clue, bank.language, entry.word), isFalse);
        }
      }
    }
  });

  test('campaign progress survives export and import', () {
    final profile = Profile.fresh();
    profile.markCampaign(1, 1);
    profile.markCampaign(1, 2);
    profile.markCampaign(2, 1);
    final preview = BackupCodec().decode(BackupCodec().encode(profile));
    expect(preview.profile.levelDone(1, 1), isTrue);
    expect(preview.profile.levelDone(1, 2), isTrue);
    expect(preview.profile.levelDone(2, 1), isTrue);
    expect(preview.profile.campaignLevelsDone(), 3);
    expect(preview.campaignLevels, 3);
  });
}
