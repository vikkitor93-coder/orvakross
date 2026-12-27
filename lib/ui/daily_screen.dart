import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../daily/daily_seed.dart';
import '../daily/daily_streak.dart';
import '../theme/app_theme.dart';

class DailyTab extends StatefulWidget {
  const DailyTab({super.key, required this.app, required this.onPlay});

  final AppState app;
  final Future<void> Function(DateTime date) onPlay;

  @override
  State<DailyTab> createState() => _DailyTabState();
}

class _DailyTabState extends State<DailyTab> {
  late DateTime month;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    month = DateTime(now.year, now.month);
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final s = app.s;
    final c = colorsFor(app.profile.theme);
    final months = s('monthNames').split(',');
    final now = DateTime.now();
    final today = dailyCalendarDay(now);
    final todayKey = dailyDateKey(today);
    final progress = app.profile.dailyProgress;
    final streak = progress.streakOn(today, app.profile.dailyStars);
    final todayBest = progress.bestTimesMs[todayKey];
    final first = DateTime(month.year, month.month, 1);
    final days = DateTime(month.year, month.month + 1, 0).day;
    final lead = first.weekday % 7;
    final todayDone = progress.isFinished(todayKey, app.profile.dailyStars);

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [c.dailyHeaderTop, c.dailyHeaderBottom]),
          ),
          child: Column(
            children: [
              Text(
                s('dailyTitle'),
                style: TextStyle(color: c.onPrimary, fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                '${s('dailyStreak')}: $streak',
                style: TextStyle(color: c.onPrimary, fontWeight: FontWeight.w700),
              ),
              Text(
                todayBest == null
                    ? '${s('dailyBestTime')}: ${s('dailyNoTime')}'
                    : '${s('dailyBestTime')}: ${formatDailyTime(todayBest)}',
                style: TextStyle(color: c.onPrimary),
              ),
            ],
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              onPressed: () => setState(() => month = DateTime(month.year, month.month - 1)),
              icon: const Icon(Icons.chevron_left),
            ),
            Text(
              '${months[month.month - 1]} ${month.year}',
              style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
            ),
            IconButton(
              onPressed: () => setState(() => month = DateTime(month.year, month.month + 1)),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Row(
          children: [
            for (final day in s('weekdays').split(','))
              Expanded(
                child: Center(child: Text(day, style: TextStyle(color: c.muted, fontSize: 12))),
              ),
          ],
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final rows = ((lead + days) / 7).ceil().clamp(1, 6);
              final cellW = (constraints.maxWidth - 16) / 7;
              final cellH = (constraints.maxHeight - 16) / rows;
              final aspect = cellH <= 0 ? 1.0 : cellW / cellH;
              return GridView.builder(
                padding: const EdgeInsets.all(8),
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  childAspectRatio: aspect <= 0 ? 1.0 : aspect,
                ),
                itemCount: lead + days,
                itemBuilder: (context, index) {
                  if (index < lead) return const SizedBox.shrink();
                  final day = index - lead + 1;
                  final date = DateTime(month.year, month.month, day);
                  final key = dailyDateKey(date);
                  final finished = progress.isFinished(key, app.profile.dailyStars);
                  final open = progress.openRun(key) != null;
                  final best = progress.bestTimesMs[key];
                  final future = isFutureDaily(date, now);
                  final isToday = dailyCalendarDay(date) == today;
                  return InkWell(
                    onTap: future ? null : () => widget.onPlay(date),
                    child: Container(
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: future ? c.background : (isToday ? c.hintFill : c.surface),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isToday ? c.primary : c.gridLine,
                          width: isToday ? 2.5 : 0.6,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$day',
                            style: TextStyle(
                              color: future ? c.muted : c.ink,
                              fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                            ),
                          ),
                          if (finished)
                            Text('✓', style: TextStyle(color: c.primary, fontSize: 11))
                          else if (open)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                s('dailyInProgress'),
                                style: TextStyle(color: c.primary, fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                            ),
                          if (best != null)
                            Text(
                              formatDailyTime(best),
                              style: TextStyle(color: c.muted, fontSize: 9),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: FilledButton(
            onPressed: () => widget.onPlay(today),
            child: Text(todayDone ? s('dailyPlayAgain') : s('play')),
          ),
        ),
      ],
    );
  }
}
