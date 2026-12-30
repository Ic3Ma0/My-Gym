import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'exercise_catalog.dart';
import 'design_system.dart';
import 'exercise_library.dart';
import 'figure_picker.dart';
import 'workout_summary.dart';
import 'floor_set_card.dart';
import 'floor_set_editor.dart';
import 'floor_swipe_row.dart';
import 'floor_theme.dart';
import 'floor_header.dart';
import 'floor_header_type.dart';
import 'routine_page.dart';
import 'workout_routine.dart';
import 'pose_demo.dart';
import 'rest_notification.dart';
import 'today_set_editor.dart';
import 'today_training_plan.dart';
import 'training_log.dart';
import 'training_overview.dart';
import 'workout.dart';
import 'week/history_undo.dart';

part 'floor_routines.dart';

class FloorProgressBar extends StatefulWidget {
  const FloorProgressBar({super.key, required this.today, required this.open});
  final TodayTraining today;
  final Future<void> Function() open;

  @override
  State<FloorProgressBar> createState() => _FloorProgressBarState();
}

class _FloorProgressBarState extends State<FloorProgressBar> {
  bool opening = false;
  double dy = 0;

  Future<void> expand() async {
    if (opening) return;
    opening = true;
    try {
      await widget.open();
    } finally {
      opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.floorColors;
    final dark = c.brightness == Brightness.dark;
    final accent = dark ? c.tertiary : const Color(0xffebcb89);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 5, 16, 0),
      child: GestureDetector(
        onVerticalDragStart: (_) => dy = 0,
        onVerticalDragUpdate: (d) => dy += d.delta.dy,
        onVerticalDragEnd: (d) {
          if (dy < -16 || (d.primaryVelocity ?? 0) < -220) expand();
        },
        child: Material(
          color: dark ? c.surfaceContainerHigh : const Color(0xff202124),
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: expand,
            child: Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              child: Row(
                spacing: 6,
                children: [
                  Icon(Icons.monitor_heart_outlined, size: 16, color: accent),
                  Expanded(
                    child: FittedBox(
                      alignment: Alignment.centerLeft,
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '已练 ${widget.today.count} 组 · ${widget.today.actual.length} 个动作',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: dark ? c.onSurface : Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right, size: 16, color: accent),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TodayTotals extends StatelessWidget {
  const _TodayTotals({required this.today, required this.options});

  final TodayTraining today;
  final GymOptions options;

  @override
  Widget build(BuildContext context) {
    final colors = context.floorColors;
    Widget metric(String value, String unit) => Text.rich(
      TextSpan(
        text: value,
        style: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          color: colors.onSurface,
        ),
        children: [
          TextSpan(
            text: ' $unit',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
      maxLines: 1,
    );

    // Scale the whole line together only when its natural width exceeds the panel.
    return LayoutBuilder(
      builder: (context, box) => FittedBox(
        fit: BoxFit.scaleDown,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: box.maxWidth),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            spacing: 16,
            children: [
              metric('${today.actual.length}', '个动作'),
              metric('${today.count}', '组'),
              metric(today.metrics.volumeText(options), options.unit),
            ],
          ),
        ),
      ),
    );
  }
}

Future<bool> showFloorEditor(BuildContext context, FloorEditor editor) async {
  final result = await showModalBottomSheet<Object>(
    context: context,
    isScrollControlled: true,
    enableDrag: false,
    useSafeArea: editor.onlyExercise != null,
    backgroundColor: Colors.transparent,
    showDragHandle: false,
    sheetAnimationStyle: GymDesign.sheetMotion(context),
    builder: (ctx) => editor.onlyExercise != null
        ? editor
        : FractionallySizedBox(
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
    this.currentTime = DateTime.now,
    required this.log,
    required this.options,
    required this.figure,
    required this.onSaved,
    required this.onSelect,
    required this.store,
    this.onPlanned,
    this.startWithPlans = false,
    this.searchSession,
    this.undo,
    this.current,
    this.currentId,
    this.onlyExercise,
    this.insight,
  });
  final ExerciseSearchSession? searchSession;
  final HistoryUndo? undo;
  final ValueChanged<String> onSelect;
  final TodayTrainingPlan store;
  final bool startWithPlans;
  final void Function(DateTime, TodayArrangement)? onPlanned;
  final String? current, currentId, insight, onlyExercise;
  final List<TrainingSet> rows;
  final DateTime now;
  final DateTime Function() currentTime;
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
  HistoryUndo? localUndo;
  HistoryUndo get undo => widget.undo ?? (localUndo ??= HistoryUndo());
  final scroll = ScrollController();
  late List<TrainingSet> rows = widget.rows;
  late Map<String, List<_Line>> groups = groupRows();
  late final expanded = <String>{?(widget.current ?? groups.keys.firstOrNull)};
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
  Set<String> plan = {}, removed = {};
  RoutineState routines = const RoutineState();
  TodayArrangement? priorRoutine;
  String? appliedTitle;
  Timer? routineTimer;

  // A fresh set explicitly resumes an exercise hidden earlier today.
  String? get current {
    final name = widget.current;
    if (!removed.contains(name)) return name;
    return rows.any(
          (row) =>
              row.exercise == name &&
              workoutKey(row) == sessionId &&
              !row.time.isAfter(now),
        )
        ? name
        : null;
  }

  List<String> order = [];

  List<String> get cards {
    final visible = {?current, ...groups.keys, ...plan};
    return {...order.where(visible.contains), ...visible}.toList();
  }

  bool loadingPlan = true, planError = false, savingPlan = false;
  late Future<void> planRead;
  // A route can be rebuilt while storage is unavailable. Keep the snapshot
  // with its log, never across training days.
  static final _repairs = Expando<({DateTime day, PlanRemoval layout})>();
  PlanRemoval? get restorePlan {
    final repair = _repairs[widget.log];
    return repair != null && repair.day == trainingDay(now)
        ? repair.layout
        : null;
  }

  bool get planning => loadingPlan || savingPlan;
  bool get editsLocked => closing || savingPlan || restorePlan != null;

  void reorder(int from, int to) {
    if (from == to || planning || planError || closing) return;
    final next = cards;
    next.insert(to, next.removeAt(from));
    saveLayout(plan, next, reordering: true);
  }

  void offerRoutineUndo(TodayArrangement before, String title) {
    setState(() {
      priorRoutine = before;
      appliedTitle = title;
    });
    if (scroll.hasClients) scroll.jumpTo(0);
    routineTimer?.cancel();
    routineTimer = Timer(const Duration(seconds: 6), () {
      if (mounted) setState(() => priorRoutine = null);
    });
  }

  void planChanged(TodayArrangement layout) {
    // TrainingPage handles its live session after choosing the next exercise.
    // Floor can reopen a draft without that parent, using the same targets.
    if (widget.onPlanned case final notify?) {
      notify(today.day, layout);
    } else {
      targets?.syncRoutine(layout, rows);
    }
  }

  Future<bool> saveLayout(
    Set<String> names,
    List<String> next, {
    bool reordering = false,
    Set<String>? hidden,
    RoutineState? updated,
    PlanRemoval? removal,
    bool rollback = false,
  }) async {
    if (trainingDay(widget.currentTime()) != today.day) {
      setState(() => error = '日期已变化，请重新打开');
      return false;
    }
    final before = snapshot;
    final previous = order;
    setState(() {
      order = next;
      savingPlan = true;
    });
    try {
      if (updated != null) {
        await widget.store.replace(
          today.day,
          before,
          TodayArrangement(names, next, hidden ?? removed, updated),
        );
      } else if (removal != null) {
        await removal.write(widget.store, today.day, rollback: rollback);
      } else {
        await widget.store.save(
          today.day,
          names,
          order: next,
          removed: hidden ?? removed,
        );
      }
    } on PlanConflict {
      try {
        final latest = await widget.store.layout(today.day);
        routines = latest.routines;
        priorRoutine = null;
        plan = latest.names;
        order = latest.order;
        removed = latest.removed;
        planChanged(latest);
        error = rollback ? null : '安排已更新，请核对后重试';
        return rollback;
      } catch (_) {
        order = previous;
        planError = true;
        return false;
      }
    } catch (_) {
      order = previous;
      error = reordering ? '顺序未能保存，请重试' : '安排未能保存，请重试';
      return false;
    } finally {
      if (mounted) setState(() => savingPlan = false);
    }
    removed = hidden ?? removed;
    plan = names;
    error = null;
    routines =
        updated ??
        (removal != null
            ? (rollback ? removal.before.routines : removal.after.routines)
            : routines.retain(names));
    priorRoutine = null;
    planChanged(snapshot);
    return true;
  }

  @override
  void initState() {
    super.initState();
    if (widget.onlyExercise == null || restorePlan != null) {
      planRead = loadPlan();
      if (widget.startWithPlans) {
        planRead.then((_) {
          if (mounted && canPlan) openRoutines();
        });
      }
    }
  }

  // If a log write and its compensating plan write both fail, do not
  // reload the half-committed layout or let a new edit overwrite it.
  Future<bool> restoreLayout(PlanRemoval removal) async {
    final before = removal.before;
    final log = widget.log;
    _repairs[log] = (day: today.day, layout: removal);
    final saved = await saveLayout(
      before.names,
      before.order,
      hidden: before.removed,
      removal: removal,
      rollback: true,
    );
    if (saved) _repairs[log] = null;
    if (!mounted) return saved;
    setState(() {
      planError = !saved;
      if (!saved) {
        routines = before.routines;
        plan = before.names;
        order = before.order;
        removed = before.removed;
        error = '未能保存，原安排待恢复，请重试安排';
      }
    });
    if (!saved) planChanged(before);
    return saved;
  }

  Future<void> loadPlan() async {
    try {
      if (restorePlan case final before?) {
        await restoreLayout(before);
        return;
      }
      final layout = await widget.store.layout(now);
      if (mounted) {
        setState(() {
          targets?.syncRoutine(layout, rows);
          routines = layout.routines;
          removed = layout.removed;
          plan = layout.names;
          order = layout.order;
          planError = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => planError = true);
    } finally {
      if (mounted) setState(() => loadingPlan = false);
    }
  }

  Future<void> arrange() async {
    if (planning || closing || writes > 0) return;
    if (planError) {
      setState(() => loadingPlan = true);
      planRead = loadPlan();
      await planRead;
      return;
    }
    final selected = await pickExercises(
      {...plan, ?current},
      logged: rows
          .where((r) => workoutKey(r) == sessionId)
          .map((r) => r.exercise)
          .toSet(),
    );
    if (!mounted || selected == null) return;
    final retained = order
        .where(
          (name) =>
              selected.contains(name) ||
              groups.containsKey(name) ||
              name == current,
        )
        .toList();
    await saveLayout(selected, retained, hidden: removed.difference(selected));
  }

  Future<Set<String>?> pickExercises(
    Set<String> selected, {
    required Set<String> logged,
  }) async {
    final latest = <String, TrainingSet>{};
    for (final row in rows) {
      latest[row.exercise] ??= row;
    }
    return Navigator.push<Set<String>>(
      context,
      MaterialPageRoute(
        builder: floorRoute(
          (_) => ExerciseLibrary(
            choices: widget.options.choices([
              ?widget.current,
              ...selected,
              ...rows.map((r) => r.exercise),
            ]),
            planned: selected,
            session: widget.searchSession,
            planFigure: widget.figure,
            options: widget.options,
            latest: latest,
            logged: logged,
          ),
        ),
      ),
    );
  }

  int goal(String name) =>
      targets?.extras[name] ??
      targets?.goals[name] ??
      routines.active?.exercises[name] ??
      rows.where((r) => r.exercise == name).firstOrNull?.targetSets ??
      3;

  Future<void> supplement(String name) async {
    if (writes > 0 || editsLocked) return;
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
            final time = widget.currentTime();
            if (trainingDay(time) != today.day || !mounted) {
              throw StateError('日期已变化');
            }
            final version = revision;
            now = time;
            commit(change.apply(rows, time));
            groups = groupRows();
            expanded.add(name);
            follow(groups[name]!.last);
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
    routineTimer?.cancel();
    exitTimer?.cancel();
    localUndo?.dispose();
    scroll.dispose();
    super.dispose();
  }

  void commit(
    List<TrainingSet> next, {
    List<TrainingSet> removed = const [],
    HistoryDeletion? deletion,
    HistoryDeletion? restore,
  }) {
    final original = rows, version = revision;
    setState(() {
      rows = next;
      priorRoutine = null;
      error = null;
      writes++;
    });
    // Serialize optimistic edits. On failure roll back the entire dependent
    // tail rather than letting a later gesture overwrite a concurrent save.
    pending = pending.then((_) async {
      if (version != revision) return;
      late final List<TrainingSet> saved;
      try {
        if (trainingDay(widget.currentTime()) != trainingDay(now)) {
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
      if (deletion != null) undo.remember(deletion, saved: saved);
      if (restore != null) undo.forget(restore);
      if (removed.isNotEmpty) await cancelRemovedRest(removed);
      if (mounted) {
        widget.onSaved(saved);
        setState(() => writes--);
      }
    });
  }

  Widget undoSlot() => HistoryUndoSlot(
    undo: undo,
    day: today.day,
    onUndo: editsLocked || writes > 0
        ? null
        : (entry) {
            if (editsLocked || writes > 0 || undo.latest(today.day) != entry) {
              return;
            }
            exitTimer?.cancel();
            exiting = null;
            commit(entry.restore(rows), restore: entry);
            groups = groupRows();
            expanded.add(entry.name);
          },
  );

  // A day card may contain several visits. Never infer a visit from the
  // exercise name alone, or change the current workout's plan on restore.
  void removeFinished(String name, String id) {
    if (editsLocked || writes > 0 || id == sessionId) return;
    final targets = today.actual[name]
        ?.where((r) => workoutKey(r) == id)
        .toList();
    if (targets == null || targets.isEmpty) return;
    final deletion = HistoryDeletion(rows, targets, null);
    commit(deletion.apply(rows), deletion: deletion, removed: targets);
    groups = groupRows();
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
    if (line.leaving || !rows.contains(row) || editsLocked) return;
    if (copy && row.requiresPositiveLoad && row.kg <= 0) {
      setState(() => error = '请先补上${row.loadTitle}再复制');
      return;
    }
    if (copy && row.bodyweightPullUp && row.kg > 0) {
      setState(() => error = '自重引体只记次数，挂重请另选「负重引体向上」');
      return;
    }
    if (!copy &&
        !remove &&
        (kg ?? row.kg) == row.kg &&
        (reps ?? row.reps) == row.reps) {
      return;
    }
    final deletion = remove && workoutKey(row) != sessionId
        ? HistoryDeletion(rows, [row], today.actual[row.exercise]!.indexOf(row))
        : null;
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
          current == row.exercise;
      if (MediaQuery.disableAnimationsOf(context)) {
        list.remove(line);
        if (list.isEmpty) groups.remove(row.exercise);
      }
    }
    if (copy) {
      final added = _Line(next[index], entering: true);
      list.insert(list.indexOf(line) + 1, added);
      expanded.add(row.exercise);
      follow(added);
    }
    final actual = TodayTraining(next, now).actual;
    for (final entry in groups.entries) {
      final live = entry.value.where((l) => !l.leaving);
      for (final (i, item) in live.indexed) {
        item.row = actual[entry.key]![i];
      }
    }
    commit(next, removed: remove ? [row] : const [], deletion: deletion);
    if (remove &&
        deletion == null &&
        widget.onlyExercise != null &&
        !actual.containsKey(row.exercise)) {
      // Wait for the final deletion. A failed write keeps the restored rows open.
      close();
    }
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

  // Keep the outgoing card in its slot through the same collapse as a set.
  // It is visual only; totals and the saved order use the live rows.
  ({String name, int index, List<_Line> lines, bool current})? exiting;
  Timer? exitTimer;

  Future<void> removeGroup(String name) async {
    if (closing || writes > 0 || planning || planError) return;
    final sets =
        today.actual[name]?.reversed
            .where((r) => workoutKey(r) == sessionId)
            .toList() ??
        <TrainingSet>[];
    final slot = (
      name: name,
      index: cards.indexOf(name),
      current: current == name,
      lines: groups[name] ?? <_Line>[],
    );
    final before = snapshot;
    final scheduled = current == name || plan.contains(name);
    final keptNames = {...plan}..remove(name);
    final after = TodayArrangement(keptNames, order, {
      ...removed,
      name,
    }, routines.retain(keptNames));
    final removal = scheduled && sets.isNotEmpty
        ? PlanRemoval(before, after, sets)
        : null;
    final version = revision;
    Future<void> apply() async {
      if (scheduled &&
          (!await saveLayout(
                after.names,
                after.order,
                hidden: after.removed,
                removal: removal,
              ) ||
              !mounted)) {
        return;
      }
      if (slot.index >= 0 &&
          slot.lines.length == sets.length &&
          !MediaQuery.disableAnimationsOf(context)) {
        setState(() => exiting = slot);
        // A fast scroll can dispose the list item before its onEnd callback.
        exitTimer?.cancel();
        exitTimer = Timer(
          FloorExtent.exitDuration,
          () => setState(() => exiting = null),
        );
      }
      if (sets.isEmpty) return;

      final next = removeTodayExercise(rows, sets, now, sessionId: sessionId);
      commit(next, removed: sets);
      groups = groupRows();
      await pending;
    }

    if (removal == null) {
      await apply();
    } else {
      try {
        await widget.log.withBackupLock(() async {
          try {
            await apply();
          } finally {
            await removal.release();
          }
        });
      } on StateError {
        if (mounted) setState(() => error = '正在保存，请重试');
        return;
      }
      if (removal.onDisk && revision == version) {
        try {
          await widget.store.layout(today.day);
          TodayTrainingPlan.changes.value++;
        } catch (_) {
          if (mounted) setState(() => planError = true);
        }
      }
    }
    if (mounted && revision != version) {
      exitTimer?.cancel();
      setState(() => exiting = null);
      if (removal == null) return;
      final failure = error;
      if (await restoreLayout(removal) && mounted) {
        setState(() => error = failure);
      }
    }
  }

  Workout? get active {
    final visit = Workout.active(rows, now);
    return visit?.id == sessionId ? visit : null;
  }

  Future<List<TrainingSet>> finishVisit(List<TrainingSet> latest) async {
    // Retrying after an interrupted acknowledgement must never write twice.
    if (latest.any((s) => workoutKey(s) == sessionId && s.finished != null)) {
      return latest;
    }
    final time = widget.currentTime();
    final visit = Workout.active(latest, time);
    if (visit == null ||
        visit.id != sessionId ||
        trainingDay(time) != today.day ||
        trainingDay(visit.sets.last.time) != today.day) {
      throw StateError('场次已变化');
    }
    final last = latest.firstWhere((r) => workoutKey(r) == sessionId);
    final ranks = {
      if (order.isNotEmpty)
        for (final (i, name) in cards.indexed) name: i,
    };
    TrainingSet finalize(TrainingSet row) {
      if (workoutKey(row) != sessionId) return row;
      final rank = ranks[row.exercise];
      final saved = rank == null ? row : row.ranked(rank);
      return identical(row, last) ? saved.finish(time) : saved;
    }

    final committed = await widget.log.saveCorrection(
      latest,
      latest.map(finalize).toList(),
    );
    // A successful read must still verify persistence. If that read alone
    // fails, use the committed snapshot including any merged inbox rows.
    try {
      return await widget.log.read();
    } catch (_) {
      return committed;
    }
  }

  Future<void> close({bool finish = false, String? select}) async {
    if (closing || savingPlan) return;
    FocusScope.of(context).unfocus();
    await Future<void>.microtask(() {});
    if (!mounted || closing || savingPlan) return;
    setState(() => closing = true);
    final version = revision;
    await pending;
    if (!mounted) return;
    if (revision != version) {
      setState(() => closing = false);
      return;
    }
    if (restorePlan case final before?) {
      final restored = await restoreLayout(before);
      if (!mounted) return;
      if (!restored) {
        // Yesterday's arrangement must not be written over a new day.
        if (trainingDay(widget.currentTime()) != today.day) {
          Navigator.pop(context);
        } else {
          setState(() => closing = false);
        }
        return;
      }
    }
    if (!finish || active == null) {
      Navigator.pop(context, select);
      return;
    }
    // Final ranks depend on the stored order, even when Finish is the
    // first interaction after opening the panel.
    await planRead;
    if (!mounted) return;
    if (planError) {
      setState(() => closing = false);
      return;
    }
    try {
      final latest = await widget.log.read();
      final saved = await finishVisit(latest);
      final ended = Workout.group(saved).firstWhere((w) => w.id == sessionId);
      if (!ended.finished) throw StateError('结束状态未保存');
      if (!RestNotification.enabled) {
        await RestNotification.request('sync', {
          'workout': sessionId,
          'finished': true,
        });
      }
      if (!mounted) return;
      widget.onSaved(saved);
      Navigator.pop(context, (ended, saved));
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
    final c = context.floorColors;
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return PopScope(
      canPop:
          restorePlan == null &&
          !savingPlan &&
          !closing &&
          writes == 0 &&
          inset == 0,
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
                inset > 0 ? 0 : 10,
                w * .03,
                10,
              ),
              child: widget.onlyExercise != null
                  ? exercisePanel(widget.onlyExercise!, w)
                  : todayPanel(w, inset),
            ),
          ),
        ),
      ),
    );
  }

  Widget todayPanel(double w, double inset) {
    final totals = today, c = context.floorColors;
    final names = cards;
    final slot = exiting;
    if (slot != null && !names.contains(slot.name)) {
      names.insert(slot.index.clamp(0, names.length), slot.name);
    }
    final insight = identical(rows, widget.rows) ? widget.insight : null;
    const title = Text(
      '今日训练',
      style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
    );

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: w * .015),
          child: Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: insight == null
                      ? title
                      : Tooltip(message: insight, child: title),
                ),
              ),
              if (!planError)
                RoutineShortcut(
                  key: const ValueKey('routine-shortcut'),
                  onPressed: canPlan ? openRoutines : null,
                ),
              TextButton.icon(
                onPressed: planning || writes > 0 ? null : arrange,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  foregroundColor: c.brightness == Brightness.dark
                      ? context.accentGold
                      : const Color(0xffa36b00),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                icon: Icon(
                  planError ? Icons.refresh_rounded : Icons.add_rounded,
                  size: 21,
                ),
                label: Text(planError ? '重试安排' : '动作'),
              ),
              const SizedBox(width: 4),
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
          padding: EdgeInsets.fromLTRB(
            w * .03,
            inset > 0 ? 0 : 12,
            w * .03,
            inset > 0 ? 4 : 22,
          ),
          child: _TodayTotals(today: totals, options: widget.options),
        ),
        if (error != null || planError)
          Text(
            error ?? '今日安排读取失败，请重试安排后再移除或结束训练',
            style: TextStyle(color: c.error, fontSize: 12),
          ),
        if (inset == 0 && (priorRoutine != null || routines.active != null))
          routineStatus(),
        Expanded(
          child: ReorderableListView(
            header: names.isEmpty && !planning && !planError
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 36),
                    child: Column(
                      spacing: 12,
                      children: [
                        const Text('还没有安排动作', style: GymDesign.title),
                        OutlinedButton.icon(
                          onPressed: canPlan ? openRoutines : null,
                          icon: const Icon(Icons.list_alt_rounded),
                          label: const Text('选择或新建计划'),
                        ),
                      ],
                    ),
                  )
                : null,
            scrollController: scroll,
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 6),
            buildDefaultDragHandles: false,
            onReorderItem: reorder,
            proxyDecorator: (child, index, animation) =>
                Material(type: MaterialType.transparency, child: child),
            children: [
              for (final (i, name) in names.indexed)
                group(
                  name,
                  slot?.name == name ? slot!.lines : groups[name] ?? const [],
                  w,
                  sortIndex:
                      slot == null &&
                          names.length > 1 &&
                          !planning &&
                          !planError &&
                          writes == 0 &&
                          !closing &&
                          inset == 0
                      ? i
                      : null,
                ),
            ],
          ),
        ),
        undoSlot(),
        if (inset == 0) ...[
          const Divider(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: c.brightness == Brightness.dark
                  ? null
                  : FilledButton.styleFrom(
                      backgroundColor: const Color(0xff202124),
                    ),
              onPressed: savingPlan ? null : () => close(finish: true),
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
    );
  }

