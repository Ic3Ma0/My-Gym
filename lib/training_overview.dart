import 'exercise_catalog.dart';
import 'muscle_map.dart';
import 'workout.dart';
import 'gym_equipment.dart';
import 'training_log.dart';

DateTime trainingDay(DateTime time) {
  final local = time.toLocal();
  return DateTime(local.year, local.month, local.day);
}

class TrainingOverview {
  TrainingOverview(
    List<TrainingSet> records,
    this.now, [
    this.options = const GymOptions(),
  ]) : today = trainingDay(now) {
    final weekStart = DateTime(today.year, today.month, today.day - 6);
    final progressStart = DateTime(today.year, today.month, today.day - 55);
    final recent = <TrainingSet>[];
    final categories = {
      for (final e in catalog) e.name: guideCategory(e),
      legacyBench: GuideCategory.chest,
    };
    for (final set in records) {
      if (set.time.isAfter(now)) continue;
      final day = trainingDay(set.time);
      if (day.isBefore(progressStart)) continue;
      final days = visits.putIfAbsent(set.exercise, () => {});
      final visit = set.workout == null
          ? day
          : DateTime.tryParse(set.workout!)?.toLocal() ?? day;
      final previous = days[visit];
      if (previous == null ||
          set.time.isAfter(previous.time) ||
          (set.time == previous.time && set.kg > previous.kg)) {
        days[visit] = set;
      }
      if (day.isBefore(weekStart)) continue;
      recent.add(set);
      if (day == today) (todayExercises[set.exercise] ??= []).add(set);
      setsPerDay.update(day, (n) => n + 1, ifAbsent: () => 1);
      final group = categories[set.exercise];
      if (group != null) {
        setsPerGroup.update(group, (n) => n + 1, ifAbsent: () => 1);
      } else {
        unclassified++;
      }
    }
    for (final exercise in exerciseChoices(todayExercises.keys)) {
      final sets = todayExercises[exercise.name];
      if (sets == null) continue;
      final custom = options.custom[exercise.name];
      final focus = primaryMuscle(
        custom == null
            ? exercise
            : Exercise(exercise.name, custom.region, '自定义'),
      )?.floorFocus;
      if (focus != null) {
        todaySetsByFocus[focus] = (todaySetsByFocus[focus] ?? 0) + sets.length;
      }
    }
    coverage = muscleCounts(recent, options);
  }
  late final Map<Muscle, double> coverage;
  final GymOptions options;
  final DateTime now, today;
  final todayExercises = <String, List<TrainingSet>>{};
  final todaySetsByFocus = <TrainingFocus, int>{};
  final setsPerDay = <DateTime, int>{};
  final setsPerGroup = <GuideCategory, int>{};
  final visits = <String, Map<DateTime, TrainingSet>>{};
  int unclassified = 0;

  List<Exercise> ranked(
    Set<String> excluded,
    Set<TrainingFocus>? scope, {
    Muscle? muscle,
  }) {
    final all = [
      ...catalog,
      for (final e in options.custom.entries)
        Exercise(e.key, e.value.region, '自定义'),
    ];
    final candidates = all.where((e) {
      if (options.custom.containsKey(e.name) && excluded.contains(e.name)) {
        return false;
      }
      final primary = primaryMuscle(e);
      if (muscle != null && primary != muscle) return false;
      if (scope != null && !scope.contains(primary?.floorFocus)) return false;
      return !requiredEquipment(e).any(excluded.contains);
    }).toList();
    double count(Exercise e) {
      final m = primaryMuscle(e);
      return m == null ? 1 : (coverage[m] ?? 0) / m.target;
    }

    candidates.sort((a, b) {
      final balance = count(a).compareTo(count(b));
      if (balance != 0) return balance;
      final aRecent = visits[a.name]?.length ?? 0;
      final bRecent = visits[b.name]?.length ?? 0;
      final familiar = bRecent.compareTo(aRecent);
      return familiar != 0
          ? familiar
          : all.indexOf(a).compareTo(all.indexOf(b));
    });
    final distinct = <Muscle?>{};
    final picks = candidates
        .where((e) => distinct.add(primaryMuscle(e)))
        .take(3)
        .toList();
    return [...picks, ...candidates.where((e) => !picks.contains(e))];
  }
}
