import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'design_system.dart';
import 'exercise_catalog.dart';
import 'exercise_library.dart';
import 'figure_picker.dart';
import 'floor_focus_picker.dart';
import 'floor_set_editor.dart';
import 'floor_sets.dart';
import 'floor_theme.dart';
import 'gym_equipment.dart';
import 'gym_settings.dart';
import 'home_dashboard.dart';
import 'home_overview.dart';
import 'local_directory.dart';
import 'muscle_map.dart';
import 'pose_demo.dart';
import 'profile.dart';
import 'progress_view.dart';
import 'training_effects.dart';
import 'training_log.dart';
import 'training_overview.dart';
import 'training_page.dart';
import 'warm_up.dart';
import 'week_view.dart';
import 'workout.dart';
import 'workout_navigation.dart';
import 'workout_summary.dart';

class NavigationHome extends StatefulWidget {
  const NavigationHome({
    super.key,
    required this.figure,
    required this.onSaveFigure,
    this.fromTraining = false,
    this.log = const TrainingLog(),
    this.gymStore = const GymStore(),
  });
  final bool fromTraining;
  final DemoFigure figure;
  final Future<void> Function(DemoFigure) onSaveFigure;
  final TrainingLog log;
  final GymStore gymStore;

  @override
  State<NavigationHome> createState() => _NavigationHomeState();
}

