import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'core/error_log.dart';
import 'core/game_config.dart';
import 'core/strings.dart';
import 'daily/daily_run.dart';
import 'daily/daily_seed.dart';
import 'game/match.dart';
import 'game/opponent.dart';
import 'puzzle/bank_puzzle_source.dart';
import 'puzzle/campaign.dart';
import 'puzzle/classic_generator.dart';
import 'puzzle/difficulty.dart';
import 'puzzle/generator.dart';
import 'puzzle/puzzle.dart';
import 'puzzle/puzzle_source.dart';
import 'puzzle/word_bank.dart';
import 'quick/puzzle_source.dart';
import 'quick/quick_match.dart';
import 'quick/share_code.dart';
import 'save/profile.dart';
import 'theme/app_theme.dart';

class AppState extends ChangeNotifier {
  AppState(this.store, {PuzzleSource? puzzleSource, PuzzleSource? puzzles})
      : puzzleSource = puzzleSource,
        puzzles = puzzles ?? puzzleSource;

  final ProfileStore store;
  PuzzleSource? puzzleSource;
  PuzzleSource? puzzles;
  Profile profile = Profile.fresh();
  WordBank? icelandic;
  WordBank? english;
  Map<String, Puzzle>? icelandicCampaign;
  Map<String, Puzzle>? englishCampaign;
  bool ready = false;
  String? loadError;

  S get s => S(profile.uiLanguage == 'en' ? UiLanguage.en : UiLanguage.isLang);

  WordBank bankFor(String language) =>
      language == 'en' ? english! : icelandic!;

  Future<void> load() async {
    try {
      profile = await store.load();
      final isRaw = await rootBundle.load('assets/words/is.json.gz');
      final enRaw = await rootBundle.load('assets/words/en.json.gz');
      icelandic = WordBank.parseBytes(isRaw.buffer.asUint8List());
      english = WordBank.parseBytes(enRaw.buffer.asUint8List());
      final isCampaign = await rootBundle.load('assets/campaign/is.json.gz');
      final enCampaign = await rootBundle.load('assets/campaign/en.json.gz');
      icelandicCampaign = parseCampaignBoards(isCampaign.buffer.asUint8List());
      englishCampaign = parseCampaignBoards(enCampaign.buffer.asUint8List());
      final source = BankPuzzleSource({'is': icelandic!, 'en': english!});
      puzzleSource ??= source;
      puzzles ??= source;
      ready = true;
    } catch (e, st) {
      loadError = e.toString();
      appErrorLog.add(e, st);
    }
    notifyListeners();
  }

  Future<void> persist() async {
    await store.save(profile);
    notifyListeners();
  }

  Future<void> replaceProfile(Profile next) async {
    profile = next;
    await persist();
  }

  MatchState? gameById(String id) {
    for (final game in profile.games) {
      if (game.id == id) return game;
    }
    return null;
  }

  Future<MatchState> startQuick(
    OpponentStrength strength, {
    String layout = 'random',
    int? seed,
  }) async {
    profile.matchCounter++;
    seed ??= GameConfig.quickMatchSeed(
      profile.matchCounter,
      strength.indexValue,
    );
    final match = startQuickMatch(
      source: puzzles!,
      id: 'quick-${profile.matchCounter}',
      seed: seed,
      language: profile.puzzleLanguage,
      strength: strength,
      layout: layout,
    );
    profile.games.removeWhere((g) => g.mode == MatchMode.quick && g.finished);
    profile.games.add(match);
    profile.stats['gamesPlayed'] = (profile.stats['gamesPlayed'] ?? 0) + 1;
    profile.stats['quickMatches'] = (profile.stats['quickMatches'] ?? 0) + 1;
    await persist();
    return match;
  }

  Future<MatchState> startSharedQuick(ShareCode code) async {
    final match = startMatchFromShareCode(source: puzzles!, code: code);
    profile.games.removeWhere((g) => g.id == match.id);
    profile.games.add(match);
    profile.stats['gamesPlayed'] = (profile.stats['gamesPlayed'] ?? 0) + 1;
    profile.stats['quickMatches'] = (profile.stats['quickMatches'] ?? 0) + 1;
    await persist();
    return match;
  }

  Future<MatchState> startCampaign(int pack, int level, OpponentStrength strength) async {
    final existing = profile.games.where(
      (g) => g.mode == MatchMode.campaign && g.pack == pack && g.level == level && !g.finished,
    );
    if (existing.isNotEmpty) return existing.first;
    final boards = profile.puzzleLanguage == 'en'
        ? englishCampaign!
        : icelandicCampaign!;
    final puzzle = campaignBoard(boards, pack, level);
    final match = MatchState.start(
      id: 'campaign-$pack-$level',
      mode: MatchMode.campaign,
      seed: puzzle.seed,
      puzzle: puzzle,
      strength: strength,
      pack: pack,
      level: level,
    );
    profile.games.removeWhere((g) => g.id == match.id);
    profile.games.add(match);
    profile.stats['gamesPlayed'] = (profile.stats['gamesPlayed'] ?? 0) + 1;
    await persist();
    return match;
  }

