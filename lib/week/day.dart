import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../training_history.dart';
import '../training_log.dart';
import '../workout.dart';
import '../workout_summary.dart';
import 'report.dart';
import 'style.dart';

Future<void> showTrainingDay(
  BuildContext context,
  DateTime day,
  ReportHistory h,
) {
  final sets = h.days[day] ?? [];
  final visits = Workout.group(sets);
  final byName = <String, List<TrainingSet>>{
    for (final name in displayExercises(sets)) name: [],
  };
  var peak = 1;
  for (final set in sets) {
    byName[set.exercise]!.add(set);
    peak = max(peak, set.reps);
  }
  void summary(List<Workout> selected) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WorkoutSummary(
          visits: selected,
          day: day,
          rows: h.records,
          figure: h.figure,
          options: h.options,
        ),
      ),
    );
  }

  return reportSheet<void>(context, '${shortDate(day)}   ${weekday(day)}', [
    if (sets.isEmpty)
      const Text('当天没有训练记录')
    else ...[
      reportCard(
        context,
        Column(
          children: [
            for (final entry in byName.entries) ...[
              if (entry.key != byName.keys.first) const Divider(height: 1),
              _Action(
                sets: entry.value,
                h: h,
                peak: peak,
                best: h.bests[day]?.containsKey(entry.key) ?? false,
                visits: visits,
              ),
            ],
          ],
        ),
      ),
      for (final (i, v) in visits.indexed) ...[
        if (visits.length > 1)
          TextButton(
            onPressed: () => summary([v]),
            child: Text(
              '第 ${visits.length - i} 场 · ${TimeOfDay.fromDateTime(v.sets.first.time.toLocal()).format(context)} · ${v.sets.length} 组  ›',
            ),
          ),
        if (v.note != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('训练备注：${v.note}'),
          ),
      ],
      TextButton(
        onPressed: () => summary(visits),
        child: Text('完整成绩单  ›', style: TextStyle(color: gold(context))),
      ),
    ],
  ]);
}

class _Action extends StatefulWidget {
  const _Action({
    required this.sets,
    required this.h,
    required this.best,
    required this.peak,
    required this.visits,
  });
  final List<TrainingSet> sets;
  final List<Workout> visits;
  final ReportHistory h;
  final bool best;
  final int peak;
  @override
  State<_Action> createState() => _ActionState();
}

class _ActionState extends State<_Action> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final sets = widget.sets;
    final options = widget.h.options;
    final weights = sets.map((s) => s.kg).toSet();
    final mixed = weights.length > 1;
    final name = sets.first.exercise;
    final changes = [
      for (final (i, s) in sets.indexed)
        if (i == 0 || s.kg != sets[i - 1].kg) options.weight(s.kg),
    ];
    final prefix = sets.length >= 5 ? '${sets.length} 组 · ' : '';
    final range = changes.length == 2
        ? changes.join(' → ')
        : mixed
        ? '${options.weight(weights.reduce(min))}–${options.weight(weights.reduce(max))}'
        : options.weight(weights.first);
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    Widget bars() => LayoutBuilder(
      builder: (_, box) {
        final width = max(box.maxWidth, sets.length * (mixed ? 29.0 : 24.0));
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, s) in sets.indexed)
                  Expanded(
                    child: Semantics(
                      label:
                          '第 ${i + 1} 组，${options.weight(s.kg)} ${options.unit} × ${s.reps} 次',
                      excludeSemantics: true,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1),
                        child: Column(
                          children: [
                            scaled(
                              '${s.reps}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Container(
                              key: ValueKey(('reps', name, i)),
                              height: 36 * s.reps / widget.peak,
                              width: 13,
                              decoration: BoxDecoration(
                                color: c.onSurface.withValues(alpha: .76),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            if (mixed)
                              scaled(
                                options.weight(s.kg),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: c.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
    return LayoutBuilder(
      builder: (_, box) {
        final below = sets.length >= 5 || box.maxWidth < 270 || scale > 1.35;
        return Column(
          children: [
            Semantics(
              button: true,
              expanded: expanded,
              child: InkWell(
                onTap: () => setState(() => expanded = !expanded),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          thumbnail(context, name, widget.h.figure),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 6,
                                  children: [
                                    Text(
                                      '$prefix$range ${options.unit}',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: c.onSurfaceVariant,
                                      ),
                                    ),
                                    if (widget.best)
                                      Text(
                                        '新高',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: gold(context),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (!below)
                            SizedBox(
                              width:
                                  sets.length * min(box.maxWidth * .11, 36.0),
                              child: bars(),
                            ),
                        ],
                      ),
                      if (below) ...[const SizedBox(height: 12), bars()],
                    ],
                  ),
                ),
              ),
            ),
            if (expanded)
              for (final (i, s) in sets.indexed) ...[
                if (widget.visits.length > 1 &&
                    (i == 0 || workoutKey(sets[i - 1]) != workoutKey(s)))
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '第 ${widget.visits.length - widget.visits.indexWhere((v) => v.id == workoutKey(s))} 场 · ${TimeOfDay.fromDateTime(s.time.toLocal()).format(context)}',
                    ),
                  ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Text('第 ${i + 1} 组'),
                      const SizedBox(width: 6),
                      Expanded(
                        child: scaled(
                          '${options.weight(s.kg)} ${options.unit} × ${s.reps} 次',
                          alignment: Alignment.centerRight,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
          ],
        );
      },
    );
  }
}