class _NavigationHomeState extends State<NavigationHome>
    with WidgetsBindingObserver {
  DemoFigure? editedFigure;
  late int tab = widget.fromTraining ? 4 : 2;
  final floorScroll = ScrollController(keepScrollOffset: false);
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    floorScroll.dispose();
    super.dispose();
  }

  Muscle? focusMuscle;
  final occupied = <String>{};
  DateTime floorDay = trainingDay(DateTime.now());
  Set<TrainingFocus> get scope {
    if (focusMuscle case final muscle?) return {muscle.floorFocus};
    if (options.floorSelection.isNotEmpty) return options.floorSelection;
    final planned = options.focusOn(DateTime.now().weekday);
    if (planned == TrainingFocus.legs) {
      return {TrainingFocus.legs, TrainingFocus.glutes};
    }
    return {?planned};
  }

  Future<void> chooseFocus(
    TrainingOverview data, {
    BuildContext? sheetContext,
    Set<TrainingFocus> previous = const {},
  }) => showModalBottomSheet<void>(
    context: sheetContext ?? context,
    backgroundColor: Colors.transparent,
    showDragHandle: false,
    isScrollControlled: true,
    useSafeArea: true,
    builder: floorSheet(
      (_) => FloorFocusPicker(
        selected: scope,
        previous: previous,
        counts: data.todaySetsByFocus,
        onApply: (selection) async {
          final next = options.withChanges({
            'floorSelection': selection.map((f) => f.label).toList(),
          });
          await widget.gymStore.saveOptions(next);
          if (mounted) {
            setState(() {
              options = next;
              tab = 0;
              focusMuscle = null;
            });
          }
        },
      ),
    ),
  );

  late Future<List<TrainingSet>> history = widget.log.read();
  Set<String>? excluded;
  bool gymError = false, finishing = false;
  GymOptions options = const GymOptions();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    loadGym();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ModalRoute.of(context)?.isCurrent == true) {
      reloadHistory();
    }
  }

  Future<void> loadGym() async {
    try {
      final next = await widget.gymStore.readExcluded();
      final prefs = await widget.gymStore.readOptions();
      if (mounted) {
        options = prefs;
        setState(() {
          excluded = next;
          gymError = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => gymError = true);
    }
  }

  Future<void> editGym() async {
    final current = excluded;
    if (current == null) return;
    final next = await Navigator.push<Set<String>>(
      context,
      MaterialPageRoute(
        builder: (_) => GymEquipmentPage(
          store: widget.gymStore,
          excluded: current,
          custom: options.custom.keys.toList(),
        ),
      ),
    );
    if (next != null && mounted) setState(() => excluded = next);
  }

  Future<void> train(String? name) async {
    final nextTab = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (_) => TrainingPage(
          log: widget.log,
          figure: widget.figure,
          initialExercise: name,
          showNavigation: true,
          profileBuilder: (_) => NavigationHome(
            fromTraining: true,
            figure: widget.figure,
            onSaveFigure: widget.onSaveFigure,
            log: widget.log,
            gymStore: widget.gymStore,
          ),
          options: options,
          gymStore: widget.gymStore,
        ),
      ),
    );
    if (mounted) {
      if (nextTab != null) setState(() => tab = nextTab);
      if (tab == 0 && floorScroll.hasClients) floorScroll.jumpTo(0);
      reloadHistory();
      await loadGym();
    }
  }

  void reloadHistory() {
    final next = widget.log.read();
    setState(() {
      history = next;
    });
  }

  Widget get gymStatus => gymError
      ? TextButton(onPressed: loadGym, child: const Text('器械配置读取失败，点此重试'))
      : const LinearProgressIndicator();

  Future<void> addMachine() async {
    final next = await Navigator.push<GymOptions>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            AddMachinePage(options: options, store: widget.gymStore),
      ),
    );
    if (next != null && mounted) setState(() => options = next);
  }

  Future<void> correctFloor(
    List<TrainingSet> rows,
    DateTime day,
    List<TrainingSet> Function(DateTime) apply, {
    List<TrainingSet> removed = const [],
    bool undo = false,
    bool fromEditor = false,
  }) async {
    if (finishing || !mounted) throw StateError('正在保存');
    setState(() => finishing = true);
    late final List<TrainingSet> next;
    late final List<TrainingSet> updated;
    try {
      final now = DateTime.now();
      if (trainingDay(now) != day) throw StateError('日期已变化');
      next = apply(now);
      updated = await widget.log.saveCorrection(rows, next);
    } catch (_) {
      if (mounted) {
        setState(() => finishing = false);
        reloadHistory();
        if (!fromEditor) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(undo ? '未能撤销，请核对记录' : '未能移除，请核对日期和记录后重试')),
          );
          return;
        }
      }
      rethrow;
    }
    final saved = Future.value(updated);
    if (mounted) {
      setState(() {
        history = saved;
      });
    }
    try {
      if (removed.isEmpty) return;
      await cancelRemovedRest(removed);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('已删除 ${removed.length} 组记录'),
            action: SnackBarAction(
              label: '撤销',
              onPressed: () async {
                if (!mounted) return;
                if (!identical(saved, history) ||
                    ModalRoute.of(context)?.isCurrent != true ||
                    finishing) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('记录已变化，无法撤销')));
                  return;
                }
                // saveCorrection rechecks the snapshot and merges newer inbox events.
                await correctFloor(next, day, (_) => rows, undo: true);
              },
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => finishing = false);
    }
  }

  Future<void> finish(Workout visit) async {
    if (finishing) return;
    setState(() => finishing = true);
    try {
      final rows = await widget.log.read();
      final active = Workout.active(rows, DateTime.now());
      if (active?.id != visit.id) return;
      final last = active!.sets.last;
      final next = rows
          .map((s) => identical(s, last) ? s.finish(DateTime.now()) : s)
          .toList();
      await widget.log.save(next);
      if (!mounted) return;
      occupied.clear();
      reloadHistory();
      final saved = Workout.group(next).firstWhere((w) => w.id == visit.id);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => WorkoutSummary(
            visits: [saved],
            rows: next,
            figure: widget.figure,
            options: options,
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('未能结束训练，请重试')));
      }
    } finally {
      if (mounted) setState(() => finishing = false);
    }
  }

  Widget exerciseRow(
    Exercise e,
    String reason, {
    bool first = false,
    List<TrainingSet>? previous,
  }) {
    final custom = options.custom[e.name];
    final image = equipmentImage(e);
    final thumbnail = exerciseThumbnail(e.name, widget.figure);
    Widget illustration = const Icon(Icons.fitness_center);
    if (custom != null && custom.photo.isNotEmpty) {
      illustration = FutureBuilder<Directory>(
        future: localDirectory(),
        builder: (_, state) => state.hasData
            ? Image.file(
                File('${state.requireData.path}/${custom.photo}'),
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Icon(Icons.fitness_center),
              )
            : const SizedBox.shrink(),
      );
    } else if (thumbnail != null) {
      illustration = Image.asset(thumbnail, fit: BoxFit.contain);
    } else if (image != null) {
      illustration = Image.asset(
        'assets/equipment-clay/list/$image.webp',
        fit: BoxFit.contain,
      );
    }
    return Builder(
      builder: (context) => Card(
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        color: context.floorColors.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: first
                ? context.floorColors.outline
                : context.floorColors.outlineVariant,
          ),
        ),
        child: InkWell(
          onTap: finishing ? null : () => train(e.name),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 6, 6),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final imageSize = previous == null
                    ? (constraints.maxWidth * .32).clamp(68.0, 128.0)
                    : (constraints.maxWidth * .2).clamp(44.0, 62.0);
                return Row(
                  children: [
                    SizedBox(
                      width: imageSize,
                      height: imageSize * .94,
                      child: illustration,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (previous == null)
                            Text(
                              reason,
                              style: TextStyle(
                                color: context.floorColors.onSurfaceVariant,
                                fontSize: 11,
                              ),
                            ),
                          Text(
                            e.name,
                            style: TextStyle(
                              color: context.floorColors.onSurface,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (previous == null)
                            Text(
                              primaryMuscle(e)?.label ?? e.region,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                            )
                          else if (previous.isNotEmpty)
                            previousLine(previous),
                        ],
                      ),
                    ),
                    availabilityMenu(e),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget previousLine(List<TrainingSet> sets) {
    final last = sets.last;
    final load = last.kg == 0
        ? '无负重'
        : '${perDumbbell(last.exercise) ? '单只 ' : ''}${options.weight(last.kg)} ${options.unit}';
    final same = sets.every((s) => s.kg == last.kg);
    final candidates = [
      if (same && sets.length <= 4)
        '上次 $load × ${sets.map((s) => s.reps).join('/')}',
      if (sets.length > 1) '上次末组 $load × ${last.reps}',
      '上次 ${sets.length} 组',
    ];
    const style = TextStyle(fontSize: 13);
    return LayoutBuilder(
      builder: (context, box) {
        final painter = TextPainter(
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        );
        final label = candidates.firstWhere((line) {
          painter.text = TextSpan(
            text: line,
            style: DefaultTextStyle.of(context).style.merge(
              style.copyWith(color: context.floorColors.onSurfaceVariant),
            ),
          );
          painter.layout(maxWidth: box.maxWidth);
          return !painter.didExceedMaxLines;
        }, orElse: () => candidates.last);
        painter.dispose();
        return Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style.copyWith(color: context.floorColors.onSurfaceVariant),
        );
      },
    );
  }

  Widget availabilityMenu(Exercise e) {
    final items = options.custom.containsKey(e.name)
        ? [e.name]
        : requiredEquipment(e);
    if (items.isEmpty) return const Icon(Icons.chevron_right);
    return PopupMenuButton<String>(
      tooltip: '器械占用 · ${e.name}',
      itemBuilder: (_) => [
        for (final item in items)
          PopupMenuItem(value: item, child: Text('$item 暂时被占用')),
      ],
      onSelected: (item) {
        if (floorScroll.hasClients) floorScroll.jumpTo(0);
        setState(() => occupied.add(item));
      },
    );
  }

  List<Widget> floor(
    BuildContext context,
    TrainingOverview data,
    List<TrainingSet> rows,
  ) {
    if (floorDay != data.today) {
      floorDay = data.today;
      focusMuscle = null;
      occupied.clear();
    }
    final available = excluded;
    final ranked = available == null || scope.isEmpty
        ? <Exercise>[]
        : data.ranked({...available, ...occupied}, scope, muscle: focusMuscle);
    final visit = Workout.active(rows, DateTime.now());
    List<TrainingSet> previousSets(String name) =>
        Workout.group(
          rows.where((s) => s.exercise == name && workoutKey(s) != visit?.id),
        ).firstOrNull?.sets ??
        const [];

    final picks = <Exercise, String>{};
    final eligible = ranked.where((e) {
      final done = visit?.sets.where((s) => s.exercise == e.name).toList();
      return done == null ||
          done.isEmpty ||
          done.length < (done.last.targetSets ?? 3);
    }).toList();
    final seen = rows.map((s) => s.exercise).toSet();
    if (eligible.isNotEmpty) {
      picks[eligible.first] = '均衡训练';
      final covered = {primaryMuscle(eligible.first)?.floorFocus};
      for (final e in eligible.skip(1)) {
        if (covered.add(primaryMuscle(e)?.floorFocus)) picks[e] = '兼顾所选部位';
      }
      final near = eligible
          .where(
            (e) =>
                !picks.containsKey(e) &&
                loadAdvice(e.name, rows, options, current: visit?.id).near,
          )
          .firstOrNull;
      if (near != null && picks.length < 3) picks[near] = '接近加重';
      final different = eligible
          .where((e) => !picks.containsKey(e) && !seen.contains(e.name))
          .firstOrNull;
      if (different != null && picks.length < 3) picks[different] = '尝试不同动作';
      for (final e in eligible) {
        if (picks.length >= 3) break;
        picks.putIfAbsent(e, () => seen.contains(e.name) ? '延续上次训练' : '补足训练部位');
      }
    }
    final others = ranked.where((e) => !picks.containsKey(e)).toList();
    return [
      Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              hint: '查看今日训练成果',
              child: InkWell(
                onTap: finishing
                    ? null
                    : () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => WorkoutSummary(
                            visits: Workout.group(
                              data.todayExercises.values.expand((sets) => sets),
                            ),
                            day: data.today,
                            rows: rows,
                            figure: widget.figure,
                            options: options,
                          ),
                        ),
                      ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      children: [
                        Text(
                          '今天已练',
                          style: TextStyle(
                            color: context.floorColors.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          '${data.setsPerDay[data.today] ?? 0} 组',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: context.floorColors.onSurface,
                            fontSize: 17,
                          ),
                        ),
                        Text(
                          '· ${data.todayExercises.length} 个动作',
                          style: TextStyle(
                            color: context.floorColors.onSurfaceVariant,
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: context.floorColors.onSurface,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (visit != null)
            TextButton(
              onPressed: finishing ? null : () => finish(visit),
              child: const Text('结束训练'),
            ),
        ],
      ),
      if (data.todayExercises.isNotEmpty)
        FloorSets(
          key: ValueKey(data.today),
          data: data,
          figure: widget.figure,
          onEdit: finishing
              ? null
              : (row, number) => editFloorSet(
                  context,
                  data,
                  rows,
                  row,
                  number,
                  (change) => correctFloor(
                    rows,
                    data.today,
                    (now) => change.apply(rows, now),
                    fromEditor: true,
                    removed: change.kg == null ? [row] : const [],
                  ),
                ),
          onRemove: finishing
              ? null
              : (sets) async {
                  if (await confirmRemoval(context, sets) && mounted) {
                    await correctFloor(
                      rows,
                      data.today,
                      (now) => removeTodayExercise(rows, sets, now),
                      removed: sets,
                    );
                  }
                },
        ),
      const Divider(height: 1),
      const SizedBox(height: 10),
      Row(
        children: [
          const Expanded(
            child: Text('训练部位', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
          TextButton.icon(
            onPressed: available == null
                ? null
                : () => chooseFocus(data, sheetContext: context),
            icon: const Icon(Icons.add, size: 17),
            label: const Text('选择部位'),
          ),
        ],
      ),
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final f in scope)
            ActionChip(
              avatar: Icon(
                Icons.check,
                size: 15,
                color: context.floorColors.onSurface,
              ),
              backgroundColor: context.floorColors.surfaceContainerHigh,
              labelStyle: TextStyle(color: context.floorColors.onSurface),
              label: Text('${f.label} · ${data.todaySetsByFocus[f] ?? 0} 组'),
              onPressed: available == null
                  ? null
                  : () => chooseFocus(data, sheetContext: context),
            ),
        ],
      ),
      const SizedBox(height: 16),
      if (focusMuscle != null || occupied.isNotEmpty)
        Wrap(
          spacing: 6,
          children: [
            if (focusMuscle case final m?)
              InputChip(
                label: Text('主练 · ${m.label}'),
                onDeleted: () => setState(() => focusMuscle = null),
              ),
            for (final item in occupied)
              ActionChip(
                avatar: const Icon(Icons.close, size: 16),
                label: Text('$item 占用中'),
                tooltip: '恢复 $item',
                onPressed: () => setState(() => occupied.remove(item)),
              ),
          ],
        ),
      OutlinedButton.icon(
        onPressed: available == null || finishing ? null : () => train(null),
        icon: const Icon(Icons.search),
        label: const Text('手动选动作'),
      ),
      if (scope.isNotEmpty) const Text('今日推荐'),
      const SizedBox(height: 5),
      if (available == null)
        gymStatus
      else if (scope.isEmpty)
        Text(
          '选择训练部位后，查看适合的动作。',
          style: TextStyle(color: context.floorColors.onSurfaceVariant),
        )
      else if (ranked.isEmpty)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('当前条件下没有可推荐的动作。'),
            TextButton(onPressed: editGym, child: const Text('调整可用器械')),
          ],
        )
      else ...[
        if (picks.isEmpty) const Text('本场已完成当前范围内的动作，可继续加组或结束训练。'),
        for (final (index, e) in picks.entries.indexed)
          KeyedSubtree(
            key: ValueKey(e.key.name),
            child: exerciseRow(
              e.key,
              e.value,
              first: index == 0,
              previous: previousSets(e.key.name),
            ),
          ),
        if (others.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 6),
            child: Text('其他可练动作（${others.length}）'),
          ),
          for (final e in others)
            exerciseRow(
              e,
              visit?.counts.containsKey(e.name) == true ? '本场已练' : e.region,
            ),
        ],
      ],
    ];
  }

  Widget dashboard(
    TrainingOverview data,
    List<TrainingSet> rows,
    DateTime now,
    Widget header,
  ) {
    final home = HomeOverview(rows, now, data);
    final last = home.active?.sets.last;
    final content = HomeDashboard(
      header: header,
      home: home,
      rows: rows,
      data: data,
      figure: widget.figure,
      onWeek: () => setState(() => tab = 1),
      onTrain: finishing
          ? null
          : () {
              if (last != null) {
                train(last.exercise);
                return;
              }
              final available = data.ranked({
                ...excluded!,
                ...occupied,
              }, home.lastFocus);
              chooseFocus(
                data,
                previous: available
                    .map((e) => primaryMuscle(e)!.floorFocus)
                    .toSet(),
              );
            },
    );
    return LayoutBuilder(
      builder: (_, viewport) => SingleChildScrollView(
        key: const PageStorageKey('Home'),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: viewport.maxHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: content,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      tab == 0 ? FloorTheme(child: Builder(builder: screen)) : screen(context);
  Widget screen(BuildContext context) {
    final title = ['今日训练', '一周训练', 'My Gym', '训练进展', '我的健身房'][tab];
    final heading = Text(
      title,
      style: Theme.of(context).textTheme.headlineLarge?.copyWith(
        fontFamily: tab == 2 ? brandFont : null,
        fontWeight: tab == 2 ? FontWeight.w800 : FontWeight.bold,
      ),
    );
    final body = tab == 4
        ? ProfilePage(
            figure: editedFigure ?? widget.figure,
            onSaveFigure: (figure) async {
              await widget.onSaveFigure(figure);
              if (mounted && widget.fromTraining) {
                setState(() => editedFigure = figure);
              }
            },
            gymControls: [
              if (excluded == null)
                gymStatus
              else
                TrainingCard(
                  featured: true,
                  child: InkWell(
                    onTap: editGym,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: GymDesign.gutter,
                        vertical: GymDesign.gap,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text('可用器械', style: GymDesign.title),
                              ),
                              Text(
                                '${[...gymItems, ...options.custom.keys].where((i) => !excluded!.contains(i)).length} 项',
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface,
                                ),
                              ),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                          if (catalog.any(
                            (e) =>
                                equipmentImage(e) != null &&
                                !requiredEquipment(e).any(excluded!.contains),
                          ))
                            Row(
                              children: [
                                for (final id in {
                                  for (final e in [
                                    ...catalog.where(
                                      (e) => e.equipment == '固定器械',
                                    ),
                                    ...catalog,
                                  ])
                                    if (!requiredEquipment(e)
                                        .any(excluded!.contains))
                                      equipmentImage(e),
                                }.whereType<String>().take(4))
                                  Expanded(
                                    child: Image.asset(
                                      'assets/equipment-clay/list/$id.webp',
                                      height: 50,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (excluded != null)
                GymActionCard(
                  icon: Icons.add_a_photo_outlined,
                  title: '添加我的器械',
                  subtitle: '已有 ${options.custom.length} 项自定义器械',
                  onTap: addMachine,
                ),
              GymActionCard(
                icon: Icons.menu_book_outlined,
                title: '动作指导与器械图鉴',
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ExerciseLibrary.guides(
                      figure: editedFigure ?? widget.figure,
                    ),
                  ),
                ),
              ),
            ],
          )
        : SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: FutureBuilder<List<TrainingSet>>(
                  future: history,
                  builder: (context, snapshot) {
                    final rows = snapshot.data;
                    final now = DateTime.now();
                    final data = rows == null
                        ? null
                        : TrainingOverview(rows, now, options);
                    final header = Row(
                      children: [
                        if (tab == 0 || tab == 2)
                          const Image(
                            image: brandLogo,
                            width: 42,
                            height: 42,
                            excludeFromSemantics: true,
                          ),
                        Expanded(
                          child: tab == 0 || tab == 2
                              ? FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: heading,
                                )
                              : heading,
                        ),
                        if (tab == 2) ...[
                          const SizedBox(width: 10),
                          HomeDate(now),
                        ],
                        if (tab == 0 &&
                            options.cardio.isNotEmpty &&
                            excluded != null)
                          TextButton.icon(
                            onPressed: () => showModalBottomSheet(
                              backgroundColor: Colors.transparent,
                              context: context,
                              builder: floorSheet(
                                (_) => WarmUp(items: options.cardio),
                              ),
                            ),
                            icon: const Icon(
                              Icons.local_fire_department_outlined,
                              size: 18,
                            ),
                            label: const Text('热身'),
                          ),
                      ],
                    );
                    if (tab == 2 &&
                        !snapshot.hasError &&
                        data != null &&
                        rows != null &&
                        excluded != null) {
                      return dashboard(data, rows, now, header);
                    }
                    return ListView(
                      key: PageStorageKey(title),
                      controller: tab == 0 ? floorScroll : null,
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                      children: [
                        if (tab == 0)
                          Text(
                            '${DateTime.now().month} 月 ${DateTime.now().day} 日 · 周${"一二三四五六日"[DateTime.now().weekday - 1]}',
                            style: TextStyle(
                              color: context.floorColors.onSurfaceVariant,
                            ),
                          ),
                        header,
                        SizedBox(height: tab == 0 ? 2 : 12),
                        if (snapshot.hasError)
                          TextButton(
                            onPressed: reloadHistory,
                            child: const Text('训练记录读取失败，点此重试'),
                          )
                        else if (data == null || rows == null)
                          const LinearProgressIndicator()
                        else if (tab == 0)
                          ...floor(context, data, rows)
                        else if (tab == 1)
                          WeekView(
                            rows: rows,
                            data: data,
                            figure: widget.figure,
                            options: options,
                            onTrainMuscle: (m) => setState(() {
                              tab = 0;
                              focusMuscle = m;
                            }),
                          )
                        else if (tab == 2)
                          gymStatus
                        else
                          ProgressView(
                            figure: widget.figure,
                            data: data,
                            options: options,
                            rows: rows,
                            onTrain: train,
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          );
    return Scaffold(
      body: body,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (tab != 2)
            FutureBuilder<List<TrainingSet>>(
              future: history,
              builder: (_, snapshot) {
                final visit = Workout.active(
                  snapshot.data ?? [],
                  DateTime.now(),
                );
                if (visit == null) return const SizedBox.shrink();
                final last = visit.sets.last;
                return Material(
                  color: Theme.of(context).colorScheme.surfaceContainer,
                  child: ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    leading: Icon(
                      Icons.play_circle_outline,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    title: Text('继续 · ${last.exercise}'),
                    subtitle: Text(
                      '${perDumbbell(last.exercise) ? '单只 ' : ''}${options.weight(last.kg)} ${options.unit} × ${last.reps} 次',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: finishing
                        ? null
                        : widget.fromTraining
                        ? () => Navigator.pop(context, 0)
                        : () => train(last.exercise),
                  ),
                );
              },
            ),
          WorkoutNavigation(
            index: tab,
            onSelect: (i) {
              if (widget.fromTraining) {
                if (i != tab) Navigator.pop(context, i);
              } else {
                setState(() => tab = i);
              }
            },
          ),
        ],
      ),
    );
  }
}

class HomeDate extends StatelessWidget {
  const HomeDate(this.date, {super.key});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final weekday = '周${"一二三四五六日"[date.weekday - 1]}';
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '${date.month} 月 ${date.day} 日，$weekday',
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 100, maxHeight: 42),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Text(
                '${date.month}月${date.day}',
                style: TextStyle(
                  fontSize: 15,
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox.square(
                dimension: 4,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Theme.of(context).colorScheme.tertiary,
                  ),
                ),
              ),
              Text(
                weekday,
                style: TextStyle(
                  fontSize: 15,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
