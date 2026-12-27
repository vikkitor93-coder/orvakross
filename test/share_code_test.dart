import 'package:flutter_test/flutter_test.dart';
import 'package:orvakross/core/game_config.dart';
import 'package:orvakross/puzzle/puzzle.dart';
import 'package:orvakross/quick/puzzle_source.dart';
import 'package:orvakross/quick/quick_match.dart';
import 'package:orvakross/quick/share_code.dart';
import 'package:orvakross/quick/test_puzzle_source.dart';
import 'package:orvakross/quick/test_words.dart';

void main() {
  const source = TestPuzzleSource();

  test('share code round-trip keeps seed, language and difficulty', () {
    const samples = [
      ShareCode(seed: 0, language: 'is', difficulty: 'easy'),
      ShareCode(seed: 500010, language: 'is', difficulty: 'medium'),
      ShareCode(seed: 4242, language: 'en', difficulty: 'hard'),
      ShareCode(seed: 20261227, language: 'en', difficulty: 'easy'),
    ];
    for (final sample in samples) {
      final encoded = sample.encode();
      expect(encoded.split('-'), hasLength(6));
      final parsed = ShareCode.tryParse(encoded);
      expect(parsed, isNotNull, reason: encoded);
      expect(parsed!.seed, sample.seed);
      expect(parsed.language, sample.language);
      expect(parsed.difficulty, sample.difficulty);
      expect(parsed.layout, sample.layout);
      expect(ShareCode.tryParse(encoded.toLowerCase())!.seed, sample.seed);
      expect(ShareCode.tryParse('  ${encoded.replaceAll('-', ' - ')}  ')!.difficulty,
          sample.difficulty);
    }
  });

  test('checksum rejects a changed seed, language, difficulty or check token', () {
    const code = ShareCode(seed: 500010, language: 'is', difficulty: 'medium');
    final encoded = code.encode();
    final parts = encoded.split('-');
    expect(ShareCode.tryParse(encoded), isNotNull);

    expect(ShareCode.tryParse('2-EN-${parts[2]}-${parts[3]}-${parts[4]}-${parts[5]}'), isNull);
    expect(ShareCode.tryParse('${parts[0]}-${parts[1]}-H-${parts[3]}-${parts[4]}-${parts[5]}'), isNull);
    expect(ShareCode.tryParse('${parts[0]}-${parts[1]}-${parts[2]}-S7-${parts[4]}-${parts[5]}'), isNull);
    expect(ShareCode.tryParse('${parts[0]}-${parts[1]}-${parts[2]}-${parts[3]}-500011-${parts[5]}'), isNull);

    final badCheck = parts[5] == '00' ? '11' : '00';
    expect(
      ShareCode.tryParse('${parts[0]}-${parts[1]}-${parts[2]}-${parts[3]}-${parts[4]}-$badCheck'),
      isNull,
    );
    expect(ShareCode.tryParse('not-a-code'), isNull);
    expect(ShareCode.tryParse(''), isNull);
  });

  test('checksum token changes when any field changes', () {
    final base = checksumToken('is', 'medium', 500010, layout: 'M9');
    expect(checksumToken('en', 'medium', 500010, layout: 'M9'), isNot(base));
    expect(checksumToken('is', 'hard', 500010, layout: 'M9'), isNot(base));
    expect(checksumToken('is', 'medium', 500011, layout: 'M9'), isNot(base));
    expect(checksumToken('is', 'medium', 500010, layout: 'S7'), isNot(base));
    expect(checksumToken('is', 'medium', 500010, layout: 'M9'), base);
  });

  test('the same share code rebuilds the same puzzle', () {
    final code = ShareCode.tryParse(
      const ShareCode(seed: 4242, language: 'is', difficulty: 'hard').encode(),
    )!;
    final a = source.generate(seed: code.seed, language: code.language, difficulty: code.difficulty);
    final b = source.generate(seed: code.seed, language: code.language, difficulty: code.difficulty);
    expect(validatePuzzle(a), isNull);
    expect(a.language, 'is');
    expect(a.seed, 4242);
    expect(a.words.map((w) => w.answer).toList(), b.words.map((w) => w.answer).toList());
    expect(a.starters, b.starters);
    expect(
      [for (final cell in a.cells) cell.solution],
      [for (final cell in b.cells) cell.solution],
    );

    final otherPhone = startMatchFromShareCode(source: source, code: code);
    expect(otherPhone.puzzle.words.map((w) => w.answer).toList(),
        a.words.map((w) => w.answer).toList());
    expect(otherPhone.strength, OpponentStrength.hard);
    expect(otherPhone.playerTurn, isTrue);
    expect(otherPhone.pending, isEmpty);
  });

  test('language and difficulty change the generated board or starters', () {
    final icelandic = source.generate(seed: 99, language: 'is', difficulty: 'easy');
    final english = source.generate(seed: 99, language: 'en', difficulty: 'easy');
    expect(icelandic.language, 'is');
    expect(english.language, 'en');
    expect(
      icelandic.words.map((w) => w.answer).join(),
      isNot(english.words.map((w) => w.answer).join()),
    );

    final easy = source.generate(seed: 99, language: 'is', difficulty: 'easy');
    final hard = source.generate(seed: 99, language: 'is', difficulty: 'hard');
    expect(easy.starters.length, greaterThan(hard.starters.length));
  });

  test('tiny word lists stay short and only hold three-letter answers', () {
    expect(icelandicTestWords.length, lessThan(160));
    expect(englishTestWords.length, lessThan(160));
    expect(testWordBank('is').ofLength(3, 1).length, greaterThanOrEqualTo(8));
    expect(testWordBank('en').ofLength(3, 1).length, greaterThanOrEqualTo(8));
    for (final word in [...icelandicTestWords, ...englishTestWords]) {
      expect(word.word.length, 3);
      expect(word.clue, isNotEmpty);
    }
  });

  test('PuzzleSource.generate rejects unknown language or difficulty', () {
    expect(
      () => source.generate(seed: 1, language: 'de', difficulty: 'easy'),
      throwsArgumentError,
    );
    expect(
      () => source.generate(seed: 1, language: 'is', difficulty: 'impossible'),
      throwsArgumentError,
    );
    expect(isPuzzleLanguage('is'), isTrue);
    expect(isPuzzleDifficulty('medium'), isTrue);
  });
}
