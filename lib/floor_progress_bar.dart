import 'package:material_ui/material_ui.dart';

import 'design_system.dart';
import 'exercise_library.dart';
import 'figure_picker.dart';
import 'workout_summary.dart';
import 'floor_set_editor.dart';
import 'floor_swipe_row.dart';
import 'floor_theme.dart';
import 'pose_demo.dart';
import 'rest_notification.dart';
import 'today_set_editor.dart';
import 'today_training_plan.dart';
import 'training_log.dart';
import 'training_overview.dart';
import 'workout.dart';

class FloorProgressBar extends StatelessWidget {
  const FloorProgressBar({super.key, required this.today, required this.open});
  final TodayTraining today;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 5, 16, 0),
    child: Material(
      color: const Color(0xff202124),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open,
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          child: Row(
            spacing: 6,
            children: [
              const Icon(
                Icons.monitor_heart_outlined,
                size: 16,
                color: Color(0xffebcb89),
              ),
              Expanded(
                child: FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '已练 ${today.count} 组 · ${today.actual.length} 个动作',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right,
                size: 16,
                color: Color(0xffebcb89),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<bool> showFloorEditor(BuildContext context, FloorEditor editor) async {
  final result = await showModalBottomSheet<Object>(
    context: context,
    isScrollControlled: true,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    showDragHandle: false,
    sheetAnimationStyle: GymDesign.sheetMotion(context),
    builder: (ctx) => FractionallySizedBox(
      heightFactor: MediaQuery.sizeOf(ctx).height < 570 ? 1 : .94,
      child: editor,
    ),
  );
  if (!context.mounted) return false;
  if (result is String) editor.onSelect(result);
  if (result is! (Workout, List<TrainingSet>)) return false;
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => WorkoutSummary(
        visits: [result.$1],
        rows: result.$2,
        figure: editor.figure,
        options: editor.options,
        onSaveNote: (id, note) async {
          editor.onSaved(await editor.log.saveNote(id, note));
        },
      ),
    ),
  );
  return true;
}

class FloorEditor extends StatefulWidget {
  const FloorEditor({
    super.key,
    required this.rows,
    required this.now,
    required this.log,
    required this.options,
    required this.figure,
    required this.onSaved,
    required this.onSelect,
    required this.store,
    this.onPlanned,
    this.current,
    this.currentId,
    this.insight,
  });
  final ValueChanged<String> onSelect;
  final TodayTrainingPlan store;
  final void Function(DateTime, Set<String>)? onPlanned;
  final String? current, currentId, insight;
  final List<TrainingSet> rows;
  final DateTime now;
  final TrainingLog log;
  final GymOptions options;
  final DemoFigure figure;
  final ValueChanged<List<TrainingSet>> onSaved;
  @override
  State<FloorEditor> createState() => _FloorEditorState();
}

// Visual identities survive edits and note/finish transfers. Retiring rows stay
// in layout only until the exit animation ends, never in totals or on disk.
class _Line {
  _Line(this.row, {this.entering = false});
  TrainingSet row;
  final bool entering;
  bool leaving = false, collapse = false;
  final key = GlobalKey();
}

class _FloorEditorState extends State<FloorEditor> {
  final scroll = ScrollController();
  late List<TrainingSet> rows = widget.rows;
  late Map<String, List<_Line>> groups = groupRows();
  Future<void> pending = Future.value();
  int revision = 0, writes = 0;
  String? error;
  bool closing = false;
  late DateTime now = widget.now;
  late final String sessionId =
      widget.currentId ??
      Workout.active(widget.rows, now)?.id ??
      now.toUtc().toIso8601String();
  late final SessionTargets? targets = SessionTargets.lookup(
    widget.log,
    sessionId,
  );
  TodayTraining get today => TodayTraining(rows, now);
  Set<String> plan = {};
  bool planning = true, planError = false;
  @override
  void initState() {
    super.initState();
    loadPlan();
  }

  Future<void> loadPlan() async {
    try {
      final names = await widget.store.read(now);
      if (mounted) {
        setState(() {
          plan = names;
          planError = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => planError = true);
    } finally {
      if (mounted) setState(() => planning = false);
    }
  }

  Future<void> arrange() async {
    if (planning || closing || writes > 0) return;
    if (planError) {
      setState(() => planning = true);
      await loadPlan();
      return;
    }
    final selected = await Navigator.push<Set<String>>(
      context,
      MaterialPageRoute(
        builder: floorRoute(
          (_) => ExerciseLibrary(
            choices: widget.options.choices([
              ?widget.current,
              ...plan,
              ...rows.map((r) => r.exercise),
            ]),
            planned: {...plan, ?widget.current},
            planFigure: widget.figure,
            logged: rows
                .where((r) => workoutKey(r) == sessionId)
                .map((r) => r.exercise)
                .toSet(),
          ),
        ),
      ),
    );
    if (!mounted || selected == null) return;
    if (trainingDay(DateTime.now()) != today.day) {
      setState(() => error = '日期已变化，请重新打开');
      return;
    }
    setState(() => planning = true);
    try {
      await widget.store.save(today.day, selected);
      widget.onPlanned?.call(today.day, selected);
      if (mounted) {
        setState(() {
          plan = selected;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => error = '安排未能保存，请重试');
    } finally {
      if (mounted) setState(() => planning = false);
    }
  }

  int goal(String name) =>
      targets?.extras[name] ??
      targets?.goals[name] ??
      rows.where((r) => r.exercise == name).firstOrNull?.targetSets ??
      3;

  Future<void> supplement(String name) async {
    if (writes > 0 || closing) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      showDragHandle: false,
      sheetAnimationStyle: GymDesign.sheetMotion(context),
      builder: floorSheet(
        (_) => TodaySetEditor(
          name: name,
          original: null,
          number: null,
          records: rows,
          goal: goal(name),
          currentId: sessionId,
          options: widget.options,
          save: (change) async {
            final time = DateTime.now();
            if (trainingDay(time) != today.day || !mounted) {
              throw StateError('日期已变化');
            }
            final version = revision;
            now = time;
            commit(change.apply(rows, time));
            groups = groupRows();
            await pending;
            if (revision != version) throw StateError('未能保存');
          },
        ),
      ),
    );
  }

  Map<String, List<_Line>> groupRows() {
    final actual = today.actual;
    return {
      for (final name
          in rows.map((s) => s.exercise).where(actual.containsKey).toSet())
        name: actual[name]!.map(_Line.new).toList(),
    };
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void commit(List<TrainingSet> next, {List<TrainingSet> removed = const []}) {
    final original = rows, version = revision;
    setState(() {
      rows = next;
      error = null;
      writes++;
    });
    // Serialize optimistic edits. On failure roll back the entire dependent
    // tail rather than letting a later gesture overwrite a concurrent save.
    pending = pending.then((_) async {
      if (version != revision) return;
      late final List<TrainingSet> saved;
      try {
        if (trainingDay(DateTime.now()) != trainingDay(now)) {
          throw StateError('日期已变化');
        }
        saved = await widget.log.saveCorrection(original, next);
      } catch (_) {
        revision++;
        if (mounted) {
          setState(() {
            rows = original;
            groups = groupRows();
            writes = 0;
            error = '未能保存，请关闭并重新核对日期和记录';
          });
        }
        return;
      }
      if (removed.isNotEmpty) await cancelRemovedRest(removed);
      if (mounted) {
        widget.onSaved(saved);
        setState(() => writes--);
      }
    });
  }

  // Keep the visual order stable while the exiting row still occupies space.
  // Corrections can also transfer a note or finish marker to another group.
  void change(
    _Line line, {
    bool copy = false,
    bool remove = false,
    double? kg,
    int? reps,
  }) {
    final row = line.row;
    if (line.leaving || !rows.contains(row) || closing) return;
    if (!copy &&
        !remove &&
        (kg ?? row.kg) == row.kg &&
        (reps ?? row.reps) == row.reps) {
      return;
    }
    final next = copy
        ? copyFloorSet(rows, row, now)
        : (remove
                  ? SetCorrection.delete(row)
                  : SetCorrection.edit(row, kg ?? row.kg, reps ?? row.reps))
              .apply(rows, now);
    final index = rows.indexOf(row);
    final list = groups[row.exercise]!;
    if (remove) {
      line.leaving = true;
      line.collapse =
          list.any((l) => !l.leaving) ||
          plan.contains(row.exercise) ||
          widget.current == row.exercise;
      if (MediaQuery.disableAnimationsOf(context)) {
        list.remove(line);
        if (list.isEmpty) groups.remove(row.exercise);
      }
    }
    if (copy) {
      final added = _Line(next[index], entering: true);
      list.insert(list.indexOf(line) + 1, added);
      follow(added);
    }
    final actual = TodayTraining(next, now).actual;
    for (final entry in groups.entries) {
      final live = entry.value.where((l) => !l.leaving);
      for (final (i, item) in live.indexed) {
        item.row = actual[entry.key]![i];
      }
    }
    commit(next, removed: remove ? [row] : const []);
  }

  void follow(_Line added) {
    Duration? start;
    void frame(Duration time) {
      final target = added.key.currentContext;
      if (!mounted || target == null || added.leaving || !scroll.hasClients) {
        return;
      }
      final box = target.findRenderObject()! as RenderBox;
      final viewport =
          scroll.position.context.storageContext.findRenderObject()!
              as RenderBox;
      final delta =
          box.localToGlobal(Offset(0, box.size.height), ancestor: viewport).dy -
          viewport.size.height +
          6;
      if (delta > 0) {
        scroll.jumpTo(
          (scroll.offset + delta.ceil()).clamp(
            0,
            scroll.position.maxScrollExtent,
          ),
        );
      }
      start ??= time;
      if (!MediaQuery.disableAnimationsOf(context) &&
          (time - start!).inMilliseconds < 330) {
        WidgetsBinding.instance.addPostFrameCallback(frame);
      }
    }

    WidgetsBinding.instance.addPostFrameCallback(frame);
  }

  Future<void> removeGroup(String name) async {
    final sets = today.actual[name]!.reversed.toList();
    if (!await confirmRemoval(context, sets) ||
        !mounted ||
        !sets.every(rows.contains)) {
      return;
    }
    final next = removeTodayExercise(rows, sets, now);
    commit(next, removed: sets);
    groups = groupRows();
  }

  Workout? get active {
    final visit = Workout.active(rows, now);
    return visit != null &&
            visit.id == sessionId &&
            trainingDay(visit.sets.last.time) == trainingDay(now)
        ? visit
        : null;
  }

  Future<void> close({bool finish = false, String? select}) async {
    if (closing) return;
    FocusScope.of(context).unfocus();
    await Future<void>.microtask(() {});
    if (!mounted || closing) return;
    setState(() => closing = true);
    final version = revision;
    await pending;
    if (!mounted) return;
    if (revision != version) {
      setState(() => closing = false);
      return;
    }
    if (!finish || active == null) {
      Navigator.pop(context, select);
      return;
    }
    try {
      final latest = await widget.log.read();
      final time = DateTime.now();
      final visit = Workout.active(latest, time);
      if (visit == null ||
          visit.id != sessionId ||
          trainingDay(time) != today.day ||
          trainingDay(visit.sets.last.time) != today.day) {
        throw StateError('场次已变化');
      }
      final last = latest.firstWhere((r) => workoutKey(r) == sessionId);
      final saved = await widget.log.saveCorrection(latest, [
        for (final row in latest) identical(row, last) ? row.finish(time) : row,
      ]);
      if (!RestNotification.enabled) {
        await RestNotification.request('sync', {
          'workout': sessionId,
          'finished': true,
        });
      }
      if (!mounted) return;
      widget.onSaved(saved);
      Navigator.pop(context, (
        Workout.group(saved).firstWhere((w) => w.id == sessionId),
        saved,
      ));
    } catch (_) {
      if (mounted) {
        setState(() {
          closing = false;
          error = '未能结束训练，请核对记录后重试';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, box) => panel(context, box.maxWidth));
  Widget panel(BuildContext context, double w) {
    final totals = today, c = context.floorColors;
    final waiting = {?widget.current, ...plan}.difference(groups.keys.toSet());
    final unchanged = identical(rows, widget.rows);

    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return PopScope(
      canPop: !closing && writes == 0 && inset == 0,
      child: Padding(
        padding: EdgeInsets.only(bottom: inset),
        child: Material(
          color: c.surface,
          clipBehavior: Clip.antiAlias,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                w * .03,
                inset > 0 ? 0 : 15,
                w * .03,
                10,
              ),
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: w * .015),
                    child: Row(
                      children: [
                        const Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '今日训练',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        if (unchanged && widget.insight != null)
                          Tooltip(
                            message: widget.insight!,
                            triggerMode: TooltipTriggerMode.tap,
                            child: const SizedBox.square(
                              dimension: 36,
                              child: Icon(Icons.info_outline, size: 18),
                            ),
                          ),
                        TextButton(
                          onPressed: planning || writes > 0 ? null : arrange,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            foregroundColor: c.tertiary,
                          ),
                          child: Text(
                            planError ? '重试安排' : '安排动作',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        IconButton.filledTonal(
                          tooltip: '关闭',
                          onPressed: close,
                          style: IconButton.styleFrom(
                            backgroundColor: c.surfaceContainer,
                            minimumSize: const Size.square(36),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: const Icon(Icons.close, size: 19),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: w * .015,
                      vertical: inset > 0 ? 2 : 9,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: FittedBox(
                            alignment: Alignment.centerLeft,
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${totals.count} 组　·　${totals.actual.length} 个动作',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FittedBox(
                            alignment: Alignment.centerRight,
                            fit: BoxFit.scaleDown,
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  const TextSpan(
                                    text: '总训练量　',
                                    style: TextStyle(fontSize: 13),
                                  ),
                                  TextSpan(
                                    text: totals.metrics.volumeText(
                                      widget.options,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  TextSpan(
                                    text: ' ${widget.options.unit}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(color: c.error, fontSize: 12),
                    ),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: scroll,
                      physics: const ClampingScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Column(
                        children: [
                          for (final name in {
                            ?widget.current,
                            ...groups.keys,
                            ...waiting,
                          })
                            group(name, groups[name] ?? const [], w),
                        ],
                      ),
                    ),
                  ),
                  if (inset == 0) ...[
                    const Divider(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: c.brightness == Brightness.dark
                              ? const Color(0xff404145)
                              : const Color(0xff202124),
                        ),
                        onPressed: () => close(finish: true),
                        child: FittedBox(
                          child: Text(
                            active == null
                                ? (widget.current == null ? '返回动作列表' : '返回训练')
                                : '结束训练',
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget group(String name, List<_Line> lines, double w) {
    final live = lines.where((l) => !l.leaving).toList(),
        c = context.floorColors;
    final asset = exerciseThumbnail(name, widget.figure);
    final waiting = lines.isEmpty;
    final leaving =
        !waiting && live.isEmpty && !lines.every((line) => line.collapse);
    final current = widget.current == name;
    final done = rows
        .where(
          (r) =>
              r.exercise == name &&
              workoutKey(r) == sessionId &&
              !r.time.isAfter(now),
        )
        .length;
    final target = goal(name);
    final earlier = Workout.group(
      (leaving ? lines : live)
          .map((line) => line.row)
          .where((r) => workoutKey(r) != sessionId),
    );
    final color = current ? c.surfaceContainerHigh : c.surfaceContainer;
    return FloorExtent(
      key: waiting ? ValueKey(name) : ObjectKey(lines),
      leaving: leaving,
      onRemoved: () => setState(() => groups.remove(name)),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: EdgeInsets.fromLTRB(w * .03, 6, w * .03, 12),
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: current ? c.tertiary : c.outlineVariant),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          children: [
            Row(
              spacing: 7,
              children: [
                if (current)
                  Container(
                    key: ValueKey('当前动作-$name'),
                    width: 3,
                    height: 20,
                    color: c.tertiary,
                  ),
                Container(
                  decoration: asset != null && c.brightness == Brightness.dark
                      ? BoxDecoration(
                          color: const Color(0xffeeeeed),
                          borderRadius: BorderRadius.circular(8),
                        )
                      : null,
                  width: w * .1,
                  height: 37,
                  child: asset == null
                      ? const Icon(Icons.fitness_center)
                      : Image.asset(asset, fit: BoxFit.contain),
                ),
                Expanded(
                  child: InkWell(
                    onTap: () => close(select: name),
                    onLongPress: live.isEmpty ? null : () => removeGroup(name),
                    child: Text(
                      name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                if (waiting)
                  IconButton(
                    tooltip: '补记一组',
                    onPressed: () => supplement(name),
                    icon: const Icon(Icons.add),
                  )
                else
                  TextButton.icon(
                    onLongPress: live.isEmpty ? null : () => supplement(name),
                    onPressed: live.isEmpty
                        ? null
                        : () => change(live.last, copy: true),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      foregroundColor: c.tertiary,
                      minimumSize: const Size(0, 42),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('再来一组', style: TextStyle(fontSize: 13)),
                  ),
              ],
            ),
            if (done > 0 || earlier.isEmpty)
              progress(done, target, prefix: earlier.isEmpty ? '' : '本场 '),
            for (final visit in earlier)
              progress(visit.sets.length, visit.sets.last.targetSets ?? 3),
            for (final line in lines)
              FloorExtent(
                key: line.key,
                entering: line.entering,
                leaving: line.collapse,
                onRemoved: () => setState(() {
                  lines.remove(line);
                  if (lines.isEmpty) groups.remove(name);
                }),
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: FloorSwipeRow(
                    copy: () => change(line, copy: true),
                    remove: () => change(line, remove: true),
                    leaving: line.leaving,
                    entering: line.entering,
                    child: setLine(
                      line,
                      line.leaving
                          ? lines.indexOf(line) + 1
                          : live.indexOf(line) + 1,
                      w,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget progress(int count, int target, {String prefix = ''}) {
    final c = context.floorColors;
    final done = count >= target;
    final extra = count > target ? ' · 加练 ${count - target} 组' : '';
    return Row(
      children: [
        if (done) Icon(Icons.check_rounded, size: 16, color: c.tertiary),
        Flexible(
          child: Text(
            count == 0
                ? '待练'
                : done
                ? '$prefix$target 组完成$extra'
                : '$prefix$count/$target 组',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: done ? c.tertiary : c.onSurfaceVariant,
            ),
          ),
        ),
        if (!done && count > 0) ...[
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              spacing: 3,
              children: [
                for (int i = 0; i < target.clamp(1, 12); i++)
                  Expanded(
                    child: Container(
                      height: 3,
                      decoration: BoxDecoration(
                        color: i * target < count * target.clamp(1, 12)
                            ? c.tertiary
                            : c.outlineVariant,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget setLine(_Line line, int n, double w) {
    final row = line.row, c = context.floorColors;
    final options = widget.options;
    final weight = options.pounds ? options.weight(row.kg) : row.weight;
    return ColoredBox(
      color: widget.current == row.exercise
          ? c.surfaceContainerHigh
          : c.surfaceContainer,
      child: SizedBox(
        height: 48,
        child: Row(
          spacing: w * (w <= 350 ? 0.01 : .017),
          children: [
            CircleAvatar(
              radius: w * .035,
              backgroundColor: c.surfaceContainerHigh,
              child: FittedBox(
                child: Text(
                  '$n',
                  style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
                ),
              ),
            ),
            for (final kg in [true, false])
              Expanded(
                flex: kg ? 118 : 100,
                child: _Nudge(
                  value: kg ? weight : row.reps.toString(),
                  unit: kg ? options.unit : '次',
                  width: w * .084,
                  invalid: () => setState(() => error = '输入无效，已保留原值'),
                  update: (value) => kg
                      ? change(line, kg: options.toKg(value))
                      : change(line, reps: value.toInt()),
                ),
              ),
            SizedBox(
              width: w * .09,
              child: IconButton(
                padding: EdgeInsets.zero,
                tooltip: '删除${row.exercise}第$n组',
                onPressed: () => change(line, remove: true),
                icon: Icon(
                  Icons.delete_outline,
                  size: 18,
                  color: c.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Nudge extends StatefulWidget {
  const _Nudge({
    required this.value,
    required this.unit,
    required this.width,
    required this.update,
    required this.invalid,
  });
  final String value, unit;
  final double width;
  final ValueChanged<double> update;
  final VoidCallback invalid;
  @override
  State<_Nudge> createState() => _NudgeState();
}

class _NudgeState extends State<_Nudge> {
  final focus = FocusNode();
  final input = TextEditingController();
  bool editing = false;
  bool get weight => widget.unit != '次';
  @override
  void initState() {
    super.initState();
    focus.addListener(() {
      if (!focus.hasFocus && editing) submit();
    });
  }

  @override
  void dispose() {
    focus.dispose();
    input.dispose();
    super.dispose();
  }

  void submit() {
    if (!editing) return;
    setState(() => editing = false);
    final text = input.text.trim();
    if (text == widget.value) return;
    final value = double.tryParse(text);
    if (value == null ||
        !RegExp(weight ? r'^\d{1,4}(\.\d{1,2})?$' : r'^\d{1,4}$')
            .hasMatch(text) ||
        value < (weight ? 0 : 1) ||
        value > 9999) {
      widget.invalid();
      return;
    }
    if (value != double.parse(widget.value)) widget.update(value);
  }

  Widget button(int sign) => SizedBox(
    width: widget.width,
    height: 46,
    child: IconButton(
      padding: EdgeInsets.zero,
      tooltip: '${sign > 0 ? "增加" : "减少"}${weight ? "重量" : "次数"}',
      icon: Icon(sign > 0 ? Icons.add : Icons.remove, size: 17),
      onPressed: () {
        final next = double.parse(widget.value) + sign * (weight ? 0.5 : 1);
        if (next >= (weight ? 0 : 1) && next <= 9999) {
          widget.update(double.parse(next.toStringAsFixed(2)));
        }
      },
    ),
  );
  @override
  Widget build(BuildContext context) {
    final c = context.floorColors;
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: editing ? c.tertiary.withValues(alpha: .12) : c.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          button(-1),
          Expanded(
            child: editing
                ? TextField(
                    controller: input,
                    focusNode: focus,
                    autofocus: true,
                    onTapOutside: (_) => focus.unfocus(),
                    onSubmitted: (_) => submit(),
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.numberWithOptions(
                      decimal: weight,
                    ),
                    decoration: const InputDecoration.collapsed(hintText: null),
                  )
                : InkWell(
                    onTap: () {
                      input.value = TextEditingValue(
                        text: widget.value,
                        selection: TextSelection(
                          baseOffset: 0,
                          extentOffset: widget.value.length,
                        ),
                      );
                      setState(() => editing = true);
                    },
                    child: SizedBox.expand(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: widget.value,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              TextSpan(
                                text: ' ${widget.unit}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: c.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                          semanticsLabel: '${widget.value} ${widget.unit}',
                        ),
                      ),
                    ),
                  ),
          ),
          button(1),
        ],
      ),
    );
  }
}
