import 'workout_duration.dart';

import 'package:material_ui/material_ui.dart';

import 'design_system.dart';
import 'training_effects.dart';

import 'figure_picker.dart';
import 'muscle_map.dart';
import 'training_log.dart';
import 'training_overview.dart';
import 'training_calendar.dart';
import 'training_history.dart';
import 'workout.dart';
import 'workout_summary.dart';

class WeekView extends StatefulWidget {
  const WeekView({
    super.key,
    required this.rows,
    required this.data,
    required this.figure,
    required this.options,
    required this.onTrainMuscle,
    this.onSaveNote,
  });
  final List<TrainingSet> rows;
  final TrainingOverview data;
  final DemoFigure figure;
  final GymOptions options;
  final ValueChanged<Muscle> onTrainMuscle;
  final Future<void> Function(String workout, String note)? onSaveNote;
  @override
  State<WeekView> createState() => _WeekViewState();
}

class _WeekViewState extends State<WeekView>
    with SingleTickerProviderStateMixin {
  bool workouts = false;
  int weeksAgo = 0;
  late final offset = AnimationController(
    vsync: this,
    lowerBound: -1,
    upperBound: 1,
    value: 0,
  );

  @override
  void dispose() {
    offset.dispose();
    super.dispose();
  }

  void settle(double velocity, {bool cancelled = false}) {
    final dx = offset.value;
    if (dx == 0) return;
    final advance =
        dx.abs() > .26 || (velocity.abs() > 450 && velocity.sign == dx.sign);
    final delta = !cancelled && advance ? dx.sign.toInt() : 0;
    offset
        .animateTo(
          delta.toDouble(),
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
        )
        .then((_) {
          if (!mounted) return;
          setState(() => weeksAgo += delta);
          offset.value = 0;
        });
  }

  Future<void> calendar(List<TrainingSet> records) async {
    final today = widget.data.today;
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => TrainingCalendar(
        initial: weekEnd(today, weeksAgo),
        today: today,
        days: records.map((row) => trainingDay(row.time)).toSet(),
      ),
    );
    if (!mounted || picked == null) return;
    setState(() => weeksAgo = weeksBefore(today, picked));
    await showTrainingDay(context, picked, records, widget.options);
  }

  @override
  Widget build(BuildContext context) {
    final records = widget.rows
        .where((row) => !row.time.isAfter(widget.data.now))
        .toList();
    // WeekView lives in a vertical ListView. Let that list measure the active
    // week; only build the adjacent week while the horizontal drag is visible.
    final pages = <int, Widget>{};
    Widget page(int index) =>
        pages.putIfAbsent(index, () => week(index, records));
    return LayoutBuilder(
      builder: (context, box) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) => offset.stop(),
        onHorizontalDragUpdate: (d) {
          offset.value = (offset.value + d.delta.dx / box.maxWidth).clamp(
            weeksAgo == 0 ? 0.0 : -1.0,
            1.0,
          );
        },
        onHorizontalDragEnd: (d) => settle(d.primaryVelocity ?? 0),
        onHorizontalDragCancel: () {
          if (!offset.isAnimating) settle(0, cancelled: true);
        },
        child: AnimatedBuilder(
          animation: offset,
          builder: (_, child) {
            final dx = offset.value;
            return ClipRect(
              child: Stack(
                children: [
                  IgnorePointer(
                    ignoring: dx != 0,
                    child: FractionalTranslation(
                      translation: Offset(dx, 0),
                      child: page(weeksAgo),
                    ),
                  ),
                  if (dx != 0)
                    Positioned(
                      top: 0,
                      left: (dx - dx.sign) * box.maxWidth,
                      width: box.maxWidth,
                      child: IgnorePointer(
                        child: page(weeksAgo + dx.sign.toInt()),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget week(int index, List<TrainingSet> records) {
    final end = weekEnd(widget.data.today, index);
    final days = List.generate(
      7,
      (i) => DateTime(end.year, end.month, end.day - 6 + i),
    );
    final until = DateTime(end.year, end.month, end.day + 1);
    final rows = records
        .where((s) => !s.time.isBefore(days.first) && s.time.isBefore(until))
        .toList();
    final data = index == 0
        ? widget.data
        : TrainingOverview(
            rows,
            until.subtract(const Duration(microseconds: 1)),
            widget.options,
          );
    final counts = data.coverage;
    final splitVisits = <String>{};
    final fullVisits = <String, Workout>{};
    if (workouts) {
      for (final visit in Workout.group(records)) {
        fullVisits[visit.id] = visit;
      }
      for (final row in records) {
        if (row.time.isBefore(days.first) || !row.time.isBefore(until)) {
          splitVisits.add(workoutKey(row));
        }
      }
    }
    final active = workouts && index == 0
        ? Workout.active(records, widget.data.now)?.id
        : null;
    final start = days.first;
    final dateRange = '${start.month}/${start.day} – ${end.month}/${end.day}';
    final sorted = Muscle.values.toList()
      ..sort(
        (a, b) => ((counts[a] ?? 0) / a.target).compareTo(
          (counts[b] ?? 0) / b.target,
        ),
      );
    final reached = sorted.where((m) => (counts[m] ?? 0) >= m.target).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => calendar(records),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              '${end.year} 年 ${end.month} 月',
                              style: GymDesign.title,
                            ),
                          ),
                          const Icon(Icons.expand_more, size: 20),
                        ],
                      ),
                      Text(
                        index == 0 ? '近 7 天 · $dateRange' : dateRange,
                        style: GymDesign.caption,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (index > 0)
              TextButton(
                onPressed: () {
                  offset.value = 0;
                  setState(() => weeksAgo = 0);
                },
                child: const Text('回今天'),
              )
            else
              Text(
                '左右滑动切周',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        SegmentedButton<bool>(
          style: SegmentedButton.styleFrom(
            shape: GymDesign.shape,
            textStyle: GymDesign.action,
            selectedBackgroundColor: Theme.of(context).colorScheme.primary,
            selectedForegroundColor: Theme.of(context).colorScheme.surface,
            foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          segments: const [
            ButtonSegment(value: false, label: Text('肌群')),
            ButtonSegment(value: true, label: Text('训练')),
          ],
          selected: {workouts},
          onSelectionChanged: (v) => setState(() => workouts = v.first),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                for (final day in days)
                  Expanded(
                    child: InkWell(
                      onTap: () => showTrainingDay(
                        context,
                        day,
                        records,
                        widget.options,
                      ),
                      child: Column(
                        children: [
                          Text(
                            '一二三四五六日'[day.weekday - 1],
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${day.day}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: data.setsPerDay.containsKey(day)
                                    ? Theme.of(context).colorScheme.tertiary
                                    : Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ),
                          if (index == 0)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                widget.options.days.contains(day.weekday)
                                    ? widget.options
                                              .focusOn(day.weekday)
                                              ?.label ??
                                          '训练'
                                    : data.setsPerDay.containsKey(day)
                                    ? '已练'
                                    : '休息',
                                style: const TextStyle(fontSize: 10),
                              ),
                            ),
                          Icon(
                            data.setsPerDay.containsKey(day)
                                ? Icons.check_circle
                                : index == 0 &&
                                      widget.options.days.contains(day.weekday)
                                ? Icons.circle_outlined
                                : Icons.remove,
                            size: 18,
                            color: data.setsPerDay.containsKey(day)
                                ? Theme.of(context).colorScheme.tertiary
                                : Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${data.setsPerDay[day] ?? 0}组',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Text('${rows.length} 组 · ${data.setsPerDay.length} 个训练日'),
        if (!workouts) ...[
          TrainingCard(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (_, box) => BodyMap(
                        onSelect: widget.onTrainMuscle,
                        figure: widget.figure,
                        counts: counts,
                        height: ((box.maxWidth - 8) / .824).clamp(0.0, 156.0),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${sorted.length - reached} 个部位待练',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text('$reached / ${sorted.length} 已达标'),
                        const SizedBox(height: 8),
                        for (final (label, color) in [
                          ('达标', onTarget),
                          ('接近', nearly),
                          ('待练', due),
                        ])
                          Row(
                            children: [
                              Icon(Icons.circle, size: 10, color: color),
                              const SizedBox(width: 6),
                              Text(label),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Text('主练计 1 组，协同发力计半组。点肌群可查看可练动作。'),
          for (final m in sorted)
            InkWell(
              onTap: () => widget.onTrainMuscle(m),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  children: [
                    SizedBox(width: 76, child: Text(m.label)),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: ((counts[m] ?? 0) / m.target).clamp(0, 1),
                        color: balanceColor(m, counts[m] ?? 0),
                      ),
                    ),
                    SizedBox(
                      width: 66,
                      child: Text(
                        '${setCount(counts[m] ?? 0)} / ${m.target} 组',
                        textAlign: TextAlign.end,
                      ),
                    ),
                    const Icon(Icons.chevron_right, size: 16),
                  ],
                ),
              ),
            ),
          if (data.unclassified > 0) Text('含自定义动作的训练也计入总组数。'),
        ] else ...[
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 60),
              child: Center(
                child: Text(index == 0 ? '近 7 天还没有训练。' : '本周没有训练记录'),
              ),
            ),
          for (final visit in Workout.group(rows))
            ListTile(
              title: Text(
                '${visit.sets.first.time.toLocal().month} 月 ${visit.sets.first.time.toLocal().day} 日 · ${visit.counts.keys.first}',
              ),
              subtitle: Text(
                '${active == visit.id ? "进行中 · " : ""}${WorkoutDuration([fullVisits[visit.id] ?? visit], from: days.first, until: until, now: widget.data.now).summary} · ${visit.sets.length} 组 · ${visit.counts.length} 个动作',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: active == visit.id || splitVisits.contains(visit.id)
                  ? () => showTrainingDay(
                      context,
                      trainingDay(visit.sets.first.time),
                      records,
                      widget.options,
                    )
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => WorkoutSummary(
                          visits: [visit],
                          rows: records,
                          figure: widget.figure,
                          options: widget.options,
                          onSaveNote: widget.onSaveNote,
                        ),
                      ),
                    ),
            ),
        ],
      ],
    );
  }
}
