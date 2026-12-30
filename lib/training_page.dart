import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'exercise_motion.dart';
import 'motion_clips.dart';
import 'bench_motion.dart';
import 'bench_preferences.dart';
import 'brand_theme.dart';
import 'design_system.dart';
import 'exercise_catalog.dart';
import 'exercise_library.dart';
import 'exercise_guide.dart';
import 'figure_picker.dart';
import 'floor_theme.dart';
import 'floor_training_session.dart';
import 'lift_progress.dart';
import 'next_exercise.dart';
import 'quick_set_panel.dart';
import 'set_completion_feedback.dart' show setResult;
import 'rest_notification.dart';
import 'system_workout.dart';
import 'floor_progress_bar.dart';
import 'today_training_card.dart';
import 'today_training_plan.dart';
import 'training_log.dart';
import 'workout.dart';
import 'workout_navigation.dart';
import 'week/history_undo.dart';

class TrainingPage extends StatefulWidget {
  const TrainingPage({
    super.key,
    required this.log,
    required this.figure,
    required this.initialExercise,
    this.draft,
    this.resumeId,
    this.currentTime = DateTime.now,
    this.onLeave,
    this.onChooseNext,
    this.onHistory,
    this.plan,
    this.historyUndo,
    this.showNavigation = false,
    this.searchSession,
    this.excluded = const {},
    this.options = const GymOptions(),
  });
  final VoidCallback? onChooseNext;
  final FloorTrainingSession? draft;
  final String? resumeId;
  final DateTime Function() currentTime;
  final void Function(int? tab, bool finished)? onLeave;
  final ValueChanged<List<TrainingSet>>? onHistory;
  final bool showNavigation;
  final ExerciseSearchSession? searchSession;
  final Set<String>? excluded;
  final GymOptions options;
  final DemoFigure figure;
  final String initialExercise;
  final TrainingLog log;
  final TodayTrainingPlan? plan;
  final HistoryUndo? historyUndo;
  @override
  State<TrainingPage> createState() => TrainingPageState();
}

