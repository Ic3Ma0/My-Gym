import 'workout.dart';

/// Sum actual intervals first, then format once. Open/legacy visits contribute
/// only the interval observed between their first and last recorded sets.
class WorkoutDuration {
  WorkoutDuration(
    Iterable<Workout> visits, {
    DateTime? from,
    DateTime? until,
    DateTime? now,
  }) {
    for (final visit in visits) {
      final rows = visit.sets.where(
        (s) =>
            (from == null || !s.time.isBefore(from)) &&
            (until == null || s.time.isBefore(until)) &&
            (now == null || !s.time.isAfter(now)),
      );
      if (rows.isEmpty) continue;
      final start = DateTime.tryParse(visit.id);
      final finish = visit.sets.last.finished;
      final complete =
          start != null &&
          !start.isAfter(visit.sets.first.time) &&
          finish != null &&
          !finish.isBefore(visit.sets.last.time) &&
          (now == null || !finish.isAfter(now));
      var first = complete ? start : rows.first.time;
      var last = complete ? finish : rows.last.time;
      if (from != null && first.isBefore(from)) first = from;
      if (until != null && last.isAfter(until)) last = until;
      final elapsed = last.difference(first);
      if (!complete || elapsed == Duration.zero) estimated = true;
      duration += elapsed;
    }
  }
  Duration duration = Duration.zero;
  bool estimated = false;
  String get label => estimated && duration > Duration.zero ? '时长（估算）' : '时长';
  String get text {
    if (duration == Duration.zero) return '—';
    if (duration.inSeconds == 0) return '<1s';
    return [
      if (duration.inHours > 0) '${duration.inHours}h',
      if (duration.inMinutes % 60 > 0) '${duration.inMinutes % 60}m',
      if (duration.inSeconds % 60 > 0) '${duration.inSeconds % 60}s',
    ].join(' ');
  }

  String get summary => estimated && duration > Duration.zero ? '约$text' : text;
}
