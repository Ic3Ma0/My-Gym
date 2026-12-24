import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../floor_swipe_row.dart';
import '../session_report.dart';
import '../today_set_editor.dart';
import '../training_log.dart';
import '../workout.dart';
import 'report.dart';
import 'style.dart';

class HistoryDay extends StatefulWidget {
  const HistoryDay({
    super.key,
    required this.day,
    required this.history,
    required this.source,
    required this.amount,
    required this.commit,
  });
  final DateTime day;
  final ReportHistory history;
  final List<TrainingSet> source;
  final String Function(double) amount;
  final Future<void> Function(List<TrainingSet>) commit;
  @override
  State<HistoryDay> createState() => _HistoryDayState();
}

class _HistoryDayState extends State<HistoryDay> {
  final collapsed = <(String, String)>{};
  GymOptions get options => widget.history.options;
  bool get compact => MediaQuery.sizeOf(context).width <= 360;
  ColorScheme get colors => Theme.of(context).colorScheme;
  // Restrict the existing day-scoped correction to the visible local day.
  DateTime get cutoff {
    final end = shiftDay(
      widget.day,
      1,
    ).subtract(const Duration(microseconds: 1));
    return end.isBefore(widget.history.now) ? end : widget.history.now;
  }

  void remove(List<TrainingSet> targets) {
    // Remove the entire selection before moving metadata. An older note may
    // otherwise replace a newer pending lock-screen set in the selection.
    final selected = targets.toSet();
    final next = widget.source.where((row) => !selected.contains(row)).toList();
    final visit = workoutKey(targets.first);
    final last = next.indexWhere((row) => workoutKey(row) == visit);
    if (last >= 0) {
      for (final row in targets) {
        if (row.finished case final end?) next[last] = next[last].finish(end);
        if (row.note.isNotEmpty) next[last] = next[last].noted(row.note);
      }
    }
    widget.commit(next);
  }

