import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../exercise_catalog.dart';
import '../floor_swipe_row.dart';
import '../session_report.dart';
import '../today_set_editor.dart';
import '../training_log.dart';
import '../training_overview.dart' show trainingDay;
import '../workout.dart';
import 'report.dart';
import 'history_undo.dart';
import 'style.dart';

class HistoryDay extends StatefulWidget {
  const HistoryDay({
    super.key,
    required this.day,
    required this.history,
    required this.source,
    required this.amount,
    required this.commit,
    this.restored,
  });
  final DateTime day;
  final ReportHistory history;
  final List<TrainingSet> source;
  final String Function(double) amount;
  final HistoryDeletion? restored;
  final Future<void> Function(List<TrainingSet>, {HistoryDeletion? deletion})
  commit;
  @override
  State<HistoryDay> createState() => _HistoryDayState();
}

class _HistoryDayState extends State<HistoryDay> {
  final expanded = <(String, String)>{};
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

  @override
  void didUpdateWidget(HistoryDay oldWidget) {
    super.didUpdateWidget(oldWidget);
    final restored = widget.restored;
    if (restored != null && restored != oldWidget.restored) {
      expanded.add((restored.visit, restored.name));
    }
  }

  void remove(List<TrainingSet> targets, [int? index]) {
    final deletion = HistoryDeletion(widget.source, targets, index);
    final active = Workout.active(widget.history.records, widget.history.now);
    widget.commit(
      deletion.apply(widget.source),
      deletion: active?.id == deletion.visit ? null : deletion,
    );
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
          title: Text(
            weight
                ? '修改${s.loadTitle}（${options.unit}）'
                : '修改${measureLabel(s.unit)}',
          ),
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
                    if (weight &&
                        s.requiresPositiveLoad &&
                        parsed == 0 &&
                        s.kg != 0) {
                      return '${s.loadTitle}必须大于 0';
                    }
                    if (!(weight
                                ? RegExp(r'^\d+(?:\.\d{1,2})?$')
                                : RegExp(r'^\d+$'))
                            .hasMatch(raw) ||
                        parsed == null ||
                        parsed! > (!weight && s.measured ? 999999 : 999) ||
                        parsed! < (weight ? 0 : 1)) {
                      return weight
                          ? '请输入 0 至 999，最多两位小数'
                          : s.measured
                          ? '请输入 1 至 999999 的整数'
                          : '请输入 1 至 999 的整数';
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
    final limit = weight
        ? options.toKg(999)
        : row.measured
        ? 999999.0
        : 999.0;
    final delta = weight ? options.stepFor(row.exercise) : 1.0;
    final unit = weight ? options.unit : row.unit;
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
          tooltip:
              '${sign > 0 ? "增加" : "减少"}${weight ? row.loadTitle : measureLabel(row.unit)}',
          onPressed:
              next == n ||
                  n > limit ||
                  (weight && row.requiresPositiveLoad && next <= 0)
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
                          text: weight ? '${row.loadPrefix}$raw' : raw,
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
    return thumbnail(
      context,
      name,
      widget.history.figure,
      size: compact ? 32 : 39,
    );
  }

  Widget exercise(
    Workout visit,
    String name,
    List<TrainingSet> sets,
    bool duplicate,
  ) {
    final id = (visit.id, name);
    final first = trainingDay(visit.sets.first.time);
    final last = trainingDay(visit.sets.last.time);
    final start = visit.start.toLocal();
    final detail = [
      if (duplicate)
        '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')}',
      if (first != last)
        '${shortDate(first)} → ${shortDate(last)} · 本场 ${visit.sets.length} 组',
    ].join(' · ');
    final open = expanded.contains(id);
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
                  onTap: () => setState(() {
                    if (open) {
                      expanded.remove(id);
                    } else {
                      expanded.add(id);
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
                          child: Wrap(
                            spacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                name,
                                style: heading.copyWith(
                                  fontSize: compact ? 15 : 17,
                                ),
                              ),
                              if (detail.isNotEmpty)
                                Text(
                                  detail,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                            ],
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
                    remove: () => remove([s], i),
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
                          if (s.supportsLoad) step(s, i, true),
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
    final names = <String>{};
    final repeated = <String>{};
    final full = {for (final v in widget.history.visits) v.id: v};
    for (final visit in visits) {
      for (final name in displayExercises(visit.sets)) {
        if (!names.add(name)) repeated.add(name);
      }
    }
    final partial = visits.any((v) => full[v.id]!.sets.length != v.sets.length);
    final volume = loadVolume(rows);
    final totals = <String, int>{};
    for (final row in rows) {
      if (!row.measured && !row.assisted && row.kg > 0) continue;
      // Mobility scores are individual readings, not cumulative work.
      if (row.unit == '厘米' || row.unit == '度') continue;
      totals.update(row.unit, (n) => n + row.reps, ifAbsent: () => row.reps);
    }
    final prefix = partial ? '当日 ' : '';
    Widget metric(String n, String unit) => FittedBox(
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
    );
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceAround,
            runAlignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              metric('${visits.length}', '场'),
              metric('${rows.length}', '组'),
              if (volume > 0)
                metric('$prefix${widget.amount(volume)}', options.unit),
              for (final entry in totals.entries)
                metric('$prefix${entry.value}', entry.key),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final v in visits)
          for (final name in displayExercises(v.sets))
            exercise(
              full[v.id]!,
              name,
              v.sets.where((s) => s.exercise == name).toList(),
              repeated.contains(name),
            ),
      ],
    );
  }
}
