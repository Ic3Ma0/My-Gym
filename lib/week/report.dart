import 'package:flutter/foundation.dart' show mergeSort;

import '../exercise_catalog.dart';
import '../figure_picker.dart';
import '../muscle_map.dart';
import '../training_log.dart';
import '../training_overview.dart';
import '../workout.dart';
import '../workout_duration.dart';

DateTime shiftDay(DateTime day, int offset) =>
    DateTime(day.year, day.month, day.day + offset);
String shortDate(DateTime day) => '${day.month}/${day.day}';
String weekday(DateTime day) => '周${"一二三四五六日"[day.weekday - 1]}';
String monthName(DateTime day) => '${day.year} 年 ${day.month} 月';
String dayName(DateTime day) => '${monthName(day)} ${day.day} 日';

class ReportHistory {
  ReportHistory(List<TrainingSet> rows, this.now, this.options, this.figure)
    : records = rows.where((s) => !s.time.isAfter(now)).toList() {
    mergeSort(records, compare: (a, b) => b.time.compareTo(a.time));
    // Compare with earlier visits, not earlier warmups in the first visit.
    final peaks = <String, double>{};
    final firstVisits = <String, String>{};
    final multiple = <String>{};
    for (final s in records.reversed) {
      final day = trainingDay(s.time);
      (days[day] ??= []).add(s);
      if (!s.hasComparableLoad) continue;
      final name = s.exercise;
      final visit = workoutKey(s);
      if (firstVisits.putIfAbsent(name, () => visit) != visit) {
        multiple.add(name);
      }
      final previous = peaks[name];
      if (previous == null || s.improvesLoad(previous)) {
        if (previous != null && multiple.contains(name)) {
          (bests[day] ??= {})[name] = s.kg;
        }
        peaks[name] = s.kg;
      }
    }
  }
  final DateTime now;
  final GymOptions options;
  final DemoFigure figure;
  final List<TrainingSet> records;
  final days = <DateTime, List<TrainingSet>>{};
  final bests = <DateTime, Map<String, double>>{};
  String? recordSummary(DateTime day, {bool includeWeight = true}) {
    final records = bests[day];
    if (records == null) return null;
    if (records.keys.any(isAssistedPullUp)) {
      if (records.length > 1) return '${records.length} 项突破';
      return includeWeight
          ? '辅助 ${options.weight(records.values.single)} ${options.unit} 新低'
          : '辅助重量新低';
    }
    if (!includeWeight) return '重量新高';
    final peak = records.values.reduce((a, b) => a > b ? a : b);
    return '${options.weight(peak)} ${options.unit} 新高';
  }

  late final today = trainingDay(now);
  late final visits = Workout.group(records);
  WorkoutDuration duration(DateTime from, int length) => WorkoutDuration(
    visits,
    from: from,
    until: shiftDay(from, length),
    now: now,
  );
  List<DateTime> trainedIn(DateTime month) =>
      days.keys
          .where((d) => d.year == month.year && d.month == month.month)
          .toList()
        ..sort();

  // Prefer the most trained primary region, then its most frequent exercise.
  final _focus = <DateTime, DayFocus>{};
  DayFocus focus(DateTime day) =>
      _focus.putIfAbsent(day, () => DayFocus(days[day] ?? [], options));
}

class DayFocus {
  DayFocus(List<TrainingSet> sets, GymOptions options) {
    final weights = <TrainingFocus, int>{};
    final names = <String, int>{};
    final groups = <String, TrainingFocus>{};
    if (sets.isEmpty) {
      label = '';
      return;
    }
    for (final row in sets) {
      final focus = exerciseFocus(options.recordedEntry(row));
      if (focus == null) continue;
      groups[row.exercise] = focus;
      weights[focus] = (weights[focus] ?? 0) + 1;
      names[row.exercise] = (names[row.exercise] ?? 0) + 1;
    }
    for (final name in names.keys) {
      final score = weights[groups[name]]!;
      final best = weights[groups[exercise]] ?? 0;
      if (score > best ||
          (score == best && names[name]! > (names[exercise] ?? 0))) {
        exercise = name;
      }
    }
    exercise ??= sets.firstOrNull?.exercise;
    label = weights.isEmpty
        ? exercise ?? ''
        : weights.keys.map((f) => f.label).join(' · ');
  }
  String? exercise;
  late final String label;
}

class WeekMuscles {
  WeekMuscles(List<TrainingSet> rows, GymOptions options) {
    for (final row in rows) {
      final focus = exerciseFocus(options.recordedEntry(row));
      if (focus == null) continue;
      final group = groups[focus]!;
      group.primary++;
      group.days.add(trainingDay(row.time));
      (group.exercises[row.exercise] ??= []).add((set: row, primary: true));
    }
    for (final c in muscleContributions(rows, options)) {
      final n = c.primary ? 1.0 : .5;
      final m = c.muscle;
      counts[m] = (counts[m] ?? 0) + n;
      final group = groups[m.floorFocus]!;
      if (c.primary ||
          exerciseFocus(options.recordedEntry(c.set)) == m.floorFocus) {
        continue;
      }
      group.secondary += .5;
      group.days.add(trainingDay(c.set.time));
      (group.exercises[c.set.exercise] ??= []).add((
        set: c.set,
        primary: false,
      ));
    }
  }
  final counts = <Muscle, double>{};
  final groups = {for (final f in TrainingFocus.values) f: RegionStats(f)};
  List<RegionStats> get sorted => groups.values.toList()
    ..sort((a, b) {
      final order = b.total.compareTo(a.total);
      return order == 0 ? a.focus.index.compareTo(b.focus.index) : order;
    });
}

class RegionStats {
  RegionStats(this.focus);
  final TrainingFocus focus;
  int primary = 0;
  double secondary = 0;
  double get total => primary + secondary;
  final days = <DateTime>{};
  final exercises = <String, List<({TrainingSet set, bool primary})>>{};
}

extension Minutes on ReportHistory {
  String minutes(DateTime day, int length) {
    final elapsed = duration(day, length);
    final seconds = elapsed.duration.inSeconds;
    if (seconds == 0) return '—';
    return '${elapsed.estimated ? "约" : ""}${seconds < 60 ? "<1" : (seconds / 60).round()}';
  }
}

extension WeekTime on ReportHistory {
  List<(String, String)> elapsedParts(DateTime start, int length) {
    final elapsed = duration(start, length);
    final seconds = elapsed.duration.inSeconds;
    if (seconds == 0) return [('—', '')];
    final prefix = elapsed.estimated ? '约' : '';
    if (seconds < 60) return [('$prefix<1', '分钟')];
    final minutes = (seconds / 60).round();
    return [('$prefix${minutes ~/ 60}', '小时'), ('${minutes % 60}', '分钟')];
  }
}
