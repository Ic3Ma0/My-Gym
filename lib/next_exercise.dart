import 'training_log.dart';

/// The plan is ordered for the day, but its progress belongs to this visit.
/// Resume after the selected exercise, wrapping once for skipped items.
({String name, int number})? nextExercise(
  Iterable<TrainingSet> rows,
  String workout,
  String current,
  Map<String, int> goals,
  Iterable<String> plan, {
  bool afterGoal = false,
}) {
  final counts = <String, int>{};
  final targets = <String, int>{...goals};
  for (final row in rows) {
    targets.putIfAbsent(row.exercise, () => row.targetSets ?? 3);
    if (row.workout == workout) {
      counts.update(row.exercise, (n) => n + 1, ifAbsent: () => 1);
    }
  }
  final names = plan.toList();
  final offset = names.indexOf(current) + 1;
  for (final name in [
    if (!afterGoal) current,
    ...names.skip(offset).where((n) => n != current),
    ...names.take(offset).where((n) => n != current),
  ]) {
    final done = counts[name] ?? 0;
    if (done < (targets[name] ?? 3)) return (name: name, number: done + 1);
  }
  return null;
}
