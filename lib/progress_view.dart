import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'design_system.dart';
import 'training_effects.dart';

import 'gym_equipment.dart';
import 'figure_picker.dart';
import 'pose_demo.dart';
import 'exercise_catalog.dart';
import 'training_overview.dart';
import 'training_history.dart';
import 'training_log.dart';
import 'workout.dart';
import 'session_report.dart';

class ProgressView extends StatefulWidget {
  const ProgressView({
    super.key,
    required this.data,
    required this.figure,
    required this.options,
    required this.rows,
    required this.onTrain,
  });
  final TrainingOverview data;
  final DemoFigure figure;
  final GymOptions options;
  final List<TrainingSet> rows;
  final ValueChanged<String> onTrain;
  @override
  State<ProgressView> createState() => _ProgressViewState();
}

class _ProgressViewState extends State<ProgressView> {
  ProgressRange range = ProgressRange.eightWeeks;
  String filter = '全部';
  String? open;
  @override
  Widget build(BuildContext context) {
    final options = widget.options;
    final rows = range.select(widget.rows, widget.data.now);
    final history = exerciseHistory(rows).entries.map((e) {
      final visits = e.value;
      final days = [for (final v in visits) v.sets.last.time.toLocal()];
      final values = [for (final v in visits) v.sets.last.kg];
      final weightDiff = values.last - values.first;
      final reps = visits.length > 1 && weightDiff == 0
          ? repChange(visits.first.sets, visits.last.sets)
          : null;
      final diff = reps ?? weightDiff;
      return (
        name: e.key,
        reps: reps,
        days: days,
        values: values,
        state: days.length == 1
            ? '首次'
            : diff > 0
            ? '上升'
            : diff < 0
            ? '回调'
            : '持平',
      );
    }).toList()..sort((a, b) => b.days.last.compareTo(a.days.last));
    String date(DateTime d) => '${d.year}/${d.month}/${d.day}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: PopupMenuButton<ProgressRange>(
            tooltip: '选择统计范围',
            initialValue: range,
            onSelected: (value) => setState(() => range = value),
            itemBuilder: (_) => [
              for (final value in ProgressRange.values)
                CheckedPopupMenuItem(
                  value: value,
                  checked: range == value,
                  child: Text(value.label),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.date_range_outlined, size: 20),
                  const SizedBox(width: 8),
                  Text(range.label, style: GymDesign.title),
                  const Icon(Icons.expand_more),
                ],
              ),
            ),
          ),
        ),
        const Text('先看重量，同重量同组数再看次数', style: GymDesign.caption),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final f in ['上升', '持平', '回调'])
              ChoiceChip(
                shape: GymDesign.shape,
                label: Text('${history.where((e) => e.state == f).length} $f'),
                selected: filter == f,
                onSelected: (_) =>
                    setState(() => filter = filter == f ? '全部' : f),
              ),
          ],
        ),
        TextButton(
          onPressed: () => setState(() => filter = '全部'),
          child: Text('查看全部 ${history.length} 个动作'),
        ),
        if (history.isEmpty)
          Text(widget.rows.isEmpty ? '记下第一组后，这里会显示这个动作的重量变化。' : '所选时段没有训练记录')
        else if (!history.any((e) => filter == '全部' || e.state == filter))
          Text('所选时段没有$filter的动作'),
        for (final e in history.where(
          (e) => filter == '全部' || e.state == filter,
        ))
          TrainingCard(
            featured: open == e.name,
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                  leading: Builder(
                    builder: (context) {
                      final entry = catalog
                          .where((x) => x.name == e.name)
                          .firstOrNull;
                      final id = entry == null ? null : equipmentImage(entry);
                      final asset =
                          exerciseThumbnail(e.name, widget.figure) ??
                          (id == null
                              ? null
                              : 'assets/equipment-clay/list/$id.webp');
                      return SizedBox(
                        width: 38,
                        child: asset == null
                            ? const Icon(Icons.fitness_center)
                            : Image.asset(asset, fit: BoxFit.contain),
                      );
                    },
                  ),
                  title: Text(e.name),
                  subtitle: Text(
                    '${options.weight(e.values.last)} ${options.unit}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 36,
                        height: 18,
                        child: CustomPaint(
                          painter: _Chart(
                            Theme.of(context).colorScheme,
                            e.values,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        e.days.length == 1
                            ? '首次'
                            : e.reps != null
                            ? '${signed(e.reps!)} 次'
                            : e.values.first == 0
                            ? e.state
                            : '${e.values.last > e.values.first ? '+' : ''}${((e.values.last / e.values.first - 1) * 100).round()}%',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.tertiary,
                        ),
                      ),
                    ],
                  ),
                  onTap: () =>
                      setState(() => open = open == e.name ? null : e.name),
                ),
                if (open == e.name)
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('${e.days.length} 次训练 · 每场最后一组的工作重量'),
                        Builder(
                          builder: (context) {
                            final active = Workout.active(
                              rows,
                              widget.data.now,
                            );
                            if (active?.counts.containsKey(e.name) == true) {
                              return const Text('本场记录中 · 结束训练后更新下次建议');
                            }
                            final advice = loadAdvice(e.name, rows, options);
                            return Text(
                              '下次起始建议 · ${options.weight(advice.kg)} ${options.unit} · ${advice.status}',
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 82,
                          child: CustomPaint(
                            painter: _Chart(
                              Theme.of(context).colorScheme,
                              e.values,
                              grid: true,
                              dates: e.days,
                            ),
                          ),
                        ),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 10,
                          children: [
                            Text(date(e.days.first)),
                            if (trainingDay(e.days.first) !=
                                trainingDay(e.days.last))
                              Text(date(e.days.last)),
                          ],
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            icon: const Icon(Icons.fitness_center),
                            label: const Text('记录这个动作'),
                            onPressed: () => widget.onTrain(e.name),
                          ),
                        ),
                        for (var i = e.days.length - 1; i >= 0; i--)
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 10,
                            children: [
                              Text(
                                '${date(e.days[i])} · ${e.days[i].hour.toString().padLeft(2, '0')}:${e.days[i].minute.toString().padLeft(2, '0')}',
                              ),
                              Text(
                                '${options.weight(e.values[i])} ${options.unit}',
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Chart extends CustomPainter {
  final ColorScheme scheme;
  const _Chart(this.scheme, this.values, {this.grid = false, this.dates});
  final List<double> values;
  final bool grid;
  final List<DateTime>? dates;
  @override
  void paint(Canvas c, Size s) {
    final low = values.reduce(math.min), high = values.reduce(math.max);
    if (grid) {
      final rule = Paint()..color = scheme.outlineVariant;
      for (var i = 0; i <= 3; i++) {
        c.drawLine(
          Offset(0, i * (s.height - 1) / 3),
          Offset(s.width, i * (s.height - 1) / 3),
          rule,
        );
      }
    }
    final p = Paint()
      ..color = scheme.primary
      ..strokeWidth = grid ? 2 : 1.4;
    final path = Path();
    final points = <Offset>[];
    Offset? prev;
    for (var i = 0; i < values.length; i++) {
      final fraction = values.length == 1
          ? 0.5
          : dates == null
          ? i / (values.length - 1)
          : dates![i].difference(dates!.first).inMicroseconds /
                math.max(
                  1,
                  dates!.last.difference(dates!.first).inMicroseconds,
                );
      final point = Offset(
        2 + fraction * (s.width - 4),
        high == low
            ? s.height / 2
            : 3 + (high - values[i]) / (high - low) * (s.height - 6),
      );
      if (prev != null) {
        final corner = Offset(point.dx, prev.dy);
        path.lineTo(corner.dx, corner.dy);
        path.lineTo(point.dx, point.dy);
      } else {
        path.moveTo(point.dx, point.dy);
      }
      points.add(point);
      prev = point;
    }
    p.style = PaintingStyle.stroke;
    c.drawPath(path, p);
    p.style = PaintingStyle.fill;
    for (final point in points) {
      c.drawCircle(point, grid ? 2.4 : 1.2, p);
    }
    if (grid) {
      c.drawCircle(points.last, 3, Paint()..color = scheme.tertiary);
    }
  }

  @override
  bool shouldRepaint(_Chart old) =>
      old.scheme != scheme ||
      old.values != values ||
      old.grid != grid ||
      old.dates != dates;
}
