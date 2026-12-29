import 'package:material_ui/material_ui.dart';

import 'exercise_catalog.dart';
import 'floor_theme.dart';
import 'set_value_stepper.dart';
import 'training_log.dart';
import 'training_overview.dart';
import 'workout.dart';

/// A correction is scoped to the exact list shown to the user. Rows with
/// identical values (and even identical timestamps) remain distinct.
class SetCorrection {
  const SetCorrection.edit(this.original, this.kg, this.reps) : addition = null;
  const SetCorrection.delete(this.original)
    : kg = null,
      reps = null,
      addition = null;
  const SetCorrection.add(this.addition)
    : kg = null,
      reps = null,
      original = null;
  final TrainingSet? original, addition;
  final double? kg;
  final int? reps;

  List<TrainingSet> apply(List<TrainingSet> records, DateTime now) {
    final result = [...records];
    final row = original ?? addition!;
    if (trainingDay(row.time) != trainingDay(now) || row.time.isAfter(now)) {
      throw StateError('日期已变化');
    }
    final id = workoutKey(row);
    if (addition != null) {
      var added = row;
      final source = result.indexWhere(
        (s) => workoutKey(s) == id && s.note.isNotEmpty,
      );
      if (source >= 0 && !result[source].time.isAfter(row.time)) {
        added = row.noted(result[source].note);
        result[source] = result[source].noted('');
      }
      if (row.finished != null) {
        // Only the last set carries the end of the visit.
        final previous = result.indexWhere(
          (s) => workoutKey(s) == id && s.finished != null,
        );
        if (previous >= 0) result[previous] = result[previous].withoutFinish();
      }
      final first = result.indexWhere((s) => !s.time.isAfter(row.time));
      result.insert(first < 0 ? result.length : first, added);
      return result;
    }
    final index = result.indexWhere((s) => identical(s, row));
    if (index < 0) throw StateError('记录已变化');
    if (kg != null) {
      result[index] = row.corrected(kg!, reps!);
    } else {
      result.removeAt(index);
      // A note can predate the end marker if more sets were recorded later.
      if (row.finished != null || row.note.isNotEmpty) {
        final last = result.indexWhere((s) => workoutKey(s) == id);
        if (last >= 0) {
          if (row.finished case final end?) {
            result[last] = result[last].finish(end);
          }
          if (row.note.isNotEmpty) result[last] = result[last].noted(row.note);
        }
      }
    }
    return result;
  }
}

TrainingSet supplement({
  String? exerciseId,
  required String name,
  required double kg,
  required int reps,
  required int goal,
  required Workout? visit,
  required String currentId,
  required DateTime now,
}) {
  final last = visit?.sets.last;
  final current = visit == null || (visit.id == currentId && !visit.finished);
  final end = last?.finished;
  // A backfill for an earlier visit must not extend it to the editing time.
  final time = current
      ? now
      : end != null && end.isAfter(last!.time)
      ? last.time.add(const Duration(microseconds: 1))
      : last!.time;
  if (trainingDay(time) != trainingDay(now)) throw StateError('场次不在今天');
  return TrainingSet(
    name,
    kg,
    reps,
    time,
    workout: visit == null ? currentId : last!.workout,
    finished: end,
    targetSets: goal,
    supplemental: true,
    exerciseId: exerciseId,
    exerciseRank: visit?.sets
        .where((s) => s.exercise == name && s.exerciseRank != null)
        .lastOrNull
        ?.exerciseRank,
  );
}

class TodaySetEditor extends StatefulWidget {
  const TodaySetEditor({
    super.key,
    required this.name,
    required this.records,
    required this.options,
    required this.currentId,
    required this.goal,
    required this.save,
    this.original,
    this.number,
  });
  final String name, currentId;
  final List<TrainingSet> records;
  final GymOptions options;
  final int goal;
  final TrainingSet? original;
  final int? number;
  final Future<void> Function(SetCorrection) save;
  @override
  State<TodaySetEditor> createState() => _TodaySetEditorState();
}

