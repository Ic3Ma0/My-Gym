import 'training_log.dart';
import 'workout.dart';

int totalReps(Iterable<TrainingSet> sets) =>
    sets.fold(0, (sum, s) => sum + s.reps);

int? repChange(List<TrainingSet> before, List<TrainingSet> after) {
  if (before.isEmpty ||
      after.isEmpty ||
      before.last.unit != after.last.unit ||
      before.last.kg != after.last.kg) {
    return null;
  }
  if (after.last.measured) return after.last.reps - before.last.reps;
  final kg = after.last.kg;
  final old = before.where((s) => s.kg == kg);
  final current = after.where((s) => s.kg == kg);
  if (old.length != current.length) return null;
  return totalReps(current) - totalReps(old);
}

String signed(int n) => n > 0 ? '+$n' : '$n';

String setLine(List<TrainingSet> sets, GymOptions options) {
  final groups = <String>[];
  for (var i = 0; i < sets.length;) {
    final set = sets[i];
    final kg = set.kg;
    final reps = <int>[];
    while (i < sets.length && sets[i].kg == kg) {
      reps.add(sets[i++].reps);
    }
    final load =
        kg == 0 && !set.assisted && !set.bodyweightPullUp && !set.weightedPullUp
        ? '无负重'
        : set.loadLabel(options.weight(kg), options.unit);
    if (sets.first.measured) {
      groups.add(
        '${kg == 0 ? "" : "$load × "}${reps.join(" / ")} ${sets.first.unit}',
      );
      continue;
    }
    groups.add('$load × ${reps.join(' / ')}');
  }
  return groups.join('  ·  ');
}

class LiftReport {
  LiftReport(this.sets, this.previous, this.best, this.next);
  final List<TrainingSet> sets, previous;
  final bool best;
  final LoadAdvice? next;
  String get name => sets.first.exercise;
  int? get change => sets.last.measured ? null : repChange(previous, sets);
  double get peak => bestLoad(sets) ?? 0;
  List<TrainingSet> working(List<TrainingSet> rows) =>
      rows.where((s) => s.kg == sets.last.kg).toList();

  static List<LiftReport> build(
    List<TrainingSet> sets,
    List<TrainingSet> rows,
    GymOptions options, {
    required bool single,
  }) {
    if (sets.isEmpty) return [];
    final ids = sets.map(workoutKey).toSet();
    final earlier = rows
        .where(
          (s) =>
              !ids.contains(workoutKey(s)) && s.time.isBefore(sets.first.time),
        )
        .toList();
    final reports = <LiftReport>[];
    for (final name in displayExercises(sets)) {
      final current = sets.where((s) => s.exercise == name).toList();
      final past = earlier.where((s) => s.exercise == name).toList();
      final last = single ? Workout.group(past).firstOrNull : null;
      final previous = bestLoad(past);
      final best =
          previous != null && current.any((s) => s.improvesLoad(previous));
      reports.add(
        LiftReport(
          current,
          last?.sets ?? [],
          best,
          single && !current.last.measured
              ? loadAdvice(name, [...past, ...current], options)
              : null,
        ),
      );
    }
    return reports;
  }
}

double loadVolume(Iterable<TrainingSet> sets) => sets
    .where((s) => !s.measured && !s.assisted)
    .fold<double>(0, (sum, s) => sum + s.kg * s.reps);

String sessionTarget(
  List<TrainingSet> last,
  GymOptions options,
  double kg,
  int count, {
  bool compact = false,
}) {
  final target = options.goal;
  final same = last.where((s) => s.kg == kg);
  final total = totalReps(same);
  final addRep =
      last.isNotEmpty &&
      last.last.kg == kg &&
      same.length == count &&
      total < count * target.high &&
      same.every((s) => s.reps >= target.low);
  if (compact && last.isNotEmpty && last.last.kg == kg) {
    return addRep
        ? '同重 $count 组 · 共 ${total + 1} 次'
        : '同重 $count 组 × ${target.low}–${target.high} 次';
  }
  final load = kg == 0
      ? ''
      : '${last.lastOrNull?.loadPrefix ?? ""}${options.weight(kg)} ${options.unit} · ';
  return '$load$count 组 · ${addRep ? '争取合计 ${total + 1} 次' : '每组 ${target.low}–${target.high} 次'}';
}
