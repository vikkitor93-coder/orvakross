import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/game_config.dart';
import '../daily/daily_progress.dart';
import '../game/match.dart';
import '../theme/app_theme.dart';

const _prefsKey = 'orvakross.profile.v1';

class Profile {
  Profile({
    required this.theme,
    required this.uiLanguage,
    required this.puzzleLanguage,
    required this.startScreen,
    required this.tutorialDone,
    required this.campaignDone,
    required this.dailyStars,
    DailyProgress? dailyProgress,
    required this.stats,
    required this.awards,
    required this.achievements,
    required this.games,
    required this.matchCounter,
    required this.devMode,
  }) : dailyProgress = dailyProgress ?? DailyProgress();

  AppThemeId theme;
  String uiLanguage; // is | en
  String puzzleLanguage; // is | en
  String startScreen; // home | daily | me
  bool tutorialDone;

  /// Pack number string to finished level numbers.
  Map<String, List<int>> campaignDone;

  /// Date key YYYYMMDD to stars 1-3.
  Map<String, int> dailyStars;

  /// Best times and in-progress daily runs. See DailyProgress.
  DailyProgress dailyProgress;

  Map<String, int> stats;
  List<String> awards;
  List<String> achievements;
  List<MatchState> games;
  int matchCounter;
  bool devMode;

  factory Profile.fresh() => Profile(
        theme: AppThemeId.bright,
        uiLanguage: 'is',
        puzzleLanguage: 'is',
        startScreen: 'home',
        tutorialDone: false,
        campaignDone: {},
        dailyStars: {},
        dailyProgress: DailyProgress(),
        stats: {
          'gamesPlayed': 0,
          'gamesWon': 0,
          'lettersPlaced': 0,
          'hintsUsed': 0,
          'quickMatches': 0,
          'campaignLevels': 0,
          'dailyFinished': 0,
        },
        awards: [],
        achievements: [],
        games: [],
        matchCounter: 0,
        devMode: false,
      );

  int campaignLevelsDone() =>
      campaignDone.values.fold(0, (sum, levels) => sum + levels.length);

  bool levelDone(int pack, int level) =>
      campaignDone['$pack']?.contains(level) ?? false;

  bool levelOpen(int pack, int level) {
    if (level == 1 && pack == 1) return true;
    if (level > 1) return levelDone(pack, level - 1);
    return levelDone(pack - 1, GameConfig.levelsPerPack);
  }

  void markCampaign(int pack, int level) {
    final list = campaignDone.putIfAbsent('$pack', () => <int>[]);
    if (!list.contains(level)) list.add(level);
    list.sort();
    stats['campaignLevels'] = campaignLevelsDone();
    _unlockAchievements();
  }

  void markDaily(String dateKey, int stars) {
    final previous = dailyStars[dateKey] ?? 0;
    if (stars > previous) dailyStars[dateKey] = stars;
    stats['dailyFinished'] = dailyProgress.finishedKeys(dailyStars).length;
    if (stars >= 3 && !awards.contains('daily-$dateKey')) {
      awards.add('daily-$dateKey');
    }
    _unlockAchievements();
  }

  void _unlockAchievements() {
    void add(String id) {
      if (!achievements.contains(id)) achievements.add(id);
    }

    if ((stats['gamesPlayed'] ?? 0) >= 1) add('first-game');
    if ((stats['gamesWon'] ?? 0) >= 1) add('first-win');
    if (campaignLevelsDone() >= 10) add('pack-one');
    if (campaignLevelsDone() >= 100) add('campaign-done');
    if (dailyStars.length >= 7) add('daily-week');
  }

  Map<String, Object?> toJson() => {
        'format': 'orvakross-save',
        'version': GameConfig.saveFormatVersion,
        'appVersion': GameConfig.appVersion,
        'build': GameConfig.buildNumber,
        'settings': {
          'theme': theme == AppThemeId.warm ? 'warm' : 'bright',
          'uiLanguage': uiLanguage,
          'puzzleLanguage': puzzleLanguage,
          'startScreen': startScreen,
          'tutorialDone': tutorialDone,
        },
        'campaign': {
          'completed': campaignDone,
        },
        'daily': {
          'stars': dailyStars,
          ...dailyProgress.toJson(),
        },
        'stats': stats,
        'awards': awards,
        'achievements': achievements,
        'games': games.map((g) => g.toJson()).toList(),
        'matchCounter': matchCounter,
        'devMode': devMode,
      };

