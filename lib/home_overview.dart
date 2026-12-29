import 'muscle_map.dart';
import 'home_metrics.dart';
import 'session_report.dart';
import 'training_log.dart';
import 'training_overview.dart';
import 'week/report.dart' show shiftDay;
import 'workout.dart';
import 'workout_duration.dart';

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
    totalTime = WorkoutDuration(visits, now: now);
    weekEnds = [for (var i = 5; i >= 0; i--) shiftDay(data.today, -7 * i)];
    active = Workout.active(visits.firstOrNull?.sets ?? const [], now);
    if (visits.isEmpty) return;
    final last = visits.first.sets;
    latest = last.last;
    allWithinWeek = valid.every((s) => !s.time.isBefore(start));
    if (!last.last.measured &&
        visits.first.finished &&
        !visits.first.end.isAfter(now) &&
        !last.last.time.isBefore(start)) {
      final name = last.last.exercise;
      challenge = LiftReport.build(
        last,
        valid.where((s) => s.exercise == name).toList(),
        data.options,
        single: true,
      ).firstWhere((report) => report.name == name);
    }
    final previous = active == null ? visits.first : visits.skip(1).firstOrNull;
    DateTime calendar(DateTime d) => DateTime.utc(d.year, d.month, d.day);
    if (previous != null) {
      final day = trainingDay(previous.sets.last.time);
      daysAgo = calendar(data.today).difference(calendar(day)).inDays;
    }
    for (final row in last) {
      final focus = exerciseFocus(data.options.recordedEntry(row));
      if (focus != null) lastFocus.add(focus);
    }

    final days = <DateTime>{};
    final buckets = List.generate(6, (_) => <TrainingSet>[]);
    final today = calendar(data.today);
    final best = <String, double>{};
    for (final visit in visits.reversed) {
      totalVolume += loadVolume(visit.sets);
      final peaks = <String, TrainingSet>{};
      for (final s in visit.sets) {
        final day = trainingDay(s.time);
        days.add(day);
        final age = today.difference(calendar(day)).inDays;
        if (age < 42) buckets[5 - age ~/ 7].add(s);
        if (!s.time.isBefore(start)) {
          (visitsByDay[day] ??= <String>{}).add(visit.id);
        }
        if (!s.hasComparableLoad) continue;
        final prior = peaks[s.exercise];
        if (prior == null || s.improvesLoad(prior.kg)) peaks[s.exercise] = s;
      }
      for (final peak in peaks.values) {
        (peaksByExercise[peak.exercise] ??= []).add(peak.kg);
        final previous = best[peak.exercise];
        if (previous != null && !peak.improvesLoad(previous)) continue;
        best[peak.exercise] = peak.kg;
        if (previous != null && !peak.time.isBefore(start)) {
          records.add((peak: peak, previous: previous));
        }
      }
    }
    totalDays = days.length;
    weekly = [
      for (final bucket in buckets) bucket.isEmpty ? null : loadVolume(bucket),
    ];
    records.sort((a, b) => b.peak.time.compareTo(a.peak.time));
  }

  final DateTime now;
  TrainingSet? latest;
  LiftReport? challenge;
  bool allWithinWeek = false;
  int totalDays = 0;
  double totalVolume = 0;
  late final WorkoutDuration totalTime;
  late final List<DateTime> weekEnds;
  // null distinguishes missing records from a logged zero-load session.
  List<double?> weekly = List.filled(6, null);
  bool get hasTrend => weekly.nonNulls.length >= 2;
  String get comparison {
    final before = weekly[4];
    if (before == null) return '前 7 天无记录';
    if (before == 0) return '前 7 天为 0';
    final change = (metrics.volume - before) / before * 100;
    final percent = change.abs().toStringAsFixed(1);
    if (percent == '0.0') return '较前 7 天持平';
    return '较前 7 天 ${change > 0 ? "↑" : "↓"} $percent%';
  }

  final visitsByDay = <DateTime, Set<String>>{};
  final peaksByExercise = <String, List<double>>{};
  late final HomeMetrics metrics;
  int get sessions => metrics.sessions;
  int? daysAgo;
  late final Workout? active;
  final lastFocus = <TrainingFocus>{};
  final records = <WeightRecord>[];
}