class TrainingPageState extends State<TrainingPage>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  // Keep the replacement save button from accepting the second tap of a double tap.
  late final extraGuard = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
    animationBehavior: AnimationBehavior.preserve,
  );
  late final feedback = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 300),
    animationBehavior: AnimationBehavior.preserve,
  );
  GymOptions get options => widget.options;
  DemoFigure get figure => widget.figure;

  String? workoutId;
  RestClock? clock;
  TodayArrangement arrangement = const TodayArrangement({});
  Set<String> get planned => arrangement.order.isEmpty
      ? arrangement.names
      : arrangement.sequence([
          if (!arrangement.removed.contains(exercise)) ?exercise,
          for (final row in sets)
            if (row.workout == workoutId) row.exercise,
        ]);
  DateTime? planDay;
  int restRequest = 0;
  TodayTrainingPlan get planStore => widget.plan ?? widget.log.todayPlan;

  int planVersion = 0;
  bool planFailed = false;
  bool showOffer = false;
  Future<void> checkOffer() async {
    if (!RestNotification.enabled) return;
    try {
      final show = await workoutChannel.invokeMethod<bool>('restOffer');
      if (mounted && show == true) setState(() => showOffer = true);
    } on PlatformException {
      // In-app timing is independent of system notification access.
    } on MissingPluginException {
      return;
    }
  }

  Future<void> chooseNotifications(bool enable) async {
    if (!showOffer) return;
    setState(() => showOffer = false);
    try {
      await workoutChannel.invokeMethod('hideRestOffer');
      if (enable) await requestWorkoutNotifications();
    } on PlatformException {
      // Declining notifications never interrupts logging.
    }
  }

  Future<void> loadPlan() async {
    final version = ++planVersion;
    final now = widget.currentTime();
    try {
      final layout = await planStore.layout(now);
      if (!mounted || version != planVersion) return;
      planFailed = false;
      arrangement = layout;
      planDay = now;
      if (workoutId != null) {
        setState(() => targets.syncRoutine(layout, sets));
      }
      if (clock != null && sets.any((r) => restSource(r) == clock!.source)) {
        syncHint();
      }
    } catch (_) {
      if (version != planVersion) return;
      planFailed = true;
      arrangement = const TodayArrangement({});
    }
  }

  FloorTrainingSession? get draft => exercise == null
      ? null
      : FloorTrainingSession(
          workoutId!,
          exercise!,
          kg,
          reps,
          sets.any((r) => r.workout == workoutId),
        );

  void leave(int? tab, {bool finished = false}) {
    if (writing) return;
    if (widget.onLeave != null) {
      widget.onLeave!(tab, finished);
    } else {
      Navigator.pop(context, tab);
    }
  }

  late final searchSession = widget.searchSession ?? ExerciseSearchSession();

  Future<void> changeExercise() async {
    final excluded = widget.excluded;
    if (writing || loading || readFailed || excluded == null) return;
    final latest = <String, TrainingSet>{};
    final now = widget.currentTime();
    for (final row in sets) {
      if (!row.time.isAfter(now)) latest[row.exercise] ??= row;
    }
    final picker = ExerciseLibrary.training(
      figure: figure,
      options: options,
      session: searchSession,
      excluded: excluded,
      latest: latest,
      inTraining: true,
      logged: {
        for (final row in sets)
          if (row.workout == workoutId) row.exercise,
      },
    );
    final chosen = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      enableDrag: false,
      showDragHandle: false,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: GymDesign.sheetMotion(context),
      builder: (_) => picker,
    );
    // Keep the live workout, rest timer and any draft when closing or reselecting.
    if (mounted && !writing && chosen != null && chosen != exercise) {
      select(chosen);
    }
  }

  void advance() {
    if (writing || exercise == null) return;
    final previous = exercise!;
    final now = widget.currentTime();
    final today = DateUtils.isSameDay(now, planDay);
    final next = nextExercise(
      sets.where((r) => !r.time.isAfter(now)),
      workoutId!,
      previous,
      sessionGoals,
      today ? planned : const [],
      afterGoal: true,
    );
    if (next != null) {
      select(next.name);
      return;
    }
    if (planFailed || (today && planned.isNotEmpty)) {
      final message = planFailed ? '今日安排读取失败，可手动选动作' : '本场安排已完成，可加练或结束训练';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
    widget.onChooseNext?.call();
    if (widget.onLeave != null || Navigator.canPop(context)) {
      leave(WorkoutTab.floor.index);
    }
  }

  String hint(String name, {bool afterGoal = false}) {
    final now = widget.currentTime();
    return restHint(
      sets,
      workoutId!,
      name,
      sessionGoals,
      DateUtils.isSameDay(now, planDay) ? planned : const [],
      now,
      afterGoal: afterGoal,
    );
  }

  Future<void> rest(String method, [Map<String, Object?>? args]) async {
    final request = ++restRequest;
    final value = await RestNotification.request(method, args);
    if (!mounted || request != restRequest) return;
    final latest = sets
        .where((r) => r.workout == workoutId && !r.supplemental)
        .firstOrNull;
    final valid =
        value != null &&
        value.workout == workoutId &&
        latest != null &&
        !sets.any((s) => s.workout == workoutId && s.finished != null) &&
        restSource(latest) == value.source &&
        !value.expired(widget.currentTime());
    if (!valid && clock != null) feedback.value = 1;
    setState(() => clock = valid ? value : null);
    if (method == 'read' &&
        clock != null &&
        sets.any((r) => restSource(r) == clock!.source)) {
      syncHint();
    }
  }

  void readRest() => rest('read');

  void syncHint({TrainingSet? removed}) {
    final active = clock;
    if (active == null || workoutId == null) return;
    rest('sync', {
      'workout': workoutId,
      'source': active.source,
      if (removed != null && restSource(removed) == active.source)
        'removed': true,
      'next': hint(exercise ?? active.exercise),
    });
  }

  bool returnHere() {
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return false;
    Navigator.of(context).popUntil((r) => r == route);
    readRest();
    return true;
  }

  @override
  void dispose() {
    RestNotification.changes.removeListener(readRest);
    TodayTrainingPlan.changes.removeListener(loadPlan);
    if (RestNotification.returnToPage == returnHere) {
      RestNotification.returnToPage = null;
    }
    midnight?.cancel();
    extraGuard.dispose();
    feedback.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Timer? midnight;

  void scheduleMidnight() {
    midnight?.cancel();
    final now = widget.currentTime().toLocal();
    final next = DateTime(now.year, now.month, now.day + 1);
    midnight = Timer(next.difference(now), () {
      // Refresh the local-day summary without ending a live workout.
      setState(scheduleMidnight);
    });
  }

  bool wasPaused = false;
  bool _offered = false;
  bool _readingLock = false;

  // Android's shade only takes window focus. A later pause must not
  // overwrite an already advanced native set with this page's old draft.
  void _offerSet() {
    if (!options.lockLog ||
        exercise == null ||
        (Platform.isAndroid &&
            (_offered ||
                _readingLock ||
                writing ||
                loading ||
                readFailed ||
                error != null ||
                workoutId == null)) ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (options.unitFor(exercise!) != '次' ||
        (kg == 0 && selectedEntry?.requiresPositiveLoad == true)) {
      clearLockSet().catchError((_) {});
      return;
    }
    final last = sets.where((r) => r.workout == workoutId).firstOrNull;
    if (Platform.isAndroid && last?.finished != null) return;
    final anchor = last?.time ?? DateTime.tryParse(workoutId!);
    _offered = Platform.isAndroid;

    workoutChannel
        .invokeMethod('lock', {
          if (RestNotification.enabled) ...{
            'restSeconds': options.rest,
            if (Platform.isAndroid) ...{
              'limit': sessionGoals[exercise] ?? 3,
              'anchor': anchor?.millisecondsSinceEpoch,
            },
            'completed': sets
                .where((r) => r.exercise == exercise && r.workout == workoutId)
                .length,
            'afterGoal': hint(exercise!, afterGoal: true),
          },
          'exercise': exercise,
          if (selectedEntry?.expanded == true)
            'exerciseId': selectedEntry!.stableId,
          'kg': kg,
          'reps': reps,
          'targetSets': goals[exercise] ?? 3,
          'workout': workoutId,
          'label':
              '${perDumbbell(exercise!) ? '单只 ' : ''}${setResult(kg, reps, options, selectedEntry?.equipment == "自重", "次", exercise!)}',
        })
        .catchError((_) => null);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) wasPaused = true;
    if (state == AppLifecycleState.resumed) {
      setState(scheduleMidnight);
      final paused = wasPaused;
      wasPaused = false;
      if (_offered) {
        _offered = false;
        _readOfferedSet(paused);
      } else if (paused || options.lockLog) {
        refreshAfterLock(resuming: paused);
      }
      if (!Platform.isAndroid && options.lockLog && exercise != null) {
        clearLockSet().catchError((_) {});
      }
      readRest();
      loadPlan();
    } else if (state == AppLifecycleState.paused ||
        (Platform.isAndroid && state == AppLifecycleState.inactive)) {
      _offerSet();
    }
  }

  Future<void> _readOfferedSet(bool paused) async {
    _readingLock = true;
    try {
      // The receiver and clear run on the same main looper. Read only
      // after the old token can no longer append to the inbox.
      await clearLockSet().catchError((_) {});
      if (mounted) await refreshAfterLock(resuming: paused);
    } finally {
      _readingLock = false;
      _offerIfHidden();
    }
  }

  void _offerIfHidden() {
    if (!mounted || !Platform.isAndroid) return;
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _offerSet();
    }
  }

  Future<void> refreshAfterLock({
    bool resuming = false,
    bool afterEditor = false,
  }) async {
    try {
      final before = sets;
      final next = await widget.log.read();
      if (mounted && !writing && identical(before, sets)) {
        if (afterEditor) {
          if (readFailed) setState(() => readFailed = false);
          if (widget.onLeave != null &&
              next.any((s) => s.workout == workoutId && s.finished != null)) {
            widget.onHistory?.call(next);
            leave(WorkoutTab.floor.index, finished: true);
            return;
          }
        }
        if (resuming &&
            widget.onLeave != null &&
            ModalRoute.of(context)?.isCurrent == true) {
          final now = widget.currentTime();
          final current = draft;
          // A live rest can straddle midnight without ending the user's set sequence.
          final resting =
              clock?.expired(now) == false &&
              !next.any((s) => s.workout == workoutId && s.finished != null);
          if (current != null && !current.valid(next, now) && !resting) {
            leave(null, finished: true);
            return;
          }
        }
        // Merely opening the notification shade must not invalidate Undo.
        if (before.length == next.length &&
            before.asMap().entries.every(
              (e) => mapEquals(e.value.toJson(), next[e.key].toJson()),
            )) {
          return;
        }
        setState(() {
          // Refreshed lock-screen records have new identities.
          sets = next;
          widget.onHistory?.call(next);
          _saved.clear();
          best = null;
        });
        readRest();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        if (afterEditor) {
          readFailed = true;
        } else {
          error = '锁屏记录读取失败，请重新进入动作';
        }
      });
    }
  }

  List<TrainingSet> sets = [];
  String? exercise, error;
  double kg = 0;
  int reps = 8;
  // Floor can be popped and reopened during a workout. Keep the temporary
  // targets in memory only, separate from saved targets and Today totals.
  late SessionTargets targets;
  Map<String, int> get goals => targets.goals;
  Map<String, int> get extraTargets => targets.extras;
  Map<String, int> get sessionGoals => {...goals, ...extraTargets};
  Exercise? get selectedEntry => options.custom.containsKey(exercise)
      ? Exercise(exercise!, options.custom[exercise]!.region, '自定义')
      : exercise == null
      ? null
      : catalogEntry(exercise!);
  // Only undo successful saves made in this page, newest first.
  final _saved = <TrainingSet>[];
  TrainingSet? get undoTarget => _saved.lastOrNull;
  LiftBest? best;
  bool loading = true, readFailed = false, writing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    scheduleMidnight();
    if (RestNotification.enabled) {
      RestNotification.changes.addListener(readRest);
      RestNotification.returnToPage = returnHere;
    }
    TodayTrainingPlan.changes.addListener(loadPlan);
    checkOffer();
    load();
  }

  String newVisitId(List<TrainingSet> rows, DateTime now) {
    var start = now.toUtc();
    var id = start.toIso8601String();
    while (rows.any((r) => r.workout == id)) {
      start = start.add(const Duration(microseconds: 1));
      id = start.toIso8601String();
    }
    return id;
  }

  Future<void> load() async {
    try {
      final ready = loadPlan();
      final data = await widget.log.read();
      if (!mounted) return;
      await ready;
      final now = widget.currentTime();
      final active = Workout.active(data, now);
      final resume = widget.draft?.valid(data, now) == true
          ? widget.draft
          : null;
      if (mounted &&
          ((widget.draft != null && resume == null) ||
              (widget.resumeId != null && active?.id != widget.resumeId))) {
        leave(null, finished: true);
        return;
      }
      if (mounted) {
        setState(() {
          sets = data;
          workoutId = active?.id ?? resume?.id ?? newVisitId(data, now);
          targets = SessionTargets.forVisit(widget.log, workoutId!);
          if (DateUtils.isSameDay(now, planDay)) {
            targets.syncRoutine(arrangement, sets);
          }
          loading = false;
          readFailed = false;
        });
        select(widget.initialExercise);
        if (resume != null && resume.name == exercise) {
          kg = selectedEntry?.supportsLoad == false ? 0 : resume.kg;
          reps = resume.reps;
        }
        readRest();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          readFailed = true;
        });
      }
    }
  }

  void select(String input) {
    feedback.value = 1;
    final name = options.machineName(input) ?? exerciseName(input);
    final last = sets.where((s) => s.exercise == name).firstOrNull;
    final same = last?.workout != null && last?.workout == workoutId;
    final advice = loadAdvice(name, sets, options, current: workoutId);
    setState(() {
      exercise = name;
      best = null;
      goals.putIfAbsent(name, () => (last?.targetSets ?? 3).clamp(1, 12));
      kg = selectedEntry?.supportsLoad == false
          ? 0
          : same &&
                !(last!.kg == 0 && selectedEntry?.requiresPositiveLoad == true)
          ? last.kg
          : advice.kg;
      reps =
          selectedEntry?.supportsLoad != false &&
              !same &&
              last != null &&
              kg != last.kg
          ? options.goal.low
          : last?.reps ??
                (options.unitFor(name) == '秒'
                    ? 30
                    : options.unitFor(name) == '次'
                    ? options.goal.low
                    : 1);
      error = null;
    });
    syncHint();
  }

  Future<void> persist(List<TrainingSet> next, TrainingSet? nextUndo) async {
    if (writing || _readingLock || _offered) return;
    setState(() {
      writing = true;
      error = null;
    });
    try {
      final prior = undoTarget;
      next = await widget.log.saveCorrection(sets, next);
      if (nextUndo == null) {
        if (prior != null) {
          rest('sync', {
            'source': restSource(prior),
            'workout': prior.workout,
            'removed': true,
          });
        }
      } else {
        final now = widget.currentTime();
        rest('start', {
          'workout': nextUndo.workout,
          'exercise': nextUndo.exercise,
          'source': restSource(nextUndo),
          'start': nextUndo.time.millisecondsSinceEpoch,
          'seconds': options.rest,
          'next': restHint(
            next,
            workoutId!,
            nextUndo.exercise,
            sessionGoals,
            DateUtils.isSameDay(now, planDay) ? planned : const [],
            now,
          ),
        });
      }
      if (mounted) {
        setState(() {
          // Keep the current rest visible until its replacement arrives.
          if (nextUndo == null) clock = null;
          best = nextUndo == null ? null : weightBest(nextUndo, sets);
          sets = next;
          widget.onHistory?.call(next);
          if (nextUndo == null) {
            _saved.removeLast();
          } else {
            _saved.add(nextUndo);
          }
        });
        if (nextUndo == null) {
          feedback.value = 1;
        } else {
          feedback.forward(from: 0).whenCompleteOrCancel(() {
            if (mounted && feedback.isCompleted) setState(() {});
          });
          final reached =
              next
                  .where(
                    (s) =>
                        s.workout == workoutId &&
                        s.exercise == nextUndo.exercise,
                  )
                  .length ==
              nextUndo.targetSets;
          final impact = reached
              ? HapticFeedback.heavyImpact()
              : HapticFeedback.mediumImpact();
          impact.catchError((_) {});
        }
      }
    } catch (_) {
      if (mounted) setState(() => error = '未能保存更改，请重试。');
    } finally {
      if (mounted) setState(() => writing = false);
      _offerIfHidden();
    }
  }

  void editorSaved(List<TrainingSet> updated) {
    if (!mounted) return;
    TrainingSet? current(List<TrainingSet> rows) => rows
        .where((s) => s.exercise == exercise && s.workout == workoutId)
        .firstOrNull;
    final before = current(sets), last = current(updated);
    feedback.value = 1;
    setState(() {
      sets = updated;
      widget.onHistory?.call(updated);
      _saved.removeWhere((r) => !updated.contains(r));
      best = null;
      error = null;
      if (last != null && last != before) {
        kg = selectedEntry?.supportsLoad == false ? 0 : last.kg;
        reps = last.reps;
      }
    });
    readRest();
  }

  Future<void> openToday(String name, String? insight) async {
    String? successor;
    final finished = await showFloorEditor(
      context,
      FloorEditor(
        searchSession: searchSession,
        undo: widget.historyUndo,
        rows: sets,
        now: widget.currentTime(),
        log: widget.log,
        options: options,
        figure: figure,
        current: name,
        currentId: workoutId,
        currentTime: widget.currentTime,
        store: planStore,
        insight: insight,
        onSaved: editorSaved,
        onSelect: (next) {
          if (mounted && exercise != next) select(next);
        },
        onPlanned: (day, layout) {
          if (!mounted) return;
          if (layout.removed.contains(name) &&
              !arrangement.removed.contains(name)) {
            successor = nextExercise(
              sets,
              workoutId!,
              name,
              sessionGoals,
              planned,
              afterGoal: true,
            )?.name;
          }
          planVersion++;
          planDay = day;
          arrangement = layout;
          setState(() => targets.syncRoutine(layout, sets));
          planFailed = false;
          syncHint();
        },
      ),
    );
    if (!mounted) return;
    if (finished) {
      if (widget.onLeave != null || Navigator.canPop(context)) {
        leave(0, finished: true);
      } else {
        setState(() {
          loading = true;
          exercise = null;
          clock = null;
          _saved.clear();
        });
        await load();
      }
    } else {
      if (exercise == name &&
          arrangement.removed.contains(name) &&
          !sets.any(
            (row) => row.exercise == name && row.workout == workoutId,
          )) {
        final next = successor != null && planned.contains(successor)
            ? successor
            : nextExercise(
                sets,
                workoutId!,
                name,
                sessionGoals,
                planned,
                afterGoal: true,
              )?.name;
        if (next != null) select(next);
      }
      await refreshAfterLock(afterEditor: true);
      if (mounted) readRest();
    }
  }

  void record() {
    if (exercise == null ||
        writing ||
        feedback.isAnimating ||
        extraGuard.isAnimating) {
      return;
    }
    if (kg == 0 && selectedEntry?.requiresPositiveLoad == true) {
      setState(() => error = '请填写${selectedEntry!.loadLabel}，无负重时选择自重引体。');
      return;
    }
    final now = widget.currentTime();
    final last = sets.where((r) => r.workout == workoutId).firstOrNull;
    final anchor = last?.time ?? DateTime.tryParse(workoutId!);
    // A page already logging sets can stay open through midnight. A draft
    // that has never logged here must start its first set in today's visit.
    final continuous = _saved.isNotEmpty || clock?.expired(now) == false;
    if (anchor != null &&
        !Workout.resumableAt(anchor, now) &&
        (!continuous || now.difference(anchor) >= Workout.timeout)) {
      final goal = goals[exercise!] ?? 3;
      workoutId = newVisitId(sets, now);
      targets = SessionTargets.forVisit(widget.log, workoutId!);
      goals[exercise!] = goal;
      _saved.clear();
    }
    final s = TrainingSet(
      exercise!,
      kg,
      reps,
      now,
      workout: workoutId,
      exerciseId: selectedEntry?.expanded == true
          ? selectedEntry!.stableId
          : null,
      targetSets: goals[exercise!] ?? 3,
    );
    persist([s, ...sets], s);
  }

  void undo() {
    final target = undoTarget;
    if (target != null && !writing) persist([...sets]..remove(target), null);
  }

  Widget quick() {
    final name = exercise!;
    final entry = selectedEntry;
    final history = sets.where((s) => s.exercise == name);
    final visits = Workout.group(
      history.where((s) => workoutKey(s) != workoutId),
    );
    final previous = visits.firstOrNull;
    final current = history
        .where((s) => s.workout == workoutId)
        .toList()
        .reversed
        .toList();
    final lastInSession = current.lastOrNull;
    final active = clock;
    final saved = identical(lastInSession, undoTarget) ? undoTarget : null;
    final goal = extraTargets[name] ?? goals[name] ?? 3;
    String? insight;
    final personalBest = best;
    if (entry?.unit != null && entry!.unit != '次') {
      insight = previous == null ? null : '上次末组 ${previous.sets.last.summary}';
    } else if (personalBest != null && saved != null) {
      insight =
          '第 ${personalBest.visit} 次练这个动作，创下${saved.recordLabel}！\n'
          '${options.weight(personalBest.previous)} → ${options.weight(saved.kg)} ${options.unit}';
    } else if (previous != null && current.isEmpty) {
      insight = openingHint(
        adviceForVisits(name, visits, options),
        previous.sets.last.kg,
        kg,
        options,
      );
    } else if (previous != null && saved?.kg == kg) {
      insight = repFeedback(previous.sets, current, goal, options);
    }
    void adjust(int value) {
      if (writing ||
          exercise != name ||
          value < 1 ||
          value < current.length ||
          value == goal) {
        return;
      }
      feedback.value = 1;
      setState(() {
        if (extraTargets.containsKey(name) || current.length >= goal) {
          extraTargets[name] = value;
        } else {
          goals[name] = value;
        }
      });
      syncHint();
    }

    return QuickSetPanel(
      feedback: feedback,
      bodyweight:
          entry?.equipment == '自重' ||
          entry?.stableId != null && isBodyweightPullUp(name),
      today: TodayTrainingCard(
        today: TodayTraining(sets, widget.currentTime()),
        onReduce: goal > 1 && goal > current.length && !writing
            ? () => adjust(goal - 1)
            : null,
        onOpen: writing ? null : () => openToday(name, insight),
      ),
      bench:
          entry?.equipment == '自定义' ||
              !motionClips.containsKey(name) &&
                  !exerciseMotions.containsKey(name) &&
                  motionClip(name, figure) == null
          ? null
          : BenchPreferences(directory: widget.log.directory),
      figure: figure,
      restClock: active,
      onRest: (action) {
        if (active == null || !identical(active, clock) || writing) return;
        rest('control', {
          'workout': active.workout,
          'source': active.source,
          'action': action,
        });
      },
      onExpired: () {
        if (identical(clock, active)) {
          feedback.value = 1;
          setState(() => clock = null);
        }
      },
      name: name,
      kg: kg,
      reps: reps,
      goal: goal,
      completed: current.length,
      options: options,
      step: options.stepFor(name),
      note: options.notes[name] ?? '',
      justSaved: saved,
      previous: previous?.sets.last,
      writing: writing,
      error: error,
      onWeight: (v) => setState(() {
        kg = v;
        if (error?.startsWith('请填写') == true) error = null;
      }),
      onReps: (v) => setState(() => reps = v),
      onExtra: () {
        if (writing || extraGuard.isAnimating || exercise != name) return;
        extraGuard.forward(from: 0);
        setState(() => extraTargets[name] = current.length + 1);
        syncHint();
      },
      onGoal: adjust,
      onSave: record,
      onNext: advance,
    );
  }

  @override
  Widget build(BuildContext context) =>
      FloorTheme(child: Builder(builder: screen));
  Widget screen(BuildContext context) => PopScope(
    canPop: widget.onLeave == null && !writing,
    onPopInvokedWithResult: (popped, _) {
      if (!popped && widget.onLeave != null) leave(null);
    },
    child: Scaffold(
      bottomNavigationBar: widget.showNavigation
          ? WorkoutNavigation(
              index: 0,
              onSelect: (i) async {
                if (writing) return;
                leave(i);
              },
            )
          : null,
      appBar: AppBar(
        bottom: !showOffer
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      const Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '在通知栏查看休息倒计时',
                            style: TextStyle(fontSize: 14),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => chooseNotifications(true),
                        child: const Text('开启'),
                      ),
                      IconButton(
                        tooltip: '暂不开启',
                        onPressed: () => chooseNotifications(false),
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ],
                  ),
                ),
              ),
        actions: [
          if (!loading && !readFailed && widget.excluded != null)
            IconButton(
              tooltip: '换动作',
              onPressed: writing ? null : changeExercise,
              icon: const Icon(Icons.search_rounded),
            ),
          if (selectedEntry case final entry? when entry.equipment != "自定义")
            TextButton(
              onPressed: writing
                  ? null
                  : () => openExerciseGuide(context, entry, figure),
              child: const Text('看指导'),
            ),
        ],
        toolbarHeight: 48,
        leading: widget.onLeave != null
            ? BackButton(onPressed: () => leave(null))
            : null,
        centerTitle: false,
        titleSpacing: 12,
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image(
                image: brandLogo,
                color: context.accentGold,
                width: 40,
                height: 40,
                excludeFromSemantics: true,
              ),
              Text(
                'My Gym',
                style: TextStyle(
                  fontFamily: brandFont,
                  fontWeight: FontWeight.w800,
                  fontSize: 21,
                ),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : readFailed
            ? Center(
                child: TextButton(
                  onPressed: exercise == null
                      ? load
                      : () => refreshAfterLock(afterEditor: true),
                  child: const Text('读取记录失败，点此重试'),
                ),
              )
            : quick(),
      ),
    ),
  );
}
