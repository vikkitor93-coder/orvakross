import 'dart:convert';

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
        difficulty: json['difficulty'] as int? ?? 1,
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

  static WordBank parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    final list = (json['words'] as List)
        .map((e) => WordEntry.fromJson(Map<String, Object?>.from(e as Map)))
        .where((w) => w.word.length >= 3 && w.clues.isNotEmpty)
        .toList();
    return WordBank(json['language'] as String? ?? '', list);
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
}