  Widget group(String name, List<_Line> lines, double w, {int? sortIndex}) {
    final live = lines.where((l) => !l.leaving).toList();
    final waiting = lines.isEmpty;
    final dismissing = exiting?.name == name;
    final leaving =
        dismissing ||
        !waiting && live.isEmpty && !lines.every((line) => line.collapse);
    final current = dismissing ? exiting!.current : this.current == name;
    final done = rows
        .where(
          (r) =>
              r.exercise == name &&
              workoutKey(r) == sessionId &&
              !r.time.isAfter(now),
        )
        .length;
    final target = goal(name);
    // Completed visits contribute actual sets only, never unfilled slots.
    final remaining = done > 0 || current || plan.contains(name)
        ? target - done
        : 0;
    final earlier = Workout.group(
      live.map((l) => l.row).where((r) => workoutKey(r) != sessionId),
    );
    VoidCallback? remove;
    if (!editsLocked && writes == 0 && !planning && !planError) {
      if (done > 0 || current || plan.contains(name)) {
        remove = () => removeGroup(name);
      } else if (earlier.length == 1 && active == null) {
        remove = () => removeFinished(name, earlier.single.id);
      }
    }
    final headers = <TrainingSet, Widget>{};
    if (earlier.length + (done > 0 ? 1 : 0) > 1) {
      for (final visit in earlier) {
        headers[visit.sets.first] = FloorSwipeHeader(
          key: ValueKey(visit.id),
          leaving: false,
          remove: editsLocked || writes > 0
              ? null
              : () => removeFinished(name, visit.id),
          child: Container(
            color: Colors.transparent,
            alignment: Alignment.centerLeft,
            constraints: const BoxConstraints(minHeight: 40),
            child: visitCount(
              visit.sets.length,
              visit.sets.last.targetSets ?? 3,
              prefix: '${HistoryDeletion.clockLabel(visit.start)} · ',
            ),
          ),
        );
      }
      // The active visit may have trained this lift only before midnight.
      final first = live
          .where((l) => workoutKey(l.row) == sessionId)
          .firstOrNull;
      if (first != null) {
        headers[first.row] = visitCount(done, target, prefix: '本场 ');
      }
    }
    return FloorExtent(
      key: ValueKey(name),
      leaving: leaving,
      onRemoved: dismissing
          ? null
          : () {
              if (identical(groups[name], lines)) {
                setState(() => groups.remove(name));
              }
            },
      child: FloorSetCard(
        leaving: dismissing,
        sortIndex: sortIndex,
        name: name,
        asset: exerciseThumbnail(name, widget.figure),
        current: current,
        done: live.length,
        pending: remaining > 0 ? remaining : 0,
        expanded: !waiting && expanded.contains(name),
        select: () => close(select: name),
        toggle: () {
          FocusScope.of(context).unfocus();
          setState(() {
            if (!expanded.remove(name)) expanded.add(name);
          });
        },
        remove: remove,
        supplement: () => supplement(name),
        add: waiting
            ? () => supplement(name)
            : live.isEmpty
            ? null
            : () => change(live.last, copy: true),
        child: Column(
          children: setRows(name, lines, live, w, headers: headers),
        ),
      ),
    );
  }