  /// Kept so older daily duels can still resume. New daily play uses [startDailyRun].
  Future<MatchState> startDaily(DateTime date, OpponentStrength strength) async {
    final key = '${GameConfig.dailySeed(date)}';
    final existing = profile.games.where(
      (g) => g.mode == MatchMode.daily && g.dailyKey == key && !g.finished,
    );
    if (existing.isNotEmpty) return existing.first;
    final puzzle = generateDaily(bankFor(profile.puzzleLanguage), date);
    final match = MatchState.start(
      id: 'daily-$key',
      mode: MatchMode.daily,
      seed: puzzle.seed,
      puzzle: puzzle,
      strength: strength,
      dailyKey: key,
    );
    profile.games.removeWhere((g) => g.id == match.id);
    profile.games.add(match);
    profile.stats['gamesPlayed'] = (profile.stats['gamesPlayed'] ?? 0) + 1;
    await persist();
    return match;
  }

  Future<DailyRun> startDailyRun(DateTime date, {String? difficulty}) async {
    final day = dailyCalendarDay(date);
    if (isFutureDaily(day, DateTime.now())) {
      throw StateError('Future daily puzzles stay closed');
    }
    final key = dailyDateKey(day);
    final open = profile.dailyProgress.openRun(key);
    if (open != null) {
      open.resumeClock(DateTime.now().millisecondsSinceEpoch);
      await persist();
      return open;
    }
    final seed = dailySeedFromDate(day);
    final level = difficulty ?? dailyDifficultyFor(day).id;
    final puzzle = puzzleSource!.generate(
      seed: seed,
      language: profile.puzzleLanguage,
      difficulty: level,
      layout: dailyBoardLayout(seed),
    );
    final run = DailyRun.start(
      dateKey: key,
      puzzle: puzzle,
      difficulty: PlayDifficulty.values.indexOf(parseDifficulty(level)) + 1,
      nowMs: DateTime.now().millisecondsSinceEpoch,
    );
    profile.dailyProgress.runs[key] = run;
    profile.stats['gamesPlayed'] = (profile.stats['gamesPlayed'] ?? 0) + 1;
    await persist();
    return run;
  }

  Future<void> saveDailyRun(DailyRun run) async {
    profile.dailyProgress.runs[run.dateKey] = run;
    await persist();
  }

  Future<void> completeDailyRun(DailyRun run) async {
    run.markFinished(DateTime.now().millisecondsSinceEpoch);
    profile.dailyProgress.runs[run.dateKey] = run;
    profile.dailyProgress.recordFinish(run.dateKey, run.elapsedMs);
    profile.markDaily(run.dateKey, 3);
    await persist();
  }

  Future<void> saveMatch(MatchState match) async {
    final index = profile.games.indexWhere((g) => g.id == match.id);
    if (index >= 0) {
      profile.games[index] = match;
    } else {
      profile.games.add(match);
    }
    if (match.finished) {
      if (match.outcome == 'win') {
        profile.stats['gamesWon'] = (profile.stats['gamesWon'] ?? 0) + 1;
      }
      if (match.mode == MatchMode.campaign &&
          match.outcome == 'win' &&
          match.pack != null &&
          match.level != null) {
        profile.markCampaign(match.pack!, match.level!);
      }
      if (match.mode == MatchMode.daily && match.dailyKey != null) {
        final stars = match.outcome == 'win'
            ? 3
            : match.outcome == 'draw'
                ? 2
                : 1;
        profile.markDaily(match.dailyKey!, stars);
      }
    }
    await persist();
  }

  void setTheme(AppThemeId theme) {
    profile.theme = theme;
    persist();
  }
}

/// Applies the computer plan to a match. Used by the game screen and tests.
void playComputerTurn(MatchState match) {
  if (match.finished || match.playerTurn) return;
  final plan = ComputerOpponent().plan(match);
  for (final move in plan) {
    if (move.pass) {
      match.pass();
      return;
    }
    if (move.swapIds.isNotEmpty) {
      match.swap(move.swapIds);
      return;
    }
    match.opponentPlace(move.tileId!, move.col!, move.row!);
  }
  if (match.pending.isNotEmpty) {
    match.submit();
  } else if (!match.finished && !match.playerTurn) {
    match.pass();
  }
}
