/// Daily seed is the local calendar date as YYYYMMDD, for example 20261227.
/// The same date always yields the same seed, fully offline.
int dailySeedFromDate(DateTime date) =>
    date.year * 10000 + date.month * 100 + date.day;

String dailyDateKey(DateTime date) => '${dailySeedFromDate(date)}';

DateTime dailyDateFromKey(String key) {
  final seed = int.parse(key);
  return DateTime(seed ~/ 10000, (seed ~/ 100) % 100, seed % 100);
}

DateTime dailyCalendarDay(DateTime date) =>
    DateTime(date.year, date.month, date.day);

bool isFutureDaily(DateTime date, DateTime now) =>
    dailyCalendarDay(date).isAfter(dailyCalendarDay(now));
