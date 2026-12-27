import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../core/game_config.dart';
import 'profile.dart';

class BackupPreview {
  BackupPreview({
    required this.version,
    required this.migrated,
    required this.theme,
    required this.uiLanguage,
    required this.puzzleLanguage,
    required this.campaignLevels,
    required this.dailyCount,
    required this.dailyStars,
    required this.gamesInProgress,
    required this.gamesPlayed,
    required this.awards,
    required this.achievements,
    required this.profile,
  });

  final int version;
  final bool migrated;
  final String theme;
  final String uiLanguage;
  final String puzzleLanguage;
  final int campaignLevels;
  final int dailyCount;
  final int dailyStars;
  final int gamesInProgress;
  final int gamesPlayed;
  final int awards;
  final int achievements;
  final Profile profile;
}

class BackupException implements Exception {
  BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Extra file stored beside the save. Used by local developer notes.
class BackupExtra {
  BackupExtra.string(this.name, String text)
      : bytes = Uint8List.fromList(utf8.encode(text));

  BackupExtra.bytes(this.name, this.bytes);

  final String name;
  final Uint8List bytes;
}

/// Builds and reads the local backup zip. Nothing is uploaded.
class BackupCodec {
  Uint8List encode(Profile profile, {List<BackupExtra> extras = const []}) {
    final save = profile.encode();
    final handoff = buildHandoff(profile);
    final archive = Archive()
      ..addFile(ArchiveFile.string('save.json', save))
      ..addFile(ArchiveFile.string('HANDOFF.md', handoff));
    for (final extra in extras) {
      archive.addFile(ArchiveFile.bytes(extra.name, extra.bytes));
    }
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  BackupPreview decode(Uint8List bytes) {
    Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw BackupException('not a zip');
    }
    final saveFile = archive.findFile('save.json');
    if (saveFile == null) throw BackupException('save.json missing');
    final raw = utf8.decode(saveFile.content);
    final json = jsonDecode(raw);
    if (json is! Map) throw BackupException('save.json is not an object');
    final map = Map<String, Object?>.from(json);
    if (map['format'] != 'orvakross-save') {
      throw BackupException('unknown save format');
    }
    final version = map['version'] as int? ?? -1;
    if (version < 0) throw BackupException('missing version');
    if (version > GameConfig.saveFormatVersion) {
      throw BackupException('save is newer than this app');
    }
    final profile = Profile.fromJson(map);
    final stars = profile.dailyStars.values.fold(0, (a, b) => a + b);
    return BackupPreview(
      version: version,
      migrated: version < GameConfig.saveFormatVersion,
      theme: profile.theme.name,
      uiLanguage: profile.uiLanguage,
      puzzleLanguage: profile.puzzleLanguage,
      campaignLevels: profile.campaignLevelsDone(),
      dailyCount: profile.dailyStars.length,
      dailyStars: stars,
      gamesInProgress: profile.games.where((g) => !g.finished).length,
      gamesPlayed: profile.stats['gamesPlayed'] ?? 0,
      awards: profile.awards.length,
      achievements: profile.achievements.length,
      profile: profile,
    );
  }
}

/// Plain-English handoff written from the real save. No personal data.
String buildHandoff(Profile profile) {
  final buf = StringBuffer();
  buf.writeln('# Örvakross handoff');
  buf.writeln();
  buf.writeln('App: ${GameConfig.appName}');
  buf.writeln('Version: ${GameConfig.appVersion}');
  buf.writeln('Build: ${GameConfig.buildNumber}');
  buf.writeln('Save format version: ${GameConfig.saveFormatVersion}');
  buf.writeln();
  buf.writeln('This zip is a local backup. It was not sent anywhere.');
  buf.writeln('Files: save.json (the save) and HANDOFF.md (this note).');
  buf.writeln('A developer build may also add files under dev/. Import ignores unknown files.');
  buf.writeln();
  buf.writeln('## How to import');
  buf.writeln();
  buf.writeln('1. Open the app.');
  buf.writeln('2. Go to Me, then Backup and codes (Afrit og kóðar).');
  buf.writeln('3. Tap Import (Flytja inn) and choose this zip.');
  buf.writeln('4. Read the preview. Confirm only if the current progress should be replaced.');
  buf.writeln('5. Older save versions are migrated before anything is overwritten.');
  buf.writeln();
  buf.writeln('## Save fields');
  buf.writeln();
  buf.writeln('- format: always orvakross-save.');
  buf.writeln('- version: save format. This build writes ${GameConfig.saveFormatVersion}.');
  buf.writeln('- appVersion, build: the app that wrote the file.');
  buf.writeln('- settings.theme: bright or warm.');
  buf.writeln('- settings.uiLanguage: is or en.');
  buf.writeln('- settings.puzzleLanguage: is or en.');
  buf.writeln('- settings.startScreen: home, daily, or me.');
  buf.writeln('- settings.tutorialDone: whether the short tutorial was finished or skipped.');
  buf.writeln('- campaign.completed: map of pack number to finished level numbers.');
  buf.writeln('- daily.stars: map of date YYYYMMDD to stars from 1 to 3.');
  buf.writeln('- daily.bestTimesMs: map of date YYYYMMDD to the best finish time in milliseconds.');
  buf.writeln('- daily.runs: map of date YYYYMMDD to a solo daily run, including the full puzzle, locked cells, rack, bag, pending tiles, elapsed time and hints.');
  buf.writeln('- stats: totals only. gamesPlayed, gamesWon, lettersPlaced, hintsUsed, quickMatches, campaignLevels, dailyFinished.');
  buf.writeln('- awards: daily dates finished with 3 stars, stored as daily-YYYYMMDD.');
  buf.writeln('- achievements: unlocked achievement ids.');
  buf.writeln('- games: matches still stored, including finished ones kept for resume until cleared.');
  buf.writeln('- games[].seed: the seed that rebuilds the puzzle.');
  buf.writeln('- games[].puzzle: the full generated board, so a resume does not depend on the word list.');
  buf.writeln('- games[].playerRack, opponentRack, bag: tiles with id and letter. Rack tiles also store slot, the fixed rack position from 0 to 4.');
  buf.writeln('- games[].locked: cells already scored, as col,row.');
  buf.writeln('- games[].pending: tiles placed but not submitted.');
  buf.writeln('- games[].playerScore, opponentScore, playerTurn, hintsLeft, turnNumber, finished.');
  buf.writeln('- games[].strength: easy, medium, or hard.');
  buf.writeln('- games[].mode: quick, campaign, or daily.');
  buf.writeln('- games[].pack, level, dailyKey: set when the mode needs them.');
  buf.writeln('- matchCounter: how many quick matches have been started. The next quick seed is 500000 + matchCounter * 10 + strengthIndex.');
  buf.writeln('- devMode: developer switch. Release builds ignore it and keep it off.');
  buf.writeln();
  buf.writeln('## Progress summary');
  buf.writeln();
  buf.writeln('Theme: ${profile.theme.name}');
  buf.writeln('Screen language: ${profile.uiLanguage}');
  buf.writeln('Puzzle language: ${profile.puzzleLanguage}');
  buf.writeln('Campaign levels finished: ${profile.campaignLevelsDone()} of ${GameConfig.campaignPacks * GameConfig.levelsPerPack}');
  for (var pack = 1; pack <= GameConfig.campaignPacks; pack++) {
    final levels = profile.campaignDone['$pack'] ?? const <int>[];
    buf.writeln('- Pack $pack: ${levels.length} of ${GameConfig.levelsPerPack} finished${levels.isEmpty ? '' : ' (${levels.join(', ')})'}');
  }
  final starTotal = profile.dailyStars.values.fold(0, (a, b) => a + b);
  buf.writeln('Daily puzzles finished: ${profile.dailyProgress.finishedKeys(profile.dailyStars).length}');
  buf.writeln('Daily stars: $starTotal');
  buf.writeln('Daily streak today: ${profile.dailyProgress.streakOn(DateTime.now(), profile.dailyStars)}');
  final bestDates = profile.dailyProgress.bestTimesMs.keys.toList()..sort();
  for (final date in bestDates) {
    buf.writeln('- Daily $date best time ms: ${profile.dailyProgress.bestTimesMs[date]}');
  }
  final dates = profile.dailyStars.keys.toList()..sort();
  for (final date in dates) {
    buf.writeln('- Daily $date: ${profile.dailyStars[date]} stars, seed $date');
  }
  buf.writeln('Awards: ${profile.awards.length}');
  buf.writeln('Achievements: ${profile.achievements.isEmpty ? 'none' : profile.achievements.join(', ')}');
  buf.writeln();
  buf.writeln('## In-progress games');
  buf.writeln();
  final open = profile.games.where((g) => !g.finished).toList();
  if (open.isEmpty) {
    buf.writeln('None.');
  } else {
    for (final game in open) {
      buf.writeln(
        '- ${game.id}: mode ${game.mode.name}, seed ${game.seed}, language ${game.puzzle.language}, '
        'score ${game.playerScore}-${game.opponentScore}, turn ${game.turnNumber}, '
        'strength ${game.strength.name}'
        '${game.pack == null ? '' : ', pack ${game.pack} level ${game.level}'}'
        '${game.dailyKey == null ? '' : ', daily ${game.dailyKey}'}',
      );
    }
  }
  buf.writeln();
  buf.writeln('## Seeds');
  buf.writeln();
  buf.writeln('- Daily seed is the date as YYYYMMDD.');
  buf.writeln('- Campaign seed is 100000 + pack * 1000 + level * 17 + pack * level. Pack and level are 1-based.');
  buf.writeln('- Quick seed is 500000 + matchCounter * 10 + strengthIndex, with easy 0, medium 1, hard 2.');
  buf.writeln('- The same seed, language, grid size, and word list rebuild the same puzzle.');
  buf.writeln();
  buf.writeln('## How to extend or migrate the format');
  buf.writeln();
  buf.writeln('- Raise save format version only when the shape of save.json changes.');
  buf.writeln('- Keep reading every older version. Add a branch in migrateSave for each old version.');
  buf.writeln('- Version 0 stored theme, languages, campaignDone, dailyStars, and games at the top level. Version 1 nests settings, campaign, and daily.');
  buf.writeln('- Do not rename seed formulas without a migration note. Saved games also store the full puzzle.');
  buf.writeln('- Add new fields with defaults so an older app can ignore them, or bump the version if an older app must refuse the file.');
  buf.writeln('- HANDOFF.md is generated at export time from the save. Update buildHandoff when fields change.');
  buf.writeln('- Do not put names, paths, or other personal data in the zip.');
  return buf.toString();
}
