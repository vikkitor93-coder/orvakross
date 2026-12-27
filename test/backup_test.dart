import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orvakross/core/game_config.dart';
import 'package:orvakross/game/match.dart';
import 'package:orvakross/save/backup.dart';
import 'package:orvakross/save/profile.dart';
import 'package:orvakross/theme/app_theme.dart';

import 'game_test.dart';

void main() {
  test('export then import restores the same progress', () {
    final profile = Profile.fresh()
      ..theme = AppThemeId.warm
      ..uiLanguage = 'en'
      ..puzzleLanguage = 'is'
      ..tutorialDone = true
      ..matchCounter = 4;
    profile.markCampaign(1, 1);
    profile.markCampaign(1, 2);
    profile.markDaily('20261227', 3);
    profile.stats['gamesPlayed'] = 3;
    profile.stats['gamesWon'] = 2;
    profile.achievements.add('first-win');
    profile.games.add(
      MatchState.start(
        id: 'open-quick',
        mode: MatchMode.quick,
        seed: 500010,
        puzzle: tinyPuzzle(),
        strength: OpponentStrength.medium,
      ),
    );

    final zip = BackupCodec().encode(profile);
    final preview = BackupCodec().decode(zip);
    expect(preview.migrated, isFalse);
    expect(preview.profile.theme, AppThemeId.warm);
    expect(preview.profile.uiLanguage, 'en');
    expect(preview.profile.levelDone(1, 2), isTrue);
    expect(preview.profile.dailyStars['20261227'], 3);
    expect(preview.profile.stats['gamesWon'], 2);
    expect(preview.profile.achievements, contains('first-win'));
    expect(preview.profile.awards, contains('daily-20261227'));
    expect(preview.profile.matchCounter, 4);
    expect(preview.gamesInProgress, 1);
    expect(preview.gamesPlayed, 3);
    expect(preview.profile.games.single.seed, 500010);
    expect(preview.profile.games.single.finished, isFalse);
  });

  test('older save version 0 migrates on import', () {
    final old = {
      'format': 'orvakross-save',
      'version': 0,
      'theme': 'warm',
      'uiLanguage': 'en',
      'language': 'en',
      'tutorialDone': true,
      'campaignDone': {
        '2': [1, 2],
      },
      'dailyStars': {'20260101': 2},
      'stats': {'gamesPlayed': 5},
      'awards': ['daily-20260101'],
      'achievements': ['first-game'],
      'games': [],
      'matchCounter': 3,
    };
    final archive = Archive()
      ..addFile(ArchiveFile.string('save.json', jsonEncode(old)))
      ..addFile(ArchiveFile.string('HANDOFF.md', 'old'));
    final zip = Uint8List.fromList(ZipEncoder().encode(archive));
    final preview = BackupCodec().decode(zip);
    expect(preview.version, 0);
    expect(preview.migrated, isTrue);
    expect(preview.profile.theme, AppThemeId.warm);
    expect(preview.profile.puzzleLanguage, 'en');
    expect(preview.profile.levelDone(2, 2), isTrue);
    expect(preview.profile.dailyStars['20260101'], 2);
    expect(preview.profile.matchCounter, 3);
    expect(preview.profile.toJson()['version'], 1);
  });

  test('HANDOFF.md describes the save and the current progress', () {
    final profile = Profile.fresh();
    profile.markCampaign(1, 1);
    profile.markDaily('20261226', 2);
    profile.games.add(
      MatchState.start(
        id: 'open-quick',
        mode: MatchMode.quick,
        seed: 500020,
        puzzle: tinyPuzzle(),
        strength: OpponentStrength.hard,
      ),
    );
    final zip = BackupCodec().encode(profile);
    final archive = ZipDecoder().decodeBytes(zip);
    final handoff = utf8.decode(archive.findFile('HANDOFF.md')!.content);
    expect(handoff, contains('Örvakross'));
    expect(handoff, contains('Save format version: 1'));
    expect(handoff, contains('campaign.completed'));
    expect(handoff, contains('daily.stars'));
    expect(handoff, contains('Pack 1: 1 of 10'));
    expect(handoff, contains('Daily 20261226: 2 stars, seed 20261226'));
    expect(handoff, contains('seed 500020'));
    expect(handoff, contains('How to import'));
    expect(handoff, contains('How to extend or migrate'));
    expect(handoff, contains('Daily seed is the date as YYYYMMDD'));
    expect(handoff, contains('slot, the fixed rack position'));
    expect(archive.findFile('save.json'), isNotNull);
  });

  test('invalid zip is rejected', () {
    expect(
      () => BackupCodec().decode(Uint8List.fromList([1, 2, 3, 4])),
      throwsA(isA<BackupException>()),
    );
  });

  test('a newer save version is rejected', () {
    final archive = Archive()
      ..addFile(
        ArchiveFile.string(
          'save.json',
          jsonEncode({
            'format': 'orvakross-save',
            'version': 99,
            'settings': {'theme': 'bright'},
          }),
        ),
      );
    final zip = Uint8List.fromList(ZipEncoder().encode(archive));
    expect(() => BackupCodec().decode(zip), throwsA(isA<BackupException>()));
  });
}