class _TodaySetEditorState extends State<TodaySetEditor> {
  late final day = trainingDay(DateTime.now());
  late final visits = Workout.group(
    widget.records.where((s) => trainingDay(s.time) == day),
  );
  late final choices = <String, Workout?>{
    widget.currentId: null,
    for (final w in visits) w.id: w,
  };
  late String selected = widget.original != null
      ? workoutKey(widget.original!)
      : visits
                .where((w) => w.sets.any((s) => s.exercise == widget.name))
                .firstOrNull
                ?.id ??
            widget.currentId;
  late double kg;
  late int reps;
  String? error;
  bool busy = false, confirming = false;
  bool get editing => widget.original != null;
  @override
  void initState() {
    super.initState();
    fill();
  }

  void fill() {
    final seed =
        widget.original ??
        choices[selected]?.sets
            .where((s) => s.exercise == widget.name)
            .lastOrNull ??
        widget.records.where((s) => s.exercise == widget.name).firstOrNull;
    final entry = widget.options.entry(widget.name);
    kg = !editing && entry?.supportsLoad == false
        ? 0
        : seed?.kg ??
              (entry?.requiresPositiveLoad == true ? entry!.presetKg : 0);
    reps = seed?.reps ?? widget.options.goal.low;
    error = null;
  }

