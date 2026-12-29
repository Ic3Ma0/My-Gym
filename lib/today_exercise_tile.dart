import 'package:material_ui/material_ui.dart';

import 'design_system.dart';
import 'exercise_catalog.dart';
import 'floor_theme.dart';
import 'training_log.dart';
import 'workout.dart';

class TodayExerciseTile extends StatelessWidget {
  const TodayExerciseTile({
    super.key,
    required this.name,
    required this.current,
    required this.goal,
    required this.completed,
    required this.sets,
    required this.earlier,
    required this.ended,
    required this.options,
    required this.onSelect,
    required this.onAdd,
    required this.onEdit,
  });

  final String name;
  final bool current, ended;
  final int goal, completed;
  final List<TrainingSet> sets;
  final List<Workout> earlier;
  final GymOptions options;
  final VoidCallback? onSelect, onAdd;
  final void Function(TrainingSet row, int number, int goal)? onEdit;

  Widget progress(
    BuildContext context,
    int count,
    int target, {
    bool active = false,
  }) {
    if (count == 0) {
      return Text(
        ended ? '已结束' : '待练',
        style: TextStyle(color: context.floorColors.onSurfaceVariant),
      );
    }
    final prefix = active && earlier.isNotEmpty ? '本场 ' : '';
    final done = count >= target;
    final extra = count > target ? ' · 加练 ${count - target} 组' : '';
    final text = done ? '$prefix$target 组完成$extra' : '$prefix$count/$target 组';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (done)
          Padding(
            padding: EdgeInsets.only(right: 4),
            child: Icon(
              Icons.check_rounded,
              size: 17,
              color: context.floorColors.tertiary,
            ),
          ),
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              color: done
                  ? context.floorColors.tertiary
                  : context.floorColors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget header(BuildContext context) => Row(
    children: [
      if (current)
        Container(
          width: 3,
          height: 16,
          margin: const EdgeInsets.only(right: 8),
          decoration: BoxDecoration(
            color: context.floorColors.tertiary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      Expanded(
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 4,
          children: [
            Text(name, style: GymDesign.title),
            progress(context, completed, goal, active: true),
          ],
        ),
      ),
      IconButton(
        tooltip: '补记一组',
        onPressed: onAdd,
        icon: const Icon(Icons.add_rounded, size: 22),
        color: context.floorColors.onSurfaceVariant,
      ),
    ],
  );

  Widget reps(
    BuildContext context,
    TrainingSet row,
    int number,
    int target,
    String session,
  ) {
    final edit = onEdit == null ? null : () => onEdit!(row, number, target);
    final weight = row.kg == 0 && !row.requiresPositiveLoad
        ? '自重'
        : '${perDumbbell(name) ? "单只" : ""}${row.loadLabel(options.weight(row.kg), options.unit)}';
    return Semantics(
      container: true,
      button: true,
      enabled: edit != null,
      onTap: edit,
      label: '$name，$session，第$number组，$weight × ${row.reps} ${row.unit}',
      hint: '修改或删除',
      excludeSemantics: true,
      child: InkWell(
        onTap: edit,
        borderRadius: BorderRadius.circular(9),
        highlightColor: context.floorColors.tertiary.withValues(alpha: .18),
        splashColor: context.floorColors.tertiary.withValues(alpha: .24),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                row.measured ? '${row.reps} ${row.unit}' : '${row.reps}',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Group contiguous loads only. A return to the same weight starts a new
  // line, and the position within the original visit still identifies the set.
  Iterable<Widget> lines(
    BuildContext context,
    List<TrainingSet> rows,
    int target,
    String session,
  ) sync* {
    for (int i = 0; i < rows.length;) {
      final start = i;
      final kg = rows[i].kg;
      while (i < rows.length && rows[i].kg == kg) {
        i++;
      }
      final unit = perDumbbell(name) ? '${options.unit}/只' : options.unit;
      yield Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            height: 48,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text.rich(
                  TextSpan(
                    text: kg == 0 && !rows[start].requiresPositiveLoad
                        ? '自重'
                        : '${rows[start].loadPrefix}${options.weight(kg)}',
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                    children: [
                      if (kg != 0 || rows[start].requiresPositiveLoad)
                        TextSpan(
                          text: ' $unit',
                          style: TextStyle(
                            fontSize: 13,
                            color: context.floorColors.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 24,
            height: 48,
            child: Center(
              child: Text(
                '×',
                style: TextStyle(color: context.floorColors.onSurfaceVariant),
              ),
            ),
          ),
          Expanded(
            child: Wrap(
              children: [
                for (int n = start; n < i; n++)
                  reps(context, rows[n], n + 1, target, session),
              ],
            ),
          ),
        ],
      );
    }
  }

  String visitLabel(Workout visit) {
    final time = visit.start;
    return '${time.hour.toString().padLeft(2, "0")}:${time.minute.toString().padLeft(2, "0")} · ${visit.finished ? "已结束" : "此前场次"}';
  }

  @override
  Widget build(BuildContext context) => Material(
    color: current
        ? context.floorColors.surfaceContainerHigh
        : context.floorColors.surfaceContainer,
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onSelect,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header(context),
            if (completed > 0 && completed < goal)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Row(
                  children: [
                    for (int i = 0; i < goal.clamp(1, 12); i++)
                      Expanded(
                        child: Container(
                          height: 3,
                          margin: const EdgeInsets.only(right: 4),
                          decoration: BoxDecoration(
                            color: i * goal < completed * goal.clamp(1, 12)
                                ? context.floorColors.tertiary
                                : context.floorColors.outlineVariant,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ...lines(context, sets, goal, '本场'),
            if (sets.length != completed)
              Text(
                '本场跨日，仅列出今天的组',
                style: TextStyle(color: context.floorColors.onSurfaceVariant),
              ),
            for (final visit in earlier) ...[
              Divider(
                height: 16,
                endIndent: 12,
                color: context.floorColors.outlineVariant,
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  children: [
                    Text(
                      visitLabel(visit),
                      style: TextStyle(
                        fontSize: 13,
                        color: context.floorColors.onSurfaceVariant,
                      ),
                    ),
                    progress(
                      context,
                      visit.sets.length,
                      visit.sets.last.targetSets ?? 3,
                    ),
                  ],
                ),
              ),
              ...lines(
                context,
                visit.sets,
                visit.sets.last.targetSets ?? 3,
                visitLabel(visit),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
