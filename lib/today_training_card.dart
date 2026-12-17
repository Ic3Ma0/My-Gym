import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'design_system.dart';
import 'exercise_library.dart';
import 'figure_picker.dart';
import 'floor_theme.dart';
import 'today_exercise_tile.dart';
import 'today_set_editor.dart';
import 'today_training_plan.dart';
import 'training_log.dart';
import 'training_overview.dart';
import 'workout.dart';

class TodayTrainingCard extends StatefulWidget {
  const TodayTrainingCard({
    super.key,
    required this.saved,
    required this.onUndo,
    required this.insight,
    required this.currentId,
    required this.correct,
    required this.latest,
    required this.figure,
    required this.current,
    required this.options,
    required this.goals,
    required this.store,
    required this.onSelect,
    this.onPlanned,
  });
  final String currentId;
  final List<TrainingSet> Function() latest;
  final Future<List<TrainingSet>> Function(List<TrainingSet>, SetCorrection)
  correct;
  final DemoFigure figure;
  final TrainingSet? saved;
  final VoidCallback? onUndo;
  final String? insight;
  final String current;
  final GymOptions options;
  final Map<String, int> goals;
  final TodayTrainingPlan store;
  final ValueChanged<String>? onSelect;
  final void Function(DateTime day, Set<String> names)? onPlanned;

  @override
  State<TodayTrainingCard> createState() => _TodayTrainingCardState();
}

class _TodayTrainingCardState extends State<TodayTrainingCard> {
  Timer? shortcut;
  double dy = 0;
  bool open = false;

  @override
  void didUpdateWidget(TodayTrainingCard old) {
    super.didUpdateWidget(old);
    if (!identical(old.saved, widget.saved)) {
      shortcut?.cancel();
      if (widget.saved != null) {
        shortcut = Timer(
          const Duration(seconds: 6),
          () => setState(() => shortcut = null),
        );
      } else {
        shortcut = null;
      }
    }
  }

  @override
  void dispose() {
    shortcut?.cancel();
    super.dispose();
  }

  Future<void> expand() async {
    if (open || widget.onSelect == null) return;
    open = true;
    try {
      final name = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        showDragHandle: false,
        sheetAnimationStyle: GymDesign.sheetMotion(context),
        builder: floorSheet((_) => _Sheet(card: widget)),
      );
      if (mounted && name != null && name != widget.current) {
        widget.onSelect?.call(name);
      }
    } finally {
      open = false;
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onVerticalDragStart: (_) => dy = 0,
    onVerticalDragUpdate: (d) => dy += d.delta.dy,
    onVerticalDragEnd: (d) {
      if (dy < -16 || (d.primaryVelocity ?? 0) < -220) expand();
    },
    child: Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: widget.onSelect == null ? null : expand,
            borderRadius: BorderRadius.circular(12),
            child: const SizedBox(
              height: 48,
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '今日训练',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (shortcut != null)
          IconButton(
            tooltip: '撤销上一组',
            onPressed: widget.onUndo,
            icon: const Icon(Icons.undo_rounded),
          ),
      ],
    ),
  );
}

class _Sheet extends StatefulWidget {
  const _Sheet({required this.card});
  final TodayTrainingCard card;
  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> with WidgetsBindingObserver {
  TodayTrainingCard get card => widget.card;
  late TodayTraining today;
  late List<TrainingSet> records;
  late final initialRecords = card.latest();
  Set<String> plan = {};
  final touched = <String>{};
  String? error;
  bool busy = false;
  String? receipt;
  Timer? receiptTimer;

  void acknowledge(String message) {
    receiptTimer?.cancel();
    setState(() => receipt = message);
    receiptTimer = Timer(const Duration(seconds: 3), () {
      setState(() => receipt = null);
    });
  }

  Timer? midnight;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void dispose() {
    receiptTimer?.cancel();
    midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        today.day != trainingDay(DateTime.now())) {
      load();
    }
  }

