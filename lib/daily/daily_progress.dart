import 'daily_run.dart';
import 'daily_seed.dart';
import 'daily_streak.dart';

/// Daily records stored inside the profile save so Export/Import keeps them.
class DailyProgress {
  DailyProgress({
    Map<String, int>? bestTimesMs,
    Map<String, DailyRun>? runs,
  })  : bestTimesMs = bestTimesMs ?? {},
        runs = runs ?? {};

  /// Date key YYYYMMDD to best finish time in milliseconds.
  final Map<String, int> bestTimesMs;

  /// Open or last finished run for a date. Finished runs stay so a replay can
  /// start clean while the best time remains.
  final Map<String, DailyRun> runs;

  factory DailyProgress.fromJson(Map<String, Object?> json) {
    final timesRaw = Map<String, Object?>.from(json['bestTimesMs'] as Map? ?? {});
    final runsRaw = Map<String, Object?>.from(json['runs'] as Map? ?? {});
    return DailyProgress(
      bestTimesMs: timesRaw.map((k, v) => MapEntry(k, v as int)),
      runs: runsRaw.map(
        (k, v) => MapEntry(k, DailyRun.fromJson(Map<String, Object?>.from(v as Map))),
      ),
    );
  }

  Map<String, Object?> toJson() => {
        'bestTimesMs': bestTimesMs,
        'runs': runs.map((k, v) => MapEntry(k, v.toJson())),
      };

  Set<String> finishedKeys(Map<String, int> dailyStars) => {
        ...dailyStars.keys,
        ...bestTimesMs.keys,
        for (final entry in runs.entries)
          if (entry.value.finished) entry.key,
      };

  int streakOn(DateTime today, Map<String, int> dailyStars) =>
      dailyStreak(finishedKeys(dailyStars), today);

  DailyRun? openRun(String dateKey) {
    final run = runs[dateKey];
    if (run == null || run.finished) return null;
    return run;
  }

  void recordFinish(String dateKey, int elapsedMs) {
    bestTimesMs[dateKey] = keepBestTimeMs(bestTimesMs[dateKey], elapsedMs);
  }

  bool isFinished(String dateKey, Map<String, int> dailyStars) =>
      dailyStars.containsKey(dateKey) ||
      bestTimesMs.containsKey(dateKey) ||
      (runs[dateKey]?.finished ?? false);

  String todayKey([DateTime? now]) => dailyDateKey(now ?? DateTime.now());
}
