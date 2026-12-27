import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orvakross/app_state.dart';
import 'package:orvakross/core/game_config.dart';
import 'package:orvakross/daily/daily_progress.dart';
import 'package:orvakross/daily/daily_run.dart';
import 'package:orvakross/daily/daily_seed.dart';
import 'package:orvakross/daily/daily_streak.dart';
import 'package:orvakross/daily/test_puzzle_source.dart';
import 'package:orvakross/puzzle/puzzle.dart';
import 'package:orvakross/save/backup.dart';
import 'package:orvakross/save/profile.dart';
import 'package:orvakross/ui/daily_screen.dart';


void main() {
  test('date-to-seed is YYYYMMDD and matches GameConfig', () {
    expect(dailySeedFromDate(DateTime(2026, 12, 27)), 20261227);
    expect(dailySeedFromDate(DateTime(2026, 1, 2)), 20260102);
    expect(dailyDateKey(DateTime(2026, 12, 27, 23, 59)), '20261227');
    expect(dailySeedFromDate(DateTime(2026, 12, 27)), GameConfig.dailySeed(DateTime(2026, 12, 27)));
  });

  test('the same calendar day always gives the same seed', () {
    final morning = DateTime(2026, 12, 27, 0, 1);
    final evening = DateTime(2026, 12, 27, 23, 58);
    expect(dailySeedFromDate(morning), dailySeedFromDate(evening));
    expect(dailySeedFromDate(DateTime(2026, 12, 27)), isNot(dailySeedFromDate(DateTime(2026, 12, 28))));
  });

  test('dailySeedFromDate ignores the clock and stays deterministic', () {
    final seeds = <int>{
      for (var hour = 0; hour < 24; hour++) dailySeedFromDate(DateTime(2026, 3, 9, hour, 15)),
    };
    expect(seeds, {20260309});
  });

  test('streak counts consecutive finished days ending today', () {
    expect(
      dailyStreak(['20261225', '20261226', '20261227'], DateTime(2026, 12, 27)),
      3,
    );
  });

  test('streak stays alive through yesterday when today is still open', () {
    expect(
      dailyStreak(['20261225', '20261226'], DateTime(2026, 12, 27)),
      2,
    );
  });

  test('a gap breaks the streak', () {
    expect(
      dailyStreak(['20261224', '20261226', '20261227'], DateTime(2026, 12, 27)),
      2,
    );
    expect(
      dailyStreak(['20261220'], DateTime(2026, 12, 27)),
      0,
    );
  });

  test('replaying a missed past day can repair the streak', () {
    const before = ['20261225', '20261227'];
    expect(dailyStreak(before, DateTime(2026, 12, 27)), 1);
    expect(dailyStreak([...before, '20261226'], DateTime(2026, 12, 27)), 3);
  });

  test('best time keeps the faster finish', () {
    expect(keepBestTimeMs(null, 12000), 12000);
    expect(keepBestTimeMs(12000, 9000), 9000);
    expect(keepBestTimeMs(9000, 15000), 9000);
  });

  test('same seed language and difficulty rebuild the same test puzzle', () {
    const source = TestPuzzleSource();
    final a = source.generate(seed: 20261227, language: 'is', difficulty: 'medium');
    final b = source.generate(seed: 20261227, language: 'is', difficulty: 'medium');
    expect(validatePuzzle(a), isNull);
    expect(a.words.map((w) => w.answer).toList(), b.words.map((w) => w.answer).toList());
    expect(a.starters, b.starters);
    final otherDay = source.generate(seed: 20261228, language: 'is', difficulty: 'medium');
    expect(validatePuzzle(otherDay), isNull);
    final english = source.generate(seed: 20261227, language: 'en', difficulty: 'medium');
    expect(validatePuzzle(english), isNull);
    expect(english.language, 'en');
  });

  test('test puzzles stay valid across a month of seeds', () {
    const source = TestPuzzleSource();
    for (var day = 1; day <= 28; day++) {
      final seed = dailySeedFromDate(DateTime(2026, 2, day));
      expect(validatePuzzle(source.generate(seed: seed, language: 'is', difficulty: 'medium')), isNull);
      expect(validatePuzzle(source.generate(seed: seed, language: 'en', difficulty: 'medium')), isNull);
    }
  });

  test('export and import keep daily best times and an open run', () {
    const source = TestPuzzleSource();
    final puzzle = source.generate(seed: 20261227, language: 'is', difficulty: 'medium');
    final run = DailyRun.start(dateKey: '20261227', puzzle: puzzle, difficulty: 2);
    final profile = Profile.fresh()..tutorialDone = true;
    profile.markDaily('20261226', 3);
    profile.dailyProgress.recordFinish('20261226', 45000);
    profile.dailyProgress.runs['20261227'] = run;

    final preview = BackupCodec().decode(BackupCodec().encode(profile));
    expect(preview.profile.dailyStars['20261226'], 3);
    expect(preview.profile.dailyProgress.bestTimesMs['20261226'], 45000);
    expect(preview.profile.dailyProgress.runs['20261227']!.seed, 20261227);
    expect(preview.profile.dailyProgress.runs['20261227']!.puzzle.words, isNotEmpty);
    expect(
      preview.profile.dailyProgress.streakOn(DateTime(2026, 12, 27), preview.profile.dailyStars),
      1,
    );
  });

  test('older saves without daily times still load', () {
    final profile = Profile.fromJson({
      'format': 'orvakross-save',
      'version': 1,
      'settings': {'theme': 'bright', 'uiLanguage': 'is', 'puzzleLanguage': 'is'},
      'campaign': {'completed': {}},
      'daily': {
        'stars': {'20261220': 2},
      },
      'stats': {},
      'awards': [],
      'achievements': [],
      'games': [],
      'matchCounter': 0,
    });
    expect(profile.dailyStars['20261220'], 2);
    expect(profile.dailyProgress.bestTimesMs, isEmpty);
    expect(profile.dailyProgress.runs, isEmpty);
    expect(DailyProgress.fromJson({}).bestTimesMs, isEmpty);
  });

  testWidgets('daily screen shows streak, best time and a playable calendar', (tester) async {
    final store = _DailyMemoryStore();
    final app = AppState(store);
    app.profile = store.profile;
    app.ready = true;
    final today = DateTime.now();
    final yesterday = today.subtract(const Duration(days: 1));
    app.profile.markDaily(dailyDateKey(yesterday), 3);
    app.profile.dailyProgress.recordFinish(dailyDateKey(yesterday), 65000);

    DateTime? played;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: DailyTab(
          app: app,
          onPlay: (date) async {
            played = date;
          },
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('Röð'), findsOneWidget);
    expect(find.textContaining('Besti tími'), findsOneWidget);
    expect(find.text('Spila'), findsOneWidget);

    await tester.tap(find.text('Spila'));
    await tester.pump();
    expect(played, isNotNull);
    expect(dailyDateKey(played!), dailyDateKey(today));
  });

  test('finishing a daily run records streak, best time and save data', () async {
    final store = _DailyMemoryStore();
    final app = AppState(store, puzzleSource: const TestPuzzleSource());
    app.profile = store.profile;
    final run = await app.startDailyRun(DateTime.now());
    var guard = 0;
    while (!run.finished && guard++ < 40) {
      var placed = false;
      for (final pos in run.puzzle.letterCells) {
        if (run.isLocked(pos[0], pos[1]) || run.isPending(pos[0], pos[1])) continue;
        final needed = run.puzzle.cellAt(pos[0], pos[1]).solution!;
        TileMove:
        for (final tile in [...run.rack]) {
          if (tile.letter != needed) continue;
          expect(run.placeFromRack(tile.id, pos[0], pos[1]), isTrue);
          placed = true;
          break TileMove;
        }
      }
      if (run.pending.isNotEmpty) {
        expect(run.submit(), isTrue);
      } else if (!placed) {
        fail('daily run stalled with letters still open');
      }
    }
    expect(run.finished, isTrue);
    run.elapsedMs = 42000;
    await app.completeDailyRun(run);
    final key = dailyDateKey(DateTime.now());
    expect(app.profile.dailyStars[key], 3);
    expect(app.profile.dailyProgress.bestTimesMs[key], 42000);
    expect(app.profile.dailyProgress.streakOn(DateTime.now(), app.profile.dailyStars), 1);

    final restored = Profile.fromJson(app.profile.toJson());
    expect(restored.dailyProgress.bestTimesMs[key], 42000);
    expect(restored.dailyStars[key], 3);
  });

  testWidgets('daily calendar shows the whole month without scrolling', (tester) async {
    final store = _DailyMemoryStore();
    final app = AppState(store);
    app.profile = store.profile;
    app.ready = true;
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: DailyTab(app: app, onPlay: (_) async {}),
      ),
    ));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final lastDay = DateTime(now.year, now.month + 1, 0).day;
    expect(find.text('1'), findsOneWidget);
    expect(find.text('$lastDay'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _DailyMemoryStore extends ProfileStore {
  Profile profile = Profile.fresh()..tutorialDone = true;

  @override
  Future<Profile> load() async => profile;

  @override
  Future<void> save(Profile profile) async {
    this.profile = profile;
  }
}
