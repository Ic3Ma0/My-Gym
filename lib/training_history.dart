import 'training_log.dart';
import 'training_overview.dart';
import 'workout.dart';

DateTime weekEnd(DateTime today, int weeksAgo) => DateTime(
  today.year,
  today.month,
  today.day + DateTime.sunday - today.weekday - weeksAgo * 7,
);

int weeksBefore(DateTime today, DateTime day) {
  // Calendar days, even across daylight saving changes.
  DateTime date(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  return date(weekEnd(today, 0)).difference(date(weekEnd(day, 0))).inDays ~/ 7;
}

enum ProgressRange {
  eightWeeks('近 8 周'),
  month('近 1 个月', 1),
  quarter('近 3 个月', 3),
  halfYear('近半年', 6),
  year('近 1 年', 12),
  all('全部');

  const ProgressRange(this.label, [this.months]);
  final String label;
  final int? months;

  DateTime? start(DateTime today) {
    if (this == all) return null;
    if (this == eightWeeks) {
      return DateTime(today.year, today.month, today.day - 55);
    }
    // Exclude the matching date in the earlier month, clipped to month end.
    final month = today.month - months!;
    final last = DateTime(today.year, month + 1, 0).day;
    return DateTime(today.year, month, today.day.clamp(1, last) + 1);
  }

  List<TrainingSet> select(List<TrainingSet> rows, DateTime now) {
    final from = start(trainingDay(now));
    return [
      for (final row in rows)
        if (!row.time.isAfter(now) &&
            (from == null || !row.time.isBefore(from)))
          row,
    ];
  }
}

// Group by session ID, not the day or a parsed timestamp. Two visits can
// share a date, and legacy rows without IDs still use the local day.
Map<String, List<Workout>> exerciseHistory(List<TrainingSet> rows) {
  final exercises = <String, List<TrainingSet>>{};
  for (final row in rows) {
    (exercises[row.exercise] ??= []).add(row);
  }
  return {
    for (final e in exercises.entries)
      e.key: Workout.group(e.value).reversed.toList(),
  };
}

/// The note belonging to a historical workout, if one was saved.
extension WorkoutHistoryNote on Workout {
  String? get note {
    for (final set in sets.reversed) {
      final value = set.note.trim();
      if (value.isNotEmpty) return value;
    }
    return null;
  }
}
