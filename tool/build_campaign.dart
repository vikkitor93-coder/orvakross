import 'dart:convert';
import 'dart:io';

// gzip is provided by dart:io.

import 'package:orvakross/core/game_config.dart';
import 'package:orvakross/puzzle/campaign.dart';
import 'package:orvakross/puzzle/word_bank.dart';

/// Builds the shipped campaign boards from the compact word banks.
/// The same seeds always rebuild the same levels.
void main() {
  for (final lang in ['is', 'en']) {
    final bank = WordBank.parseBytes(
      File('assets/words/$lang.json.gz').readAsBytesSync(),
    );
    final levels = <Map<String, Object?>>[];
    for (final item in campaignCatalog(lang)) {
      final puzzle = generateCampaignLevel(bank, item.pack, item.level);
      final problem = campaignLevelProblem(puzzle, bank);
      if (problem != null) {
        throw StateError('$lang ${item.pack}-${item.level}: $problem');
      }
      levels.add({
        'pack': item.pack,
        'level': item.level,
        'seed': item.seed,
        'puzzle': puzzle.toJson(),
      });
      stdout.writeln('built $lang ${item.pack}-${item.level}');
    }
    final payload = {
      'format': 'orvakross-campaign-boards',
      'version': 1,
      'language': lang,
      'packs': GameConfig.campaignPacks,
      'levelsPerPack': GameConfig.levelsPerPack,
      'levels': levels,
    };
    final raw = utf8.encode(jsonEncode(payload));
    final out = File('assets/campaign/$lang.json.gz');
    out.writeAsBytesSync(gzip.encode(raw));
    stdout.writeln(
      '${out.path}: ${levels.length} levels, json ${raw.length} bytes, gzip ${out.lengthSync()} bytes',
    );
  }
}
