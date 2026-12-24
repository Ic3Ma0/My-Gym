import 'package:material_ui/material_ui.dart';

import 'floor_theme.dart';
import 'rest_notification.dart';
import 'today_set_editor.dart';
import 'training_log.dart';
import 'training_overview.dart';
import 'workout.dart';

List<TrainingSet> removeTodayExercise(
  List<TrainingSet> rows,
  List<TrainingSet> shown,
  DateTime now, {
  String? sessionId,
}) {
  final name = shown.first.exercise;
  final targets = rows.where(
    (s) =>
        s.exercise == name &&
        (sessionId == null || workoutKey(s) == sessionId) &&
        trainingDay(s.time) == trainingDay(now) &&
        !s.time.isAfter(now),
  );
  if (targets.length != shown.length || !targets.every(shown.contains)) {
    throw StateError('记录已变化');
  }
  // Remove oldest first so the visit's finish marker moves only once.
  for (final row in shown.reversed) {
    rows = SetCorrection.delete(row).apply(rows, now);
  }
  return rows;
}

Future<bool> confirmRemoval(
  BuildContext context,
  List<TrainingSet> sets,
) async {
  final day = trainingDay(sets.first.time);

  return await showDialog<bool>(
        context: context,
        builder: floorRoute(
          (ctx) => AlertDialog(
            scrollable: true,
            title: const Text('从今天移除？'),
            content: Text(
              '将删除${day.year}年${day.month}月${day.day}日'
              '本场「${sets.first.exercise}」的 ${sets.length} 组记录。'
              '\n其他场次、原计划和动作库不受影响。',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  '确认移除',
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
              ),
            ],
          ),
        ),
      ) ==
      true;
}

Future<void> editFloorSet(
  BuildContext context,
  TrainingOverview data,
  List<TrainingSet> rows,
  TrainingSet row,
  int number,
  Future<void> Function(SetCorrection) save,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.transparent,
  showDragHandle: false,
  builder: floorSheet(
    (_) => TodaySetEditor(
      name: row.exercise,
      original: row,
      number: number,
      records: rows,
      options: data.options,
      currentId: workoutKey(row),
      goal: row.targetSets ?? 3,
      save: save,
    ),
  ),
);

Future<void> cancelRemovedRest(Iterable<TrainingSet> removed) async {
  for (final row in removed) {
    if (row.workout == null || row.supplemental) continue;
    await RestNotification.request('sync', {
      'workout': row.workout,
      'source': restSource(row),
      'removed': true,
    });
  }
}
