import 'exercise_catalog.dart';
import 'muscle_map.dart';
import 'home_metrics.dart';
import 'training_log.dart';
import 'training_overview.dart';
import 'workout.dart';

typedef WeightRecord = ({TrainingSet peak, double previous});

class HomeOverview {
  HomeOverview(List<TrainingSet> rows, this.now, TrainingOverview data) {
    final start = DateTime(
      data.today.year,
      data.today.month,
      data.today.day - 6,
    );
    final valid = rows.where((s) => !s.time.isAfter(now));
    final visits = Workout.group(valid);
    metrics = HomeMetrics(visits, start, now);
    active = Workout.active(visits.firstOrNull?.sets ?? const [], now);
    if (visits.isEmpty) return;
    final last = visits.first.sets;
    final previous = active == null ? visits.first : visits.skip(1).firstOrNull;
    DateTime calendar(DateTime d) => DateTime.utc(d.year, d.month, d.day);
    if (previous != null) {
      final day = trainingDay(previous.sets.last.time);
      daysAgo = calendar(data.today).difference(calendar(day)).inDays;
    }
    final names = last.map((s) => s.exercise).toSet();
    for (final e in exerciseChoices(names)) {
      if (!names.contains(e.name)) continue;
      final custom = data.options.custom[e.name];
      final focus = primaryMuscle(
        custom == null ? e : Exercise(e.name, custom.region, '自定义'),
      )?.floorFocus;
      if (focus != null) lastFocus.add(focus);
    }

    final best = <String, double>{};
    for (final visit in visits.reversed) {
      final peaks = <String, TrainingSet>{};
      for (final s in visit.sets) {
        if (!s.time.isBefore(start)) {
          (visitsByDay[trainingDay(s.time)] ??= <String>{}).add(visit.id);
        }
        if (s.kg > (peaks[s.exercise]?.kg ?? -1)) peaks[s.exercise] = s;
      }
      for (final peak in peaks.values) {
        (peaksByExercise[peak.exercise] ??= []).add(peak.kg);
        final previous = best[peak.exercise];
        if (previous != null && peak.kg <= previous) continue;
        best[peak.exercise] = peak.kg;
        if (previous != null && !peak.time.isBefore(start)) {
          records.add((peak: peak, previous: previous));
        }
      }
    }
    records.sort((a, b) => b.peak.time.compareTo(a.peak.time));
  }

  final DateTime now;
  final visitsByDay = <DateTime, Set<String>>{};
  final peaksByExercise = <String, List<double>>{};
  late final HomeMetrics metrics;
  int get sessions => metrics.sessions;
  int? daysAgo;
  late final Workout? active;
  final lastFocus = <TrainingFocus>{};
  final records = <WeightRecord>[];
}
