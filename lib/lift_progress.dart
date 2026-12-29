import 'session_report.dart';
import 'training_log.dart';
import 'workout.dart';

String? openingHint(
  LoadAdvice advice,
  double previous,
  double kg,
  GymOptions options,
) {
  if (kg != advice.kg || previous <= 0 || advice.status == '自重') return null;
  final range =
      '${options.weight(previous)} → ${options.weight(kg)} ${options.unit}';
  return switch (advice.status) {
    '可尝试自重' => '已沿用上次重量，也可尝试自重引体向上',
    '可减少辅助' => '上次各组都达到 ${options.goal.high} 次\n可以减少辅助 $range',
    '可增加辅助' => '连续两场各组都不足 ${options.goal.low} 次\n可以增加辅助 $range',
    '可加重' => '上次同重各组都达到 ${options.goal.high} 次\n可以试试 $range',
    '回调' => '连续两场同重各组都不足 ${options.goal.low} 次\n可回调 $range',
    _ => advice.near ? '上次接近目标上限，这次保持重量' : '沿用上次重量，按状态调整',
  };
}

typedef LiftBest = ({double previous, int visit});

/// [before] is the log before appending [saved], including earlier sets today.
LiftBest? weightBest(TrainingSet saved, Iterable<TrainingSet> before) {
  final current = workoutKey(saved);
  final visits = <String>{};
  double? peak;
  for (final row in before) {
    if (row.exercise != saved.exercise || !row.hasComparableLoad) continue;
    final id = workoutKey(row);
    if (id != current) {
      if (!row.time.isBefore(saved.time)) continue;
      visits.add(id);
    }
    if (peak == null || row.improvesLoad(peak)) peak = row.kg;
  }
  if (visits.isEmpty || peak == null || !saved.improvesLoad(peak)) return null;
  return (previous: peak, visit: visits.length + 1);
}

/// Both lists contain one exercise in chronological order.
String? repFeedback(
  List<TrainingSet> previous,
  List<TrainingSet> current,
  int goal,
  GymOptions options,
) {
  if (current.isEmpty || previous.isEmpty) return null;
  final kg = current.last.kg;
  final prior = previous.where((s) => s.kg == kg).toList();
  final matching = current.where((s) => s.kg == kg).toList();
  if (prior.length < matching.length) return null;
  if ((current.length == goal - 1 || current.length == goal) &&
      matching.length == current.length &&
      prior.length == goal &&
      previous.length == goal &&
      (previous.last.targetSets ?? goal) == goal &&
      (current.last.targetSets ?? goal) == goal) {
    final total = totalReps(prior);
    final done = totalReps(current);
    final needed = total + 1 - done;
    if (current.length == goal && done > total) {
      return '同重 $goal 组共 $done 次，比上次多 ${done - total} 次！';
    }
    if (current.length == goal - 1 &&
        needed > 0 &&
        needed <= options.goal.high) {
      return '上次共 $total 次 · 同重第 $goal 组做 $needed 次就能超过';
    }
  }
  final delta = matching.last.reps - prior[matching.length - 1].reps;
  if (delta == 0) return null;
  return '同重量第 ${matching.length} 组 · 比上次${delta > 0 ? '多' : '少'} ${delta.abs()} 次';
}