  static Profile fromJson(Map<String, Object?> json) {
    final version = json['version'] as int? ?? 0;
    final migrated = version < GameConfig.saveFormatVersion
        ? migrateSave(json, version)
        : json;
    final settings = Map<String, Object?>.from(migrated['settings'] as Map? ?? {});
    final campaign = Map<String, Object?>.from(migrated['campaign'] as Map? ?? {});
    final daily = Map<String, Object?>.from(migrated['daily'] as Map? ?? {});
    final completedRaw = Map<String, Object?>.from(campaign['completed'] as Map? ?? {});
    final starsRaw = Map<String, Object?>.from(daily['stars'] as Map? ?? {});
    final profile = Profile(
      theme: settings['theme'] == 'warm' ? AppThemeId.warm : AppThemeId.bright,
      uiLanguage: settings['uiLanguage'] as String? ?? 'is',
      puzzleLanguage: settings['puzzleLanguage'] as String? ?? 'is',
      startScreen: settings['startScreen'] as String? ?? 'home',
      tutorialDone: settings['tutorialDone'] as bool? ?? false,
      campaignDone: completedRaw.map(
        (k, v) => MapEntry(k, ((v as List?) ?? const []).map((e) => e as int).toList()),
      ),
      dailyStars: starsRaw.map((k, v) => MapEntry(k, v as int)),
      dailyProgress: DailyProgress.fromJson(daily),
      stats: Map<String, int>.from(
        (migrated['stats'] as Map?)?.map((k, v) => MapEntry(k.toString(), v as int)) ??
            Profile.fresh().stats,
      ),
      awards: ((migrated['awards'] as List?) ?? const []).map((e) => e.toString()).toList(),
      achievements:
          ((migrated['achievements'] as List?) ?? const []).map((e) => e.toString()).toList(),
      games: ((migrated['games'] as List?) ?? const [])
          .map((e) => MatchState.fromJson(Map<String, Object?>.from(e as Map)))
          .toList(),
      matchCounter: migrated['matchCounter'] as int? ?? 0,
      devMode: migrated['devMode'] as bool? ?? false,
    );
    return profile;
  }

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());
}

/// Upgrades an older save. Version 0 stored settings at the top level and
/// used `campaignDone` / `dailyStars` instead of nested objects.
Map<String, Object?> migrateSave(Map<String, Object?> json, int fromVersion) {
  if (fromVersion > GameConfig.saveFormatVersion) {
    throw FormatException('Save version $fromVersion is newer than this app');
  }
  if (fromVersion == 0) {
    return {
      'format': 'orvakross-save',
      'version': 1,
      'appVersion': json['appVersion'] ?? GameConfig.appVersion,
      'build': json['build'] ?? 0,
      'settings': {
        'theme': json['theme'] ?? 'bright',
        'uiLanguage': json['uiLanguage'] ?? 'is',
        'puzzleLanguage': json['puzzleLanguage'] ?? json['language'] ?? 'is',
        'startScreen': json['startScreen'] ?? 'home',
        'tutorialDone': json['tutorialDone'] ?? false,
      },
      'campaign': {
        'completed': json['campaignDone'] ?? {},
      },
      'daily': {
        'stars': json['dailyStars'] ?? {},
      },
      'stats': json['stats'] ?? Profile.fresh().stats,
      'awards': json['awards'] ?? [],
      'achievements': json['achievements'] ?? [],
      'games': json['games'] ?? json['inProgress'] ?? [],
      'matchCounter': json['matchCounter'] ?? 0,
      'devMode': false,
    };
  }
  return json;
}

class ProfileStore {
  Future<Profile> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return Profile.fresh();
    try {
      return Profile.fromJson(Map<String, Object?>.from(jsonDecode(raw) as Map));
    } catch (_) {
      return Profile.fresh();
    }
  }

  Future<void> save(Profile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, profile.encode());
  }
}