  Future<void> load() async {
    final now = DateTime.now();
    records = card.latest();
    final data = TodayTraining(records, now);
    midnight?.cancel();
    midnight = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      load,
    );
    setState(() {
      today = data;
      error = null;
      busy = true;
      plan = {};
      touched.clear();
      receipt = null;
    });
    try {
      final names = await card.store.read(now);
      if (mounted && today == data) setState(() => plan = names);
    } catch (_) {
      if (mounted && today == data) setState(() => error = '今日安排读取失败，点此重试');
    } finally {
      if (mounted && today == data) setState(() => busy = false);
    }
  }

  Future<void> edit() async {
    final data = today;
    final selected = await Navigator.push<Set<String>>(
      context,
      MaterialPageRoute(
        builder: floorRoute(
          (_) => ExerciseLibrary(
            choices: card.options.choices([
              card.current,
              ...plan,
              ...records.map((s) => s.exercise),
            ]),
            planned: {...plan, card.current},
            planFigure: card.figure,
            logged: records
                .where((s) => s.workout == card.currentId)
                .map((s) => s.exercise)
                .toSet(),
          ),
        ),
      ),
    );
    if (!mounted || selected == null) return;
    if (data.day != trainingDay(DateTime.now())) {
      await load();
      return;
    }
    setState(() => busy = true);
    try {
      await card.store.save(data.day, selected);
      card.onPlanned?.call(data.day, selected);
      if (mounted && today == data) {
        plan = selected;
        acknowledge(selected.isEmpty ? '安排已清空' : '安排已保存 · 点动作开始记组');
      }
    } catch (_) {
      if (mounted) setState(() => error = '安排未能保存，点此重新读取');
    } finally {
      if (mounted && today == data) setState(() => busy = false);
    }
  }

  Future<void> correct(
    String name,
    int goal, {
    TrainingSet? row,
    int? number,
  }) async {
    if (busy) return;
    final shown = records;
    final day = today.day;
    if (receipt != null) {
      receiptTimer?.cancel();
      setState(() => receipt = null);
    }
    String? result;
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
          original: row,
          number: number,
          records: shown,
          goal: goal,
          currentId: card.currentId,
          options: card.options,
          save: (change) async {
            if (day != trainingDay(DateTime.now())) throw StateError('日期已变化');
            final updated = await card.correct(shown, change);
            if (mounted) {
              setState(() {
                result = change.addition != null
                    ? '已补记一组'
                    : change.kg == null
                    ? '已删除第 $number 组'
                    : '第 $number 组已更新';
                touched.add(name);
                records = updated;
                today = TodayTraining(records, DateTime.now());
              });
            }
          },
        ),
      ),
    );
    if (!mounted) return;
    if (!identical(records, card.latest())) await load();
    if (mounted && day == today.day && result != null) acknowledge(result!);
  }

  Widget row(String name) {
    final daily = today.actual[name] ?? const <TrainingSet>[];
    final visits = Workout.group(daily);
    final goal =
        card.goals[name] ??
        records.where((s) => s.exercise == name).firstOrNull?.targetSets ??
        3;
    final currentSets = records
        .where((s) => s.workout == card.currentId && s.exercise == name)
        .toList()
        .reversed
        .toList();
    final earlier = visits.where((v) => v.id != card.currentId);
    final currentToday = daily
        .where((s) => s.workout == card.currentId)
        .toList();
    return TodayExerciseTile(
      name: name,
      goal: goal,
      current: name == card.current,
      completed: currentSets.length,
      sets: currentToday,
      earlier: earlier.toList(),
      options: card.options,
      ended: earlier.isNotEmpty && !plan.contains(name) && name != card.current,
      onSelect: busy ? null : () => Navigator.pop(context, name),
      onAdd: busy ? null : () => correct(name, goal),
      onEdit: busy
          ? null
          : (row, number, target) =>
                correct(name, target, row: row, number: number),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unchanged =
        identical(initialRecords, records) && identical(records, card.latest());
    final names = {...plan, ...today.actual.keys, ...touched, card.current};
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .76,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: GymDesign.gutter,
                ),
                shrinkWrap: true,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '今日训练',
                          style: GymDesign.heading.copyWith(
                            color: context.floorColors.onSurface,
                          ),
                        ),
                      ),
                      if (card.onUndo != null && unchanged)
                        IconButton(
                          tooltip: '撤销上一组',
                          onPressed: busy
                              ? null
                              : () {
                                  Navigator.pop(context);
                                  card.onUndo!();
                                },
                          icon: const Icon(Icons.undo_rounded),
                        ),
                    ],
                  ),
                  if (card.insight != null && unchanged) Text(card.insight!),
                  const SizedBox(height: 4),
                  Text(
                    '已练 ${today.actual.length} 项 · ${today.count} 组 · ${today.metrics.timeLabel} ${today.metrics.timeText}',
                    style: TextStyle(
                      color: context.floorColors.onSurfaceVariant,
                    ),
                  ),
                  if (error != null)
                    TextButton(onPressed: load, child: Text(error!)),
                  for (final name in names) ...[
                    const SizedBox(height: 10),
                    row(name),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: receipt != null,
                child: Text(
                  receipt ??
                      (today.count == 0
                          ? '点动作开始记组 · 点 ＋ 补记'
                          : '点次数修改  ·  点 ＋ 补记'),
                  textAlign: TextAlign.center,
                  style: GymDesign.caption.copyWith(
                    color: receipt == null
                        ? context.floorColors.onSurfaceVariant
                        : context.floorColors.tertiary,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                GymDesign.gutter,
                8,
                GymDesign.gutter,
                12,
              ),
              child: FilledButton.icon(
                onPressed: busy || error != null ? null : edit,
                icon: const Icon(Icons.add),
                label: const Text('安排动作'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
