import 'dart:io';

import '../core/error_log.dart';
import '../core/game_config.dart';
import '../core/strings.dart';
import '../game/match.dart';

import '../game/opponent.dart';
import '../game/scoring.dart';
import '../puzzle/generator.dart';
import '../puzzle/puzzle.dart';
import '../puzzle/word_bank.dart';
import '../save/backup.dart';
import '../save/profile.dart';
import '../theme/app_theme.dart';
import 'dev_capture.dart';
import 'dev_export.dart';
import 'dev_gate.dart';
import 'dev_notes.dart';
import 'dev_scenes.dart';
import 'dev_store.dart';

class SelfTestResult {
  SelfTestResult(this.name, this.passed, [this.detail]);

  final String name;
  final bool passed;
  final String? detail;
}

/// In-app checks. They use their own data and do not change the live save.
class DevSelfTests {
  DevSelfTests({
    this.icelandic,
    this.english,
    DevStore? store,
  }) : store = store ?? DevStore.instance;

  final WordBank? icelandic;
  final WordBank? english;
  final DevStore store;

  Future<List<SelfTestResult>> run() async {
    final results = <SelfTestResult>[];
    Future<void> check(String name, Future<void> Function() body) async {
      try {
        await body();
        results.add(SelfTestResult(name, true));
      } catch (e) {
        results.add(SelfTestResult(name, false, e.toString()));
      }
    }

    await check('strings share the same keys', () async {
      final isKeys = S(UiLanguage.isLang);
      final enKeys = S(UiLanguage.en);
      for (final key in _knownStringKeys) {
        if (isKeys(key) == key) {
          throw StateError('missing Icelandic string $key');
        }
        if (enKeys(key) == key) {
          throw StateError('missing English string $key');
        }
      }
    });

    await check('seed formulas stay stable', () async {
      if (GameConfig.dailySeed(DateTime(2026, 12, 27)) != 20261227) {
        throw StateError('daily seed');
      }
      if (GameConfig.campaignSeed(1, 1) != 101018) {
        throw StateError('campaign seed');
      }
      if (GameConfig.quickMatchSeed(1, 0) != 500010) {
        throw StateError('quick seed');
      }
    });

    await check('wrong letter is rejected', () async {
      final match = MatchState.start(
        id: 'self-tile',
        mode: MatchMode.quick,
        seed: 7,
        puzzle: tinySelfTestPuzzle(),
        strength: OpponentStrength.easy,
      );
      final empty = match.puzzle.letterCells.firstWhere(
        (p) => !match.isLocked(p[0], p[1]),
      );
      final needed = match.puzzle.cellAt(empty[0], empty[1]).solution!;
      if (match.playerRack.every((t) => t.letter != needed)) {
        final tile = match.playerRack.first;
        match.playerRack[0] = Tile(tile.id, needed, tile.slot);
      }
      if (match.playerRack.every((t) => t.letter == needed) && match.playerRack.length > 1) {
        final tile = match.playerRack[1];
        match.playerRack[1] = Tile(tile.id, needed == 'A' ? 'B' : 'A', tile.slot);
      }
      final wrong = match.playerRack.where((t) => t.letter != needed);
      if (wrong.isNotEmpty) {
        if (match.placeFromRack(wrong.first.id, empty[0], empty[1])) {
          throw StateError('wrong letter was accepted');
        }
      }
      final right = match.playerRack.firstWhere((t) => t.letter == needed);
      if (!match.placeFromRack(right.id, empty[0], empty[1])) {
        throw StateError('correct letter was rejected');
      }
    });

    await check('scoring counts a finished word', () async {
      final result = scoreTurn(
        puzzle: tinySelfTestPuzzle(),
        lockedBefore: {'1,1'},
        placed: [
          [2, 1],
          [3, 1],
        ],
        rackSizeBefore: 5,
      );
      if (!result.completedWords.contains('ABC')) {
        throw StateError('word ABC was not scored');
      }
    });

    await check('computer plans only legal tiles', () async {
      final match = MatchState.start(
        id: 'self-ai',
        mode: MatchMode.quick,
        seed: 11,
        puzzle: tinySelfTestPuzzle(),
        strength: OpponentStrength.hard,
      );
      match.pass();
      final plan = ComputerOpponent().plan(match);
      if (plan.isEmpty) throw StateError('empty plan');
      for (final move in plan) {
        if (move.tileId == null) continue;
        final tile = match.opponentRack.firstWhere((t) => t.id == move.tileId);
        if (match.puzzle.cellAt(move.col!, move.row!).solution != tile.letter) {
          throw StateError('illegal computer tile');
        }
      }
    });

    await check('backup round trip keeps progress', () async {
      final profile = Profile.fresh()
        ..theme = AppThemeId.warm
        ..uiLanguage = 'en'
        ..tutorialDone = true
        ..matchCounter = 2;
      profile.markCampaign(1, 1);
      final zip = BackupCodec().encode(profile);
      final preview = BackupCodec().decode(zip);
      if (preview.profile.theme != AppThemeId.warm) {
        throw StateError('theme lost');
      }
      if (!preview.profile.levelDone(1, 1)) {
        throw StateError('campaign lost');
      }
    });

    await check('unlock needs seven taps', () async {
      final unlock = DevUnlock();
      for (var i = 0; i < 6; i++) {
        if (unlock.tap()) throw StateError('opened too early');
      }
      if (!unlock.tap()) throw StateError('seventh tap did not open');
    });

    await check('near-finished scene leaves few open cells', () async {
      final match = nearFinishedMatch(tinySelfTestPuzzle());
      final open = emptyLetterCount(match);
      if (open < 1 || open > 2) {
        throw StateError('open cells: $open');
      }
    });

    await check('empty rack scene has no player tiles', () async {
      final match = emptyRackMatch(tinySelfTestPuzzle());
      if (match.playerRack.isNotEmpty) {
        throw StateError('rack still has tiles');
      }
    });

    await check('notes stay on the device and round-trip', () async {
      final notes = DevNotes(store: store);
      await notes.load();
      final before = notes.notes.length;
      await notes.add(
        text: 'self-test note',
        x: 12,
        y: 34,
        width: 100,
        height: 200,
      );
      final again = DevNotes(store: store);
      await again.load();
      if (!again.notes.any((n) => n.text == 'self-test note')) {
        throw StateError('note was not saved');
      }
      again.notes.removeWhere((n) => n.text == 'self-test note');
      await again.save();
      if (again.notes.length != before) {
        throw StateError('note cleanup failed');
      }
    });

    await check('capture metadata round-trips', () async {
      final captures = DevCaptures(store: store);
      await captures.load();
      await captures.captureNow(profile: Profile.fresh(), picture: null);
      final again = DevCaptures(store: store);
      await again.load();
      if (again.captures.isEmpty) throw StateError('capture missing');
    });

    await check('error log keeps an entry', () async {
      final log = ErrorLog();
      log.add('self-test error', StackTrace.current);
      if (log.entries.isEmpty) throw StateError('error not stored');
      log.clear();
      if (log.entries.isNotEmpty) throw StateError('error log not cleared');
    });

    await check('export zip includes notes', () async {
      final notes = DevNotes(store: store);
      await notes.load();
      await notes.add(
        text: 'zip-note',
        x: 1,
        y: 2,
        width: 3,
        height: 4,
      );
      final extras = await DevExport(store: store).extras();
      final zip = BackupCodec().encode(Profile.fresh(), extras: extras);
      final names = DevExport.fileNames(zip);
      if (!names.contains('dev/notes.json')) {
        throw StateError('notes missing from zip: $names');
      }
      notes.notes.removeWhere((n) => n.text == 'zip-note');
      await notes.save();
    });

    final banks = <WordBank>[
      ?icelandic,
      ?english,
    ];
    if (banks.isEmpty) {
      try {
        banks.add(WordBank.parse(File('assets/words/is.json').readAsStringSync()));
        banks.add(WordBank.parse(File('assets/words/en.json').readAsStringSync()));
      } catch (_) {}
    }
    if (banks.isNotEmpty) {
      await check('same seed builds the same puzzle', () async {
        final a = generateQuick(banks.first, 4242);
        final b = generateQuick(banks.first, 4242);
        if (a.words.map((w) => w.answer).join() != b.words.map((w) => w.answer).join()) {
          throw StateError('puzzles differ');
        }
      });
      await check('generated letters cross correctly', () async {
        for (final bank in banks) {
          final puzzle = generateDaily(bank, DateTime(2026, 12, 27));
          final problem = validatePuzzle(puzzle);
          if (problem != null) throw StateError(problem);
        }
      });
    }

    return results;
  }
}

