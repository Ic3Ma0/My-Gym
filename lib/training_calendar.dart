import 'package:material_ui/material_ui.dart';

import 'training_log.dart';
import 'training_overview.dart';
import 'training_history.dart';
import 'workout.dart';

class TrainingCalendar extends StatefulWidget {
  const TrainingCalendar({
    super.key,
    required this.initial,
    required this.today,
    required this.days,
  });
  final DateTime initial, today;
  final Set<DateTime> days;

  @override
  State<TrainingCalendar> createState() => _TrainingCalendarState();
}

class _TrainingCalendarState extends State<TrainingCalendar> {
  late DateTime month = DateTime(widget.initial.year, widget.initial.month);

  @override
  Widget build(BuildContext context) {
    final today = widget.today;
    final latest = DateTime(today.year, today.month);
    final first = month.weekday - 1;
    final length = DateTime(month.year, month.month + 1, 0).day;
    void move(int delta) {
      final target = DateTime(month.year, month.month + delta);
      setState(() => month = target.isAfter(latest) ? latest : target);
    }

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    '训练月历',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, today),
                  child: const Text('今天'),
                ),
                const CloseButton(),
              ],
            ),
            Row(
              children: [
                IconButton(
                  tooltip: '上一年',
                  onPressed: () => move(-12),
                  icon: const Icon(Icons.keyboard_double_arrow_left),
                ),
                IconButton(
                  tooltip: '上个月',
                  onPressed: () => move(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${month.year} 年 ${month.month} 月',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '下个月',
                  onPressed: month == latest ? null : () => move(1),
                  icon: const Icon(Icons.chevron_right),
                ),
                IconButton(
                  tooltip: '下一年',
                  onPressed: month.year == today.year ? null : () => move(12),
                  icon: const Icon(Icons.keyboard_double_arrow_right),
                ),
              ],
            ),
            Row(
              children: [
                for (final label in '一二三四五六日'.split(''))
                  Expanded(
                    child: Center(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            for (int row = 0; row * 7 < first + length; row++)
              Row(
                children: [
                  for (int i = 1; i <= 7; i++)
                    Expanded(child: cell(context, row * 7 + i - first, length)),
                ],
              ),
            const SizedBox(height: 10),
            Text(
              '●  训练日',
              style: TextStyle(
                color: Theme.of(context).colorScheme.tertiary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget cell(BuildContext context, int n, int length) {
    if (n < 1 || n > length) return const SizedBox.shrink();
    final date = DateTime(month.year, month.month, n);
    final trained = widget.days.contains(date);
    final enabled = !date.isAfter(widget.today);
    final today = date == widget.today;
    return Semantics(
      label: '${month.year} 年 ${month.month} 月 $n 日${trained ? "，训练日" : ""}',
      button: true,
      enabled: enabled,
      excludeSemantics: true,
      onTap: enabled ? () => Navigator.pop(context, date) : null,
      child: InkWell(
        onTap: enabled ? () => Navigator.pop(context, date) : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 46),
          decoration: BoxDecoration(
            color: today
                ? Theme.of(context).colorScheme.surfaceContainerHigh
                : null,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$n',
                style: TextStyle(
                  color: enabled
                      ? Theme.of(context).colorScheme.onSurface
                      : Theme.of(context).colorScheme.outline,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 3),
              Icon(
                Icons.circle,
                size: 5,
                color: trained
                    ? Theme.of(context).colorScheme.tertiary
                    : Colors.transparent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showTrainingDay(
  BuildContext context,
  DateTime day,
  List<TrainingSet> rows,
  GymOptions options,
) {
  final visits = Workout.group(rows.where((s) => trainingDay(s.time) == day));
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${day.year} 年 ${day.month} 月 ${day.day} 日',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const CloseButton(),
              ],
            ),
            if (visits.isEmpty)
              Text(
                '当天没有训练记录',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            for (final (index, visit) in visits.indexed) ...[
              const Divider(height: 24),
              Text(
                '第 ${visits.length - index} 场 · ${TimeOfDay.fromDateTime(visit.sets.first.time.toLocal()).format(context)} · ${visit.sets.length} 组',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              if (visit.note case final note?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('训练备注：$note'),
                ),
              for (final exercise in visit.counts.keys) ...[
                const SizedBox(height: 12),
                Text(
                  exercise,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    for (final set in visit.sets.where(
                      (s) => s.exercise == exercise,
                    ))
                      Text(
                        '${options.weight(set.kg)} ${options.unit} × ${set.reps} 次',
                      ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    ),
  );
}
