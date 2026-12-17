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
import 'gym_equipment.dart';
import 'lift_progress.dart';
import 'next_exercise.dart';
import 'quick_set_panel.dart';
import 'rest_notification.dart';
import 'session_report.dart';
import 'system_workout.dart';
import 'today_set_editor.dart';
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
    this.plan,
    this.showNavigation = false,
    this.profileBuilder,
    this.options = const GymOptions(),
    this.gymStore = const GymStore(),
  });
  final bool showNavigation;
  final WidgetBuilder? profileBuilder;
  final GymOptions options;
  final GymStore gymStore;
  final DemoFigure figure;
  final String? initialExercise;
  final TrainingLog log;
  final TodayTrainingPlan? plan;
  @override
  State<TrainingPage> createState() => _TrainingPageState();
}

class _TrainingPageState extends State<TrainingPage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final feedback = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 300),
    animationBehavior: AnimationBehavior.preserve,
  );
  late GymOptions options = widget.options;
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
    final now = DateTime.now();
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

  void advance() {
    if (writing || exercise == null) return;
    final previous = exercise!;
    final now = DateTime.now();
    final today = DateUtils.isSameDay(now, planDay);
    final next = nextExercise(
      sets.where((r) => !r.time.isAfter(now)),
      workoutId!,
      previous,
      goals,
      today ? planned : const [],
      afterGoal: true,
    );
    if (next != null) {
      select(next.name);
      return;
    }
    final message = planFailed
        ? '今日安排读取失败，可手动选动作'
        : !today || planned.isEmpty
        ? '今天还没有安排，可手动选动作'
        : '本场安排已完成，可加练或结束训练';
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
    if (widget.showNavigation) {
      Navigator.pop(context, 0);
    } else {
      setState(() => exercise = null);
    }
  }

  String hint(String name, {bool afterGoal = false}) {
    final now = DateTime.now();
    return restHint(
      sets,
      workoutId!,
      name,
      goals,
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
        restSource(latest) == value.source &&
        !value.expired(DateTime.now());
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
    feedback.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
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
      refreshAfterLock();
    }
  }

  Future<void> refreshAfterLock() async {
    try {
      final before = sets;
      final next = await widget.log.read();
      if (mounted && !writing && identical(before, sets)) {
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
          _saved.clear();
          best = null;
        });
        readRest();
      }
    } catch (_) {
      if (mounted) setState(() => error = '锁屏记录读取失败，请重新进入动作');
    }
  }

  Future<void> adjustMachine() async {
    final name = exercise!;
    String note = options.notes[name] ?? '',
        step = options.weight(options.stepFor(name));
    final result = await showDialog<(String, double)>(
      context: context,
      builder: floorRoute(
        (ctx) => AlertDialog(
          title: const Text('器械设置'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: note,
                  maxLength: 100,
                  decoration: const InputDecoration(labelText: '座椅、靠垫或器械备注'),
                  onChanged: (v) => note = v,
                ),
                TextFormField(
                  initialValue: step,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: '重量步长（${options.unit}）',
                  ),
                  onChanged: (v) => step = v,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                final n = double.tryParse(step);
                if (n != null && n.isFinite && n > 0) {
                  Navigator.pop(ctx, (note.trim(), options.toKg(n)));
                }
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    final next = options.withChanges({
      'notes': {...options.notes, name: result.$1},
      'steps': {...options.steps, name: result.$2},
    });
    try {
      await widget.gymStore.saveOptions(next);
      if (mounted) setState(() => options = next);
    } catch (_) {
      if (mounted) setState(() => error = '器械设置未能保存');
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
  final goals = <String, int>{};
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
    if (RestNotification.enabled) {
      RestNotification.changes.addListener(readRest);
      RestNotification.returnToPage = returnHere;
    }
    TodayTrainingPlan.changes.addListener(loadPlan);
    loadPlan();
    checkOffer();
    load();
  }

  Future<void> load() async {
    try {
      final data = await widget.log.read();
      if (mounted) {
        setState(() {
          sets = data;
          workoutId =
              Workout.active(data, DateTime.now())?.id ??
              DateTime.now().toUtc().toIso8601String();
          loading = false;
          readFailed = false;
        });
        if (widget.initialExercise case final name?) select(name);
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
      await widget.log.save(next);
      if (nextUndo == null) {
        if (prior != null) {
          rest('sync', {
            'source': restSource(prior),
            'workout': prior.workout,
            'removed': true,
          });
        }
      } else {
        final now = DateTime.now();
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
            goals,
            DateUtils.isSameDay(now, planDay) ? planned : const [],
            now,
          ),
        });
      }
      if (mounted) {
        setState(() {
          clock = null;
          best = nextUndo == null ? null : weightBest(nextUndo, sets);
          sets = next;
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

  Future<List<TrainingSet>> correct(
    List<TrainingSet> shown,
    SetCorrection change,
  ) async {
    if (writing || !identical(shown, sets)) throw StateError('记录已变化');
    final next = change.apply(shown, DateTime.now());
    setState(() => writing = true);
    try {
      final updated = await widget.log.saveCorrection(shown, next);
      if (mounted) {
        feedback.value = 1;
        setState(() {
          sets = updated;
          final name = change.original?.exercise ?? change.addition!.exercise;
          goals.putIfAbsent(
            name,
            () =>
                shown
                    .where((s) => s.exercise == name)
                    .firstOrNull
                    ?.targetSets ??
                change.addition?.targetSets ??
                3,
          );
          _saved.removeWhere((row) => !updated.contains(row));
          best = null;
          error = null;
          final before = shown
              .where((s) => s.exercise == name && s.workout == workoutId)
              .firstOrNull;
          final last = updated
              .where((s) => s.exercise == name && s.workout == workoutId)
              .firstOrNull;
          if (name == exercise && last != null && last != before) {
            kg = last.kg;
            reps = last.reps;
          }
        });
      }
      if (mounted) {
        syncHint(removed: change.kg == null ? change.original : null);
      }
      return updated;
    } finally {
      if (mounted) setState(() => writing = false);
    }
  }

  void record() {
    if (exercise == null || writing || feedback.isAnimating) return;
    final s = TrainingSet(
      exercise!,
      kg,
      reps,
      DateTime.now(),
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
    final goal = goals[name] ?? 3;
    final comparison = saved?.kg == kg && previous != null && best == null
        ? repFeedback(previous.sets, current, goal, options)
        : null;
    return QuickSetPanel(
      showNavigation: widget.showNavigation,
      feedback: feedback,
      bodyweight: entry?.equipment == '自重',
      today: TodayTrainingCard(
        currentId: workoutId!,
        correct: correct,
        latest: () => sets,
        figure: widget.figure,
        records: sets,
        current: name,
        options: options,
        goals: goals,
        store: planStore,
        onPlanned: (day, names) {
          if (!mounted) return;
          planVersion++;
          planDay = day;
          planned = names;
          planFailed = false;
          syncHint();
        },
        onSelect: writing ? null : select,
      ),
      bench: !exerciseMotions.containsKey(name)
          ? null
          : BenchPreferences(directory: widget.log.directory),
      figure: widget.figure,
      benchHistory: previous == null ? null : setLine(previous.sets, options),
      hint: current.isEmpty && previous != null
          ? openingHint(
              adviceForVisits(name, visits, options),
              previous.sets.last.kg,
              kg,
              options,
            )
          : null,
      comparison: comparison,
      previousVisit: current.isNotEmpty
          ? '本场  ${setLine(current, options)}'
          : previous == null
          ? null
          : '上次  ${setLine(previous.sets, options)}',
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
        if (identical(clock, active)) setState(() => clock = null);
      },
      name: name,
      detail: entry == null ? '' : '${entry.region} · ${entry.equipment}',
      kg: kg,
      reps: reps,
      goal: goal,
      completed: current.length,
      options: options,
      target: sessionTarget(previous?.sets ?? [], options, kg, goal),
      step: options.stepFor(name),
      note: options.notes[name] ?? '',
      best: saved == null ? null : best,
      last: history.firstOrNull,
      justSaved: saved,
      writing: writing,
      error: error,
      onWeight: (v) => setState(() => kg = v),
      onReps: (v) => setState(() => reps = v),
      onGoal: (v) {
        setState(() => goals[name] = v);
        syncHint();
      },
      onSave: record,
      onUndo: undo,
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
    canPop: !writing && (exercise == null || widget.initialExercise != null),
    onPopInvokedWithResult: (popped, _) {
      if (!popped && !writing && exercise != null) {
        setState(() => exercise = null);
      }
    },
    child: Scaffold(
      bottomNavigationBar: widget.showNavigation
          ? WorkoutNavigation(
              index: 0,
              onSelect: (i) async {
                if (writing) return;
                final profile = widget.profileBuilder;
                if (i == 4 && profile != null) {
                  // Keep the current exercise, wheel positions and rest clock mounted.
                  final next = await Navigator.push<int>(
                    context,
                    MaterialPageRoute(builder: profile),
                  );
                  if (!context.mounted || next == null || next == 0) return;
                  Navigator.pop(context, next);
                  return;
                }
                Navigator.pop(context, i);
              },
            )
          : null,
      appBar: exercise == null
          ? AppBar(title: const Text('训练记录'))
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
                        : () =>
                              openExerciseGuide(context, entry, widget.figure),
                    child: const Text('看指导'),
                  ),
                IconButton(
                  tooltip: '器械设置',
                  icon: const Icon(Icons.more_horiz_rounded),
                  onPressed: writing ? null : adjustMachine,
                ),
              ],
              toolbarHeight: 48,
              automaticallyImplyLeading: widget.initialExercise != null,
              centerTitle: false,
              titleSpacing: 12,
              title: widget.initialExercise == null
                  ? TextButton.icon(
                      onPressed: writing
                          ? null
                          : () => setState(() => exercise = null),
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