Puzzle tinySelfTestPuzzle() {
  final cells = <PuzzleCell>[
    PuzzleCell.block(),
    PuzzleCell.clue([const ClueText(dir: ArrowDir.down, text: 'A')]),
    PuzzleCell.clue([const ClueText(dir: ArrowDir.down, text: 'B')]),
    PuzzleCell.clue([const ClueText(dir: ArrowDir.down, text: 'C')]),
    PuzzleCell.clue([const ClueText(dir: ArrowDir.right, text: 'R')]),
    PuzzleCell.letter('A'),
    PuzzleCell.letter('B'),
    PuzzleCell.letter('C'),
    PuzzleCell.block(),
    PuzzleCell.letter('D'),
    PuzzleCell.letter('E'),
    PuzzleCell.letter('F'),
    PuzzleCell.block(),
    PuzzleCell.letter('G'),
    PuzzleCell.letter('H'),
    PuzzleCell.letter('I'),
  ];
  return Puzzle(
    id: 'tiny',
    seed: 1,
    language: 'en',
    cols: 4,
    rows: 4,
    cells: cells,
    words: [
      WordSlot(answer: 'ABC', clue: 'R', dir: ArrowDir.right, cells: [
        [1, 1],
        [2, 1],
        [3, 1],
      ]),
      WordSlot(answer: 'DEF', clue: 'R', dir: ArrowDir.right, cells: [
        [1, 2],
        [2, 2],
        [3, 2],
      ]),
      WordSlot(answer: 'GHI', clue: 'R', dir: ArrowDir.right, cells: [
        [1, 3],
        [2, 3],
        [3, 3],
      ]),
      WordSlot(answer: 'ADG', clue: 'A', dir: ArrowDir.down, cells: [
        [1, 1],
        [1, 2],
        [1, 3],
      ]),
      WordSlot(answer: 'BEH', clue: 'B', dir: ArrowDir.down, cells: [
        [2, 1],
        [2, 2],
        [2, 3],
      ]),
      WordSlot(answer: 'CFI', clue: 'C', dir: ArrowDir.down, cells: [
        [3, 1],
        [3, 2],
        [3, 3],
      ]),
    ],
    starters: [
      [1, 1],
    ],
  );
}

const _knownStringKeys = [
  'appName',
  'home',
  'settings',
  'version',
  'devTitle',
  'devScenes',
  'devNotes',
  'devCapture',
  'devErrors',
  'devSelfTests',
];
