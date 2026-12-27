import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'core/error_log.dart';
import 'core/game_config.dart';
import 'core/strings.dart';
import 'game/match.dart';
import 'game/opponent.dart';
import 'puzzle/generator.dart';
import 'puzzle/word_bank.dart';
import 'quick/puzzle_source.dart';
import 'quick/quick_match.dart';
import 'quick/share_code.dart';
import 'save/profile.dart';
import 'theme/app_theme.dart';

class AppState extends ChangeNotifier {
  AppState(this.store, {PuzzleSource? puzzles})
      : puzzles = puzzles ?? defaultPuzzleSource;

  final ProfileStore store;
  final PuzzleSource puzzles;
  Profile profile = Profile.fresh();
  WordBank? icelandic;
  WordBank? english;
  bool ready = false;
  String? loadError;

  S get s => S(profile.uiLanguage == 'en' ? UiLanguage.en : UiLanguage.isLang);

  WordBank bankFor(String language) =>
      language == 'en' ? english! : icelandic!;

  Future<void> load() async {
    try {
      profile = await store.load();
      if (kReleaseMode) profile.devMode = false;
      final isRaw = await rootBundle.loadString('assets/words/is.json');
      final enRaw = await rootBundle.loadString('assets/words/en.json');
      icelandic = WordBank.parse(isRaw);
      english = WordBank.parse(enRaw);
      ready = true;
    } catch (e, st) {
      loadError = e.toString();
      appErrorLog.add(e, st);
    }
    notifyListeners();
  }

  Future<void> persist() async {
    if (kReleaseMode) profile.devMode = false;
    await store.save(profile);
    notifyListeners();
  }

  Future<void> replaceProfile(Profile next) async {
    profile = next;
    if (kReleaseMode) profile.devMode = false;
    await persist();
  }

  MatchState? gameById(String id) {
    for (final game in profile.games) {
      if (game.id == id) return game;
    }
    return null;
  }

  Future<MatchState> startQuick(OpponentStrength strength) async {
    profile.matchCounter++;
    final seed = GameConfig.quickMatchSeed(
      profile.matchCounter,
      strength.indexValue,
    );
    final match = startQuickMatch(
      source: puzzles,
      id: 'quick-${profile.matchCounter}',
      seed: seed,
      language: profile.puzzleLanguage,
      strength: strength,
    );
    profile.games.removeWhere((g) => g.mode == MatchMode.quick && g.finished);
    profile.games.add(match);
    profile.stats['gamesPlayed'] = (profile.stats['gamesPlayed'] ?? 0) + 1;
    profile.stats['quickMatches'] = (profile.stats['quickMatches'] ?? 0) + 1;
    await persist();
    return match;
  }

  Future<MatchState> startSharedQuick(ShareCode code) async {
    final match = startMatchFromShareCode(source: puzzles, code: code);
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
    final puzzle = generateCampaign(bankFor(profile.puzzleLanguage), pack, level);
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
