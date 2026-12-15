import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'exercise_catalog.dart';
import 'gym_equipment.dart';
import 'workout.dart';
import 'workout_navigation.dart';
import 'system_workout.dart';
import 'exercise_guide.dart';
import 'exercise_library.dart';
import 'training_log.dart';
import 'quick_set_panel.dart';
import 'session_report.dart';
import 'lift_progress.dart';

import 'figure_picker.dart';

class TrainingPage extends StatefulWidget {
  const TrainingPage({
    super.key,
    required this.log,
    required this.figure,
    this.initialExercise,
    this.showNavigation = false,
    this.options = const GymOptions(),
    this.gymStore = const GymStore(),
  });
  final bool showNavigation;
  final GymOptions options;
  final GymStore gymStore;
  final DemoFigure figure;
  final String? initialExercise;
  final TrainingLog log;
  @override
  State<TrainingPage> createState() => _TrainingPageState();
}

class _TrainingPageState extends State<TrainingPage>
    with WidgetsBindingObserver {
  late GymOptions options = widget.options;
  String? workoutId;
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!options.lockLog || exercise == null) return;
    if (state == AppLifecycleState.paused &&
        ModalRoute.of(context)?.isCurrent == true) {
      workoutChannel
          .invokeMethod('lock', {
            'exercise': exercise,
            'kg': kg,
            'reps': reps,
            'targetSets': goals[exercise] ?? 3,
            'workout': workoutId,
            'label': '${options.weight(kg)} ${options.unit} × $reps 次',
          })
          .catchError((_) => null);
    } else if (state == AppLifecycleState.resumed) {
      clearLockSet().catchError((_) {});
      refreshAfterLock();
    }
  }

  Future<void> refreshAfterLock() async {
    try {
      final next = await widget.log.read();
      if (mounted && !writing) setState(() => sets = next);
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
      builder: (ctx) => AlertDialog(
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
                decoration: InputDecoration(labelText: '重量步长（${options.unit}）'),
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
      builder: (_) => ExerciseLibrary(
        choices: exerciseChoices(sets.map((s) => s.exercise)),
      ),
    ),
  );

  List<TrainingSet> sets = [];
  String? exercise, error;
  double kg = 0;
  int reps = 8;
  final goals = <String, int>{};
  Exercise? get selectedEntry =>
      catalog.where((e) => e.name == exercise).firstOrNull;
  TrainingSet? undoTarget;
  LiftBest? best;
  bool loading = true, readFailed = false, writing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
    final name = exerciseName(input);
    final last = sets.where((s) => s.exercise == name).firstOrNull;
    final same = last?.workout != null && last?.workout == workoutId;
    final advice = loadAdvice(name, sets, options, current: workoutId);
    setState(() {
      exercise = name;
      best = null;
      goals.putIfAbsent(name, () => last?.targetSets ?? 3);
      kg = same ? last!.kg : advice.kg;
      reps = !same && last != null && kg != last.kg
          ? options.goal.low
          : last?.reps ?? options.goal.low;
      error = null;
    });
  }

  Future<void> persist(List<TrainingSet> next, TrainingSet? nextUndo) async {
    if (writing) return;
    setState(() {
      writing = true;
      error = null;
    });
    try {
      await widget.log.save(next);
      if (mounted) {
        setState(() {
          best = nextUndo == null ? null : weightBest(nextUndo, sets);
          sets = next;
          undoTarget = nextUndo;
        });
        if (best != null && !MediaQuery.disableAnimationsOf(context)) {
          HapticFeedback.mediumImpact().catchError((_) {});
        }
      }
    } catch (_) {
      if (mounted) setState(() => error = '未能保存更改，请重试。');
    } finally {
      if (mounted) setState(() => writing = false);
    }
  }

  void record() {
    if (exercise == null || writing) return;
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
      builder: (ctx) => AlertDialog(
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
    final saved = identical(lastInSession, undoTarget) ? undoTarget : null;
    final goal = goals[name] ?? 3;
    final comparison = saved?.kg == kg && previous != null && best == null
        ? repFeedback(previous.sets, current, goal, options)
        : null;
    return QuickSetPanel(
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
      restSince:
          lastInSession != null &&
              DateTime.now().difference(lastInSession.time).inSeconds <
                  options.rest
          ? lastInSession.time
          : null,
      name: name,
      detail: entry == null ? '' : '${entry.region} · ${entry.equipment} · ',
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
      onGoal: (v) => setState(() => goals[name] = v),
      onSave: record,
      onUndo: undo,
      onNext: widget.showNavigation ? () => Navigator.pop(context, 0) : null,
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
  Widget build(BuildContext context) => PopScope(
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
              onSelect: (i) {
                if (!writing) Navigator.pop(context, i);
              },
            )
          : null,
      appBar: exercise == null
          ? AppBar(title: const Text('训练记录'))
          : AppBar(
              actions: [
                IconButton(
                  tooltip: '器械设置',
                  icon: const Icon(Icons.tune),
                  onPressed: writing ? null : adjustMachine,
                ),
                if (selectedEntry case final entry?)
                  TextButton(
                    onPressed: writing
                        ? null
                        : () =>
                              openExerciseGuide(context, entry, widget.figure),
                    child: const Text('看指导'),
                  ),
              ],
              automaticallyImplyLeading: widget.initialExercise != null,
              title: widget.initialExercise != null
                  ? const Text('训练记录')
                  : TextButton.icon(
                      onPressed: writing
                          ? null
                          : () => setState(() => exercise = null),
                      icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                      label: const Text('换动作'),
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
