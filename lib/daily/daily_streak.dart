import 'daily_seed.dart';

/// Consecutive finished calendar days ending today, or ending yesterday when
/// today is still open. Replaying a past day fills that date and can repair
/// a gap. Future dates never count.
int dailyStreak(Iterable<String> finishedKeys, DateTime today) {
  final finished = finishedKeys.toSet();
  var cursor = dailyCalendarDay(today);
  if (!finished.contains(dailyDateKey(cursor))) {
    cursor = cursor.subtract(const Duration(days: 1));
  }
  var streak = 0;
  while (finished.contains(dailyDateKey(cursor))) {
    streak++;
    cursor = cursor.subtract(const Duration(days: 1));
  }
  return streak;
}

int? bestDailyTimeMs(Map<String, int> bestTimesMs, String dateKey) =>
    bestTimesMs[dateKey];

/// Keeps the faster finish. A missing previous time always accepts [elapsedMs].
int keepBestTimeMs(int? previousMs, int elapsedMs) {
  if (elapsedMs < 0) elapsedMs = 0;
  if (previousMs == null || elapsedMs < previousMs) return elapsedMs;
  return previousMs;
}

String formatDailyTime(int ms) {
  final totalSeconds = (ms / 1000).floor();
  final minutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  return '$mm:$ss';
}