  String weightLabel(double value) {
    if (widget.options.pounds) return widget.options.weight(value);
    if (value >= 1e21) return value.toString();
    // Don't snap a non-grid starting weight to the equipment increment.
    return value.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  String label(String id) {
    final visit = choices[id];
    if (visit == null) return '本场';
    final start = visit.start;
    final time =
        '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')}';
    return '${trainingDay(start) == day ? "" : "跨日 "}$time · ${id == widget.currentId
        ? "本场"
        : visit.finished
        ? "已结束"
        : "此前场次"}';
  }

  Future<void> submit({bool delete = false}) async {
    if (busy || confirming) return;
    final original = widget.original;
    final entry = widget.options.entry(widget.name);
    if (!delete &&
        kg == 0 &&
        original?.kg != 0 &&
        entry?.requiresPositiveLoad == true) {
      setState(() => error = '请填写${entry!.loadLabel}');
      return;
    }
    SetCorrection change;
    if (delete && original != null) {
      confirming = true;
      final ok = await showDialog<bool>(
        context: context,
        builder: floorRoute(
          (ctx) => AlertDialog(
            scrollable: true,
            title: Text('删除第 ${widget.number} 组？'),
            content: Text(
              '${widget.name} · ${original.result(widget.options.weight(original.kg), widget.options.unit)}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  '确认删除',
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
              ),
            ],
          ),
        ),
      );
      confirming = false;
      if (ok != true || !mounted || busy) return;
      change = SetCorrection.delete(original);
    } else {
      if (original != null) {
        change = SetCorrection.edit(original, kg, reps);
      } else {
        final visit = choices[selected];
        final target = visit?.sets
            .where((s) => s.exercise == widget.name)
            .lastOrNull
            ?.targetSets;
        if (trainingDay(DateTime.now()) != day) {
          setState(() => error = '日期已变化，请重新打开');
          return;
        }
        change = SetCorrection.add(
          supplement(
            exerciseId: widget.options.entry(widget.name)?.expanded == true
                ? widget.options.entry(widget.name)!.stableId
                : null,
            name: widget.name,
            kg: kg,
            reps: reps,
            goal: selected == widget.currentId
                ? widget.goal
                : target ?? widget.goal,
            visit: visit,
            currentId: widget.currentId,
            now: DateTime.now(),
          ),
        );
      }
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.save(change);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = '未能保存，请检查记录后重试';
        });
      }
    }
  }

  Widget header(BuildContext context) {
    final colors = context.floorColors;
    final time = choices[selected]?.start ?? DateTime.now();
    final clock = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        Icon(Icons.schedule_rounded, size: 16, color: colors.onSurfaceVariant),
        Text(
          '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
          style: TextStyle(color: colors.onSurfaceVariant, fontSize: 14),
        ),
        if (choices.length > 1) const Icon(Icons.expand_more, size: 16),
      ],
    );
    return Row(
      children: [
        Expanded(
          child: Text(
            widget.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 6),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * .35,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: choices.length == 1
                ? Semantics(label: label(selected), child: clock)
                : PopupMenuButton<String>(
                    tooltip: '所属场次',
                    enabled: !busy,
                    initialValue: selected,
                    itemBuilder: (_) => [
                      for (final id in choices.keys)
                        PopupMenuItem(value: id, child: Text(label(id))),
                    ],
                    onSelected: (id) {
                      if (id == selected) return;
                      setState(() {
                        selected = id;
                        fill();
                      });
                    },
                    child: SizedBox(height: 48, child: clock),
                  ),
          ),
        ),
        IconButton(
          tooltip: '关闭',
          onPressed: busy ? null : () => Navigator.pop(context),
          icon: Icon(Icons.close, color: colors.onSurfaceVariant, size: 20),
        ),
      ],
    );
  }

  Widget values() {
    final weight = SetValueStepper(
      compact: !editing,
      label: widget.options.entry(widget.name)?.requiresPositiveLoad == true
          ? widget.options.entry(widget.name)!.loadLabel
          : '重量',
      unit: widget.options.unit,
      value: kg,
      minimum: 0,
      step: widget.options.stepFor(widget.name),
      format: weightLabel,
      toKg: widget.options.toKg,
      onChanged: busy ? null : (v) => setState(() => kg = v),
    );
    final repsControl = SetValueStepper(
      compact: !editing,
      label: measureLabel(widget.options.unitFor(widget.name)),
      unit: widget.options.unitFor(widget.name),
      value: reps.toDouble(),
      minimum: 1,
      step: 1,
      format: (n) => n.round().toString(),
      onChanged: busy ? null : (v) => setState(() => reps = v.round()),
    );

    if (widget.original?.supportsLoad == false ||
        (!editing &&
            widget.options.entry(widget.name)?.supportsLoad == false)) {
      return repsControl;
    }
    return editing
        ? Column(spacing: 8, children: [weight, repsControl])
        : Row(
            spacing: 10,
            children: [
              Expanded(child: weight),
              Expanded(child: repsControl),
            ],
          );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          editing ? 20 : 14,
          editing ? 6 : 0,
          editing ? 20 : 14,
          18 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (editing) ...[
              Text(
                widget.name,
                style: TextStyle(color: context.floorColors.onSurfaceVariant),
              ),
              const SizedBox(height: 4),
              Text(
                '修改第 ${widget.number} 组',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                label(selected),
                style: TextStyle(color: context.floorColors.onSurfaceVariant),
              ),
            ] else
              header(context),
            SizedBox(height: editing ? 18 : 10),
            values(),
            if (editing) ...[
              const SizedBox(height: 6),
              Text(
                '左右滑动调整，点中间数字输入',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.floorColors.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            FilledButton(
              style: editing
                  ? null
                  : FilledButton.styleFrom(
                      backgroundColor:
                          context.floorColors.brightness == Brightness.dark
                          ? null
                          : const Color(0xff202124),
                      foregroundColor:
                          context.floorColors.brightness == Brightness.dark
                          ? null
                          : Colors.white,
                      minimumSize: const Size(48, 50),
                      textStyle: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
              onPressed: busy ? null : () => submit(),
              child: Text(editing ? '保存修改' : '补记一组'),
            ),
            if (editing)
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: busy ? null : () => Navigator.pop(context),
                    child: const Text('取消'),
                  ),
                  TextButton(
                    onPressed: busy ? null : () => submit(delete: true),
                    child: Text(
                      '删除此组',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    ),
  );
}

/// The log is newest first and uses stable time sorting. Insert immediately
/// before the source, even for tied timestamps, without replaying a lock event.
List<TrainingSet> copyFloorSet(
  List<TrainingSet> rows,
  TrainingSet source,
  DateTime now,
) {
  final index = rows.indexOf(source);
  if (index < 0 ||
      source.time.isAfter(now) ||
      trainingDay(source.time) != trainingDay(now)) {
    throw StateError('记录或日期已变化');
  }
  final next = [...rows];
  next[index] = source.withoutFinish().noted('');
  next.insert(
    index,
    // Carry optional exercise identifiers from imported records as well.
    TrainingSet.fromJson(
      source.toJson()
        ..remove('eventId')
        ..['supplemental'] = true,
    ),
  );
  return next;
}
