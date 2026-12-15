import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'training_effects.dart';

import 'figure_picker.dart';
import 'muscle_map.dart';
import 'training_log.dart';
import 'training_overview.dart';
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
  });
  final List<TrainingSet> rows;
  final TrainingOverview data;
  final DemoFigure figure;
  final GymOptions options;
  final ValueChanged<Muscle> onTrainMuscle;
  @override
  State<WeekView> createState() => _WeekViewState();
}

class _WeekViewState extends State<WeekView> {
  bool workouts = false;
  @override
  Widget build(BuildContext context) {
    final today = widget.data.today,
        days = List.generate(
          7,
          (i) => DateTime(today.year, today.month, today.day - 6 + i),
        );
    final rows = widget.rows
        .where(
          (s) =>
              !trainingDay(s.time).isBefore(days.first) &&
              !s.time.isAfter(DateTime.now()),
        )
        .toList();
    final counts = widget.data.coverage;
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
        Text(
          '近 7 天 · ${days.first.month}/${days.first.day} – ${today.month}/${today.day}',
        ),
        const SizedBox(height: 10),
        SegmentedButton<bool>(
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
                    child: Column(
                      children: [
                        Text('一二三四五六日'[day.weekday - 1]),
                        Text(
                          widget.options.days.contains(day.weekday)
                              ? widget.options.focusOn(day.weekday)?.label ??
                                    '训练'
                              : '休息',
                          style: const TextStyle(fontSize: 10),
                        ),
                        Icon(
                          widget.data.setsPerDay.containsKey(day)
                              ? Icons.check_circle
                              : widget.options.days.contains(day.weekday)
                              ? Icons.circle_outlined
                              : Icons.remove,
                          size: 18,
                          color: widget.data.setsPerDay.containsKey(day)
                              ? gold
                              : mutedText,
                        ),
                        Text(
                          '${widget.data.setsPerDay[day] ?? 0}组',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        Text('${rows.length} 组 · ${widget.data.setsPerDay.length} 个训练日'),
        if (!workouts) ...[
          TrainingCard(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    child: BodyMap(
                      figure: widget.figure,
                      counts: counts,
                      height: 156,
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
          if (widget.data.unclassified > 0) Text('含自定义动作的训练也计入总组数。'),
        ] else ...[
          if (rows.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text('近 7 天还没有训练。'),
            ),
          for (final visit in Workout.group(
            widget.rows,
          ).where((w) => !trainingDay(w.sets.last.time).isBefore(days.first)))
            ListTile(
              title: Text(
                '${visit.start.month} 月 ${visit.start.day} 日 · ${visit.counts.keys.first}',
              ),
              subtitle: Text(
                '${Workout.active(widget.rows, DateTime.now())?.id == visit.id ? "进行中 · " : ""}${visit.minutes} 分钟 · ${visit.sets.length} 组 · ${visit.counts.length} 个动作',
              ),
              trailing: const Icon(Icons.chevron_right),
              enabled:
                  Workout.active(widget.rows, DateTime.now())?.id != visit.id,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => WorkoutSummary(
                    visits: [visit],
                    rows: widget.rows,
                    figure: widget.figure,
                    options: widget.options,
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}
