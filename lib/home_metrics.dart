import 'workout_duration.dart';
import 'session_report.dart';
import 'workout.dart';

class HomeMetrics {
  HomeMetrics(List<Workout> visits, DateTime start, DateTime now) {
    for (final visit in visits) {
      final sets = visit.sets.where(
        (s) => !s.time.isBefore(start) && !s.time.isAfter(now),
      );
      if (sets.isEmpty) continue;
      sessions++;
      volume += loadVolume(sets);
    }
    timing = WorkoutDuration(visits, from: start, now: now);
  }

  int sessions = 0;
  double volume = 0;
  late final WorkoutDuration timing;
  Duration get duration => timing.duration;
  bool get estimated => timing.estimated;
  String get timeLabel => timing.label;
  String get timeText => timing.text;

  String volumeText(GymOptions options) {
    final parts = options.weight(volume).split('.');
    parts[0] = parts[0].replaceAllMapped(
      RegExp(r'\d(?=(\d{3})+$)'),
      (m) => '${m[0]},',
    );
    return parts.join('.');
  }
}