  Widget exercisePanel(String name, double w) {
    final c = context.floorColors;
    final lines = groups[name] ?? <_Line>[];
    final live = lines.where((line) => !line.leaving).toList();
    final asset = exerciseThumbnail(name, widget.figure);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (asset != null)
              exerciseThumbnailImage(context, asset, width: 44, height: 44),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '${live.length} 组',
              style: TextStyle(color: c.onSurfaceVariant),
            ),
            IconButton(
              tooltip: '再来一组',
              onPressed: editsLocked || live.isEmpty
                  ? null
                  : () => change(live.last, copy: true),
              icon: Icon(Icons.add, color: c.tertiary),
            ),
            IconButton(
              tooltip: '关闭',
              onPressed: close,
              icon: const Icon(Icons.close, size: 20),
            ),
          ],
        ),
        if (error != null)
          Text(error!, style: TextStyle(color: c.error, fontSize: 12)),
        const SizedBox(height: 8),
        Flexible(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: ColoredBox(
              color: c.surfaceContainer,
              child: SingleChildScrollView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                child: Column(children: setRows(name, lines, live, w)),
              ),
            ),
          ),
        ),
        undoSlot(),
      ],
    );
  }

  List<Widget> setRows(
    String name,
    List<_Line> lines,
    List<_Line> live,
    double w, {
    Map<TrainingSet, Widget> headers = const {},
  }) => [
    for (final line in lines) ...[
      if (!line.leaving && headers[line.row] != null) headers[line.row]!,
      FloorExtent(
        key: line.key,
        entering: line.entering,
        leaving: line.collapse,
        onRemoved: () => setState(() {
          lines.remove(line);
          if (lines.isEmpty && identical(groups[name], lines)) {
            groups.remove(name);
          }
        }),
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: FloorSwipeRow(
            copy: editsLocked ? null : () => change(line, copy: true),
            remove: editsLocked ? null : () => change(line, remove: true),
            leaving: line.leaving,
            entering: line.entering,
            child: setLine(
              line,
              line.leaving ? lines.indexOf(line) + 1 : live.indexOf(line) + 1,
              w,
            ),
          ),
        ),
      ),
    ],
  ];

  Widget visitCount(int count, int target, {String prefix = ''}) {
    final extra = count > target ? ' · 加练 ${count - target} 组' : '';
    return Text(
      count >= target ? '$prefix$target 组完成$extra' : '$prefix$count/$target 组',
      style: TextStyle(
        fontSize: 12,
        color: context.floorColors.onSurfaceVariant,
      ),
    );
  }

  Widget setLine(_Line line, int n, double w) {
    final row = line.row, c = context.floorColors;
    final options = widget.options;
    final weight = options.pounds ? options.weight(row.kg) : row.weight;
    return ColoredBox(
      color: current == row.exercise
          ? c.surfaceContainerHigh
          : c.surfaceContainer,
      child: SizedBox(
        height: 48,
        child: Row(
          spacing: w * (w <= 350 ? 0.01 : .017),
          children: [
            SizedBox(
              width: w * .055,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$n',
                  style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
                ),
              ),
            ),
            for (final kg in [if (row.supportsLoad) true, false])
              Expanded(
                child: _Nudge(
                  value: kg ? weight : row.reps.toString(),
                  unit: kg ? options.unit : row.unit,
                  positive: kg && row.requiresPositiveLoad,
                  width: (w * .09).clamp(28.0, 44.0),
                  invalid: () => setState(() => error = '输入无效，已保留原值'),
                  update: (value) => kg
                      ? change(line, kg: options.toKg(value))
                      : change(line, reps: value.toInt()),
                ),
              ),
            SizedBox(
              width: (w * .1).clamp(32.0, 48.0),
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
    required this.positive,
  });
  final String value, unit;
  final double width;
  final ValueChanged<double> update;
  final VoidCallback invalid;
  final bool positive;
  @override
  State<_Nudge> createState() => _NudgeState();
}

class _NudgeState extends State<_Nudge> {
  final focus = FocusNode();
  final input = TextEditingController();
  bool editing = false;
  bool get weight => widget.unit == 'kg' || widget.unit == 'lb';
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
        (widget.positive && value == 0) ||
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
      tooltip:
          '${sign > 0 ? "增加" : "减少"}${weight ? "重量" : measureLabel(widget.unit)}',
      icon: Icon(sign > 0 ? Icons.add : Icons.remove, size: 17),
      onPressed: () {
        final next = double.parse(widget.value) + sign * (weight ? 0.5 : 1);
        if (next >= (weight ? 0 : 1) &&
            (!widget.positive || next > 0) &&
            next <= 9999) {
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
