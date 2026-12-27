import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'clue_filter.dart';

class WordEntry {
  WordEntry({
    required this.word,
    required this.clues,
    required this.difficulty,
    this.pictureId,
  });

  final String word;
  final List<String> clues;
  final int difficulty;
  final String? pictureId;

  static WordEntry fromJson(Map<String, Object?> json) => WordEntry(
        word: (json['word'] as String).toUpperCase(),
        clues: ((json['clues'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        difficulty: json['difficulty'] as int? ?? json['tier'] as int? ?? 1,
        pictureId: json['pictureId'] as String?,
      );
}

class WordBank {
  WordBank(this.language, this.words) {
    for (final entry in words) {
      _byWord[entry.word] = entry;
    }
  }

  final String language;
  final List<WordEntry> words;
  final Map<String, WordEntry> _byWord = {};
  final Map<String, List<WordEntry>> _lengthCache = {};

  WordEntry? lookup(String word) => _byWord[word.toUpperCase()];

  static WordBank parseBytes(Uint8List bytes) {
    final decoded = _maybeGunzip(bytes);
    return parse(utf8.decode(decoded));
  }

  static WordBank parse(String source) {
    final json = jsonDecode(source);
    late final String language;
    late final List<dynamic> rawWords;
    if (json is List) {
      language = json.isEmpty
          ? ''
          : (Map<String, Object?>.from(json.first as Map)['lang'] as String? ??
              '');
      rawWords = json;
    } else {
      final map = Map<String, dynamic>.from(json as Map);
      language = map['language'] as String? ?? '';
      rawWords = map['words'] as List;
    }
    final list = rawWords
        .map((e) => WordEntry.fromJson(Map<String, Object?>.from(e as Map)))
        .map((entry) {
          final clues = usableClues(entry.clues, language, entry.word);
          return WordEntry(
            word: entry.word,
            clues: clues,
            difficulty: entry.difficulty,
            pictureId: entry.pictureId,
          );
        })
        .where(
          (w) =>
              w.word.length >= 3 &&
              w.clues.isNotEmpty &&
              !isFunctionWord(w.word, language),
        )
        .toList();
    return WordBank(language, list);
  }

  List<WordEntry> ofLength(int length, int maxDifficulty) {
    final key = '$length:$maxDifficulty';
    return _lengthCache.putIfAbsent(
      key,
      () => words
          .where((w) => w.word.length == length && w.difficulty <= maxDifficulty)
          .toList(),
    );
  }

  List<WordEntry> ofLengthRange(int minLength, int maxLength, int maxDifficulty) {
    return [
      for (var length = minLength; length <= maxLength; length++)
        ...ofLength(length, maxDifficulty),
    ];
  }
}

Uint8List _maybeGunzip(Uint8List bytes) {
  if (bytes.length >= 2 && bytes[0] == 0x1f && bytes[1] == 0x8b) {
    return Uint8List.fromList(GZipDecoder().decodeBytes(bytes));
  }
  return bytes;
}