  String value(TrainingSet s, bool weight) {
    if (!weight) return '${s.reps}';
    if (!options.pounds) return s.weight;
    return options
        .display(s.kg)
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'\.?0+$'), '');
  }

  void change(TrainingSet s, bool weight, double number) {
    widget.commit(
      SetCorrection.edit(
        s,
        weight ? number : s.kg,
        weight ? s.reps : number.toInt(),
      ).apply(widget.source, cutoff),
    );
  }

  Future<void> edit(TrainingSet s, int index, bool weight) async {
    final form = GlobalKey<FormState>();
    final initial = value(s, weight);
    final result = await showDialog<double>(
      context: context,
      builder: (dialog) {
        double? parsed;
        void submit() {
          if (form.currentState!.validate()) Navigator.pop(dialog, parsed);
        }

        return AlertDialog(
          scrollable: true,
          title: Text(weight ? '修改重量（${options.unit}）' : '修改次数'),
          content: Form(
            key: form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${s.exercise} · 第 ${index + 1} 组'),
                TextFormField(
                  initialValue: initial,
                  autofocus: true,
                  selectAllOnFocus: true,
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: weight,
                  ),
                  onFieldSubmitted: (_) => submit(),
                  validator: (text) {
                    final raw = text?.trim() ?? '';
                    parsed = double.tryParse(raw);
                    if (!(weight
                                ? RegExp(r'^\d+(?:\.\d{1,2})?$')
                                : RegExp(r'^\d+$'))
                            .hasMatch(raw) ||
                        parsed == null ||
                        parsed! > 999 ||
                        parsed! < (weight ? 0 : 1)) {
                      return weight ? '请输入 0 至 999，最多两位小数' : '请输入 1 至 999 的整数';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('取消'),
            ),
            FilledButton(onPressed: submit, child: const Text('保存')),
          ],
        );
      },
    );
    if (mounted && result != null && result != double.parse(initial)) {
      change(s, weight, weight ? options.toKg(result) : result);
    }
  }

  Widget step(TrainingSet row, int i, bool weight) {
    final raw = value(row, weight);
    // Keep the stored precision when stepping. Only the label is rounded.
    final n = weight ? row.kg : row.reps.toDouble();
    final limit = weight ? options.toKg(999) : 999.0;
    final delta = weight ? options.toKg(options.stepFor(row.exercise)) : 1.0;
    final unit = weight ? options.unit : '次';
    Widget button(int sign) {
      final stepped = (n + sign * delta).clamp(weight ? 0.0 : 1.0, limit);
      final next = weight && !options.pounds
          ? double.parse(stepped.toStringAsFixed(2))
          : stepped;
      return SizedBox(
        width: compact ? 29 : 37,
        height: 47,
        child: IconButton(
          padding: EdgeInsets.zero,
          tooltip: '${sign > 0 ? "增加" : "减少"}${weight ? "重量" : "次数"}',
          onPressed: next == n || n > limit
              ? null
              : () => change(row, weight, next),
          icon: Icon(sign > 0 ? Icons.add : Icons.remove, size: 18),
        ),
      );
    }

    return Expanded(
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        child: Row(
          children: [
            button(-1),
            Expanded(
              child: InkWell(
                onTap: () => edit(row, i, weight),
                child: SizedBox(
                  height: 47,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text.rich(
                        TextSpan(
                          text: raw,
                          style: TextStyle(
                            fontSize: compact ? 16 : 17,
                            fontWeight: FontWeight.w600,
                          ),
                          children: [
                            TextSpan(
                              text: ' $unit',
                              style: TextStyle(
                                fontSize: 11,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            button(1),
          ],
        ),
      ),
    );
  }

  Widget pose(String name) {
    final image = thumbnail(
      context,
      name,
      widget.history.figure,
      size: compact ? 32 : 39,
    );
    if (colors.brightness == Brightness.light) return image;
    // Match the dark prototype's brightness and contrast on transparent poses.
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix([
        // dart format off
        1.512, 0, 0, 0, 20,
        0, 1.512, 0, 0, 20,
        0, 0, 1.512, 0, 20,
        0, 0, 0, 1, 0,
        // dart format on
      ]),
      child: image,
    );
  }

  Widget exercise(String visit, String name, List<TrainingSet> sets) {
    final id = (visit, name);
    final open = sets.length == 1 || !collapsed.contains(id);
    final peak = max(1, sets.map((s) => s.reps).reduce(max));
    return Padding(
      key: ValueKey(id),
      padding: const EdgeInsets.only(bottom: 10),
      child: reportCard(
        context,
        padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 10),
        Column(
          children: [
            FloorSwipeHeader(
              leaving: false,
              remove: () => remove(sets),
              child: Material(
                color: colors.surfaceContainer,
                child: InkWell(
                  onTap: () => sets.length == 1
                      ? edit(sets.first, 0, true)
                      : setState(() {
                          if (open) {
                            collapsed.add(id);
                          } else {
                            collapsed.remove(id);
                          }
                        }),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 68),
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 2 : 5,
                      vertical: 8,
                    ),
                    child: Row(
                      spacing: compact ? 6 : 9,
                      children: [
                        pose(name),
                        Expanded(
                          child: Text(
                            name,
                            style: heading.copyWith(
                              fontSize: compact ? 15 : 17,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: min(compact ? 48.0 : 72.0, sets.length * 9.0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (final (i, s) in sets.indexed)
                                Expanded(
                                  child: FractionallySizedBox(
                                    widthFactor: .67,
                                    child: Container(
                                      key: ValueKey(('reps', name, i)),
                                      height: max(3, 21 * s.reps / peak),
                                      decoration: BoxDecoration(
                                        color: colors.onSurface,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Text(
                          '${sets.length} 组',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        if (sets.length > 1)
                          Icon(
                            open
                                ? Icons.keyboard_arrow_up
                                : Icons.keyboard_arrow_down,
                            size: 18,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (open) ...[
              const Divider(height: 1),
              for (final (i, s) in sets.indexed)
                Padding(
                  key: ObjectKey(s),
                  padding: const EdgeInsets.only(top: 6),
                  child: FloorSwipeRow(
                    copy: null,
                    remove: () => remove([s]),
                    leaving: false,
                    entering: false,
                    child: ColoredBox(
                      color: colors.surfaceContainer,
                      child: Row(
                        spacing: compact ? 4 : 7,
                        children: [
                          SizedBox(
                            width: 21,
                            child: scaled(
                              '${i + 1}',
                              style: TextStyle(
                                fontSize: 13,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                          step(s, i, true),
                          step(s, i, false),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.history.days[widget.day] ?? [];
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 46),
        child: Column(
          spacing: 10,
          children: [
            Icon(Icons.bedtime_outlined, color: gold(context), size: 36),
            const Text('休息日', style: heading),
            const Text('当天没有训练记录'),
          ],
        ),
      );
    }
    final visits = Workout.group(rows).reversed;
    Widget metric(String n, String unit) => Flexible(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text.rich(
          TextSpan(
            text: n,
            style: TextStyle(
              fontSize: compact ? 21 : 24,
              fontWeight: FontWeight.w800,
            ),
            children: [
              TextSpan(
                text: ' $unit',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            metric('${visits.length}', '场'),
            metric('${rows.length}', '组'),
            metric(widget.amount(loadVolume(rows)), options.unit),
          ],
        ),
        const SizedBox(height: 12),
        for (final v in visits)
          for (final name in displayExercises(v.sets))
            exercise(
              v.id,
              name,
              v.sets.where((s) => s.exercise == name).toList(),
            ),
      ],
    );
  }
}
