import 'dart:async';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'exercise_motion.dart';
import 'bench_preferences.dart';
import 'brand_theme.dart';
import 'exercise_catalog.dart';
import 'exercise_guide.dart';
import 'exercise_library.dart';
import 'figure_picker.dart';
import 'floor_theme.dart';
import 'floor_training_session.dart';
import 'gym_equipment.dart';
import 'lift_progress.dart';
import 'next_exercise.dart';
import 'quick_set_panel.dart';
import 'rest_notification.dart';
import 'system_workout.dart';
import 'floor_progress_bar.dart';
import 'today_training_card.dart';
import 'today_training_plan.dart';
import 'training_log.dart';
import 'workout.dart';
import 'workout_navigation.dart';

class TrainingPage extends StatefulWidget {
  const TrainingPage({
    super.key,
    required this.log,
    required this.figure,
    this.initialExercise,
    this.draft,
    this.resumeId,
    this.currentTime = DateTime.now,
    this.onLeave,
    this.onChooseNext,
    this.onHistory,
    this.plan,
    this.showNavigation = false,
    this.options = const GymOptions(),
    // Kept for existing callers. Training only reads the supplied options.
    GymStore? gymStore,
  });
  final VoidCallback? onChooseNext;
  final FloorTrainingSession? draft;
  final String? resumeId;
  final DateTime Function() currentTime;
  final void Function(int? tab, bool finished)? onLeave;
  final ValueChanged<List<TrainingSet>>? onHistory;
  final bool showNavigation;
  final GymOptions options;
  final DemoFigure figure;
  final String? initialExercise;
  final TrainingLog log;
  final TodayTrainingPlan? plan;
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
  Set<String> planned = {};
  DateTime? planDay;
  int restRequest = 0;
  TodayTrainingPlan get planStore =>
      widget.plan ?? TodayTrainingPlan(directory: widget.log.directory);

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
      final names = await planStore.read(now);
      if (!mounted || version != planVersion) return;
      planFailed = false;
      planned = names;
      planDay = now;
      if (clock != null && sets.any((r) => restSource(r) == clock!.source)) {
        syncHint();
      }
    } catch (_) {
      if (version != planVersion) return;
      planFailed = true;
      planned = {};
    }
  }

  FloorTrainingSession? previousDraft;
  FloorTrainingSession? get draft => exercise == null
      ? previousDraft
      : FloorTrainingSession(
          workoutId!,
          exercise!,
          kg,
          reps,
          sets.any((r) => r.workout == workoutId),
        );

  void changeExercise() {
    previousDraft = draft;
    setState(() => exercise = null);
  }

  void leave(int? tab, {bool finished = false}) {
    if (writing) return;
    if (widget.onLeave != null) {
      widget.onLeave!(tab, finished);
    } else {
      Navigator.pop(context, tab);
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
      final message = planFailed
          ? '今日安排读取失败，可手动选动作'
          : '本场安排已完成，可加练或结束训练';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
    if (widget.showNavigation) {
      widget.onChooseNext?.call();
      leave(0);
    } else {
      setState(() => exercise = null);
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
    if (exercise == null && clock != null) select(clock!.exercise);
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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) wasPaused = true;
    if (state == AppLifecycleState.resumed) {
      setState(scheduleMidnight);
      if (wasPaused || options.lockLog) refreshAfterLock(resuming: wasPaused);
      wasPaused = false;
      readRest();
      loadPlan();
    }
    if (!options.lockLog || exercise == null) return;
    if (state == AppLifecycleState.paused &&
        ModalRoute.of(context)?.isCurrent == true) {
      workoutChannel
          .invokeMethod('lock', {
            if (RestNotification.enabled) ...{
              'restSeconds': options.rest,
              'completed': sets
                  .where(
                    (r) => r.exercise == exercise && r.workout == workoutId,
                  )
                  .length,
              'afterGoal': hint(exercise!, afterGoal: true),
            },
            'exercise': exercise,
            'kg': kg,
            'reps': reps,
            'targetSets': goals[exercise] ?? 3,
            'workout': workoutId,
            'label':
                '${perDumbbell(exercise!) ? '单只 ' : ''}${options.weight(kg)} ${options.unit} × $reps 次',
          })
          .catchError((_) => null);
    } else if (state == AppLifecycleState.resumed) {
      clearLockSet().catchError((_) {});
    }
  }

  Future<void> refreshAfterLock({bool resuming = false}) async {
    try {
      final before = sets;
      final next = await widget.log.read();
      if (mounted && !writing && identical(before, sets)) {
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
      if (mounted) setState(() => error = '锁屏记录读取失败，请重新进入动作');
    }
  }

  Future<String?> browse() => Navigator.of(context).push<String>(
    MaterialPageRoute(
      builder: floorRoute(
        (_) => ExerciseLibrary(
          choices: options.choices(sets.map((s) => s.exercise)),
        ),
      ),
    ),
  );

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
      : catalog.where((e) => e.name == exercise).firstOrNull;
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
    loadPlan();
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
      final data = await widget.log.read();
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
          loading = false;
          readFailed = false;
        });
        if (widget.initialExercise case final name?) {
          select(name);
          if (resume != null && resume.name == exercise) {
            kg = resume.kg;
            reps = resume.reps;
          }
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
      kg = same ? last!.kg : advice.kg;
      reps = !same && last != null && kg != last.kg
          ? options.goal.low
          : last?.reps ?? options.goal.low;
      error = null;
    });
    syncHint();
  }

  Future<void> persist(List<TrainingSet> next, TrainingSet? nextUndo) async {
    if (writing) return;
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
        kg = last.kg;
        reps = last.reps;
      }
    });
    readRest();
  }

  Future<void> openToday(String name, String? insight) async {
    final finished = await showFloorEditor(
      context,
      FloorEditor(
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
        onPlanned: (day, names) {
          if (!mounted) return;
          planVersion++;
          planDay = day;
          planned = names;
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
          exercise = null;
          clock = null;
          _saved.clear();
        });
        await load();
      }
    } else {
      await refreshAfterLock();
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
      previousDraft = null;
    }
    final s = TrainingSet(
      exercise!,
      kg,
      reps,
      now,
      workout: workoutId,
      targetSets: goals[exercise!] ?? 3,
    );
    persist([s, ...sets], s);
  }

  void undo() {
    final target = undoTarget;
    if (target != null && !writing) persist([...sets]..remove(target), null);
  }

  Future<void> custom() async {
    String text = '';
    final name = await showDialog<String>(
      context: context,
      builder: floorRoute(
        (ctx) => AlertDialog(
          title: const Text('自定义动作'),
          content: TextField(
            autofocus: true,
            maxLength: 60,
            decoration: const InputDecoration(labelText: '动作名称'),
            onChanged: (v) => text = v,
            onSubmitted: (v) {
              if (v.trim().isNotEmpty) Navigator.pop(ctx, v.trim());
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                if (text.trim().isNotEmpty) Navigator.pop(ctx, text.trim());
              },
              child: const Text('使用动作'),
            ),
          ],
        ),
      ),
    );
    if (name != null && mounted) select(name);
  }

  Widget picker() {
    final names = sets.map((s) => s.exercise).toSet().take(6);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '最近练过',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        if (names.isEmpty) const Text('还没有练过的动作。从动作库选一个，记下第一组后就会出现在这里。'),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final n in names)
              ActionChip(label: Text(n), onPressed: () => select(n)),
          ],
        ),
        Wrap(
          spacing: 8,
          children: [
            FilledButton.icon(
              icon: const Icon(Icons.search),
              label: const Text('全部动作'),
              onPressed: () async {
                final name = await browse();
                if (mounted && name != null) select(name);
              },
            ),
            TextButton(onPressed: custom, child: const Text('＋ 自定义动作')),
          ],
        ),
      ],
    );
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
    if (personalBest != null && saved != null) {
      insight =
          '第 ${personalBest.visit} 次练这个动作，创下个人重量新高！\n'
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
      bodyweight: entry?.equipment == '自重',
      today: TodayTrainingCard(
        today: TodayTraining(sets, widget.currentTime()),
        onReduce: goal > 1 && goal > current.length && !writing
            ? () => adjust(goal - 1)
            : null,
        onOpen: writing ? null : () => openToday(name, insight),
      ),
      bench: !exerciseMotions.containsKey(name)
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
      writing: writing,
      error: error,
      onWeight: (v) => setState(() => kg = v),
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

  Widget selectionPanel() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      picker(),
      if (undoTarget case final saved?)
        Row(
          children: [
            Expanded(child: Text('已记 ${saved.exercise} · ${saved.summary}')),
            TextButton(
              onPressed: writing ? null : undo,
              child: const Text('撤销'),
            ),
          ],
        ),
      if (error != null)
        Text(
          error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) =>
      FloorTheme(child: Builder(builder: screen));
  Widget screen(BuildContext context) => PopScope(
    canPop:
        widget.onLeave == null &&
        !writing &&
        (exercise == null || widget.initialExercise != null),
    onPopInvokedWithResult: (popped, _) {
      if (popped || writing) return;
      if (exercise != null && widget.initialExercise == null) {
        changeExercise();
      } else if (widget.onLeave != null) {
        leave(null);
      }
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
      appBar: exercise == null
          ? AppBar(
              leading: widget.onLeave == null
                  ? null
                  : BackButton(onPressed: () => leave(null)),
              title: const Text('训练记录'),
            )
          : AppBar(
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
                if (selectedEntry case final entry?
                    when entry.equipment != "自定义")
                  TextButton(
                    onPressed: writing
                        ? null
                        : () => openExerciseGuide(context, entry, figure),
                    child: const Text('看指导'),
                  ),
              ],
              toolbarHeight: 48,
              leading: widget.onLeave != null && widget.initialExercise != null
                  ? BackButton(onPressed: () => leave(null))
                  : null,
              automaticallyImplyLeading: widget.initialExercise != null,
              centerTitle: false,
              titleSpacing: 12,
              title: widget.initialExercise == null
                  ? TextButton.icon(
                      onPressed: writing ? null : changeExercise,
                      icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                      label: const Text('换动作'),
                    )
                  : FittedBox(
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
        child: exercise != null
            ? quick()
            : loading
            ? const Center(child: CircularProgressIndicator())
            : readFailed
            ? Center(
                child: TextButton(
                  onPressed: load,
                  child: const Text('读取记录失败，点此重试'),
                ),
              )
            : Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                    child: selectionPanel(),
                  ),
                ),
              ),
      ),
    ),
  );
}
