import '../core/utils/dates.dart';
import '../models/activity.dart';
import '../models/activity_type.dart';

class StatsInsights {
  const StatsInsights({
    required this.avgSpeedMps,
    required this.currentStreak,
    required this.longestStreak,
    required this.perWeekday,
    required this.longestDuration,
    required this.fastestByType,
    required this.distanceByType,
  });

  final double avgSpeedMps;

  final int currentStreak;

  final int longestStreak;

  final List<int> perWeekday;

  final Activity? longestDuration;

  final Map<ActivityType, Activity> fastestByType;

  final Map<ActivityType, double> distanceByType;

  static StatsInsights from(List<Activity> list, {DateTime? now}) {
    final today = Dates.startOfDay(now ?? DateTime.now());

    var distance = 0.0;
    var duration = 0;
    final perWeekday = List<int>.filled(7, 0);
    Activity? longestDuration;
    final fastest = <ActivityType, Activity>{};
    final byType = <ActivityType, double>{};

    for (final a in list) {
      distance += a.distanceM;
      duration += a.durationS;
      byType[a.type] = (byType[a.type] ?? 0) + a.distanceM;
      perWeekday[a.startTime.weekday - 1] += 1;

      if (longestDuration == null || a.durationS > longestDuration.durationS) {
        longestDuration = a;
      }
      if (a.distanceM > 0 && a.durationS > 0) {
        final best = fastest[a.type];
        if (best == null ||
            a.distanceM / a.durationS > best.distanceM / best.durationS) {
          fastest[a.type] = a;
        }
      }
    }

    final days = {for (final a in list) Dates.startOfDay(a.startTime)}.toList()
      ..sort();
    var longest = 0;
    var run = 0;
    DateTime? prev;
    for (final d in days) {
      final consecutive =
          prev != null && d == DateTime(prev.year, prev.month, prev.day + 1);
      run = consecutive ? run + 1 : 1;
      if (run > longest) longest = run;
      prev = d;
    }

    var current = 0;
    if (days.isNotEmpty) {
      final yesterday = DateTime(today.year, today.month, today.day - 1);
      if (days.last == today || days.last == yesterday) current = run;
    }

    return StatsInsights(
      avgSpeedMps: duration > 0 ? distance / duration : 0,
      currentStreak: current,
      longestStreak: longest,
      perWeekday: perWeekday,
      longestDuration: longestDuration,
      fastestByType: fastest,
      distanceByType: byType,
    );
  }
}