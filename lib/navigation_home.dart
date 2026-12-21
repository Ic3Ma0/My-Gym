import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'design_system.dart';
import 'data_backup.dart';
import 'data_management_page.dart';
import 'exercise_catalog.dart';
import 'exercise_library.dart';
import 'figure_picker.dart';
import 'floor_focus_picker.dart';
import 'floor_progress_bar.dart';
import 'today_training_plan.dart';
import 'floor_theme.dart';
import 'floor_training_session.dart';
import 'floor_training_swipe.dart';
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
    this.profileOnly = false,
    this.onImported,
    this.beforeData,
    this.log = const TrainingLog(),
    this.gymStore = const GymStore(),
  });
  final bool fromTraining, profileOnly;
  final ValueChanged<GymBackup>? onImported;
  final Future<void> Function()? beforeData;
  final DemoFigure figure;
  final Future<void> Function(DemoFigure) onSaveFigure;
  final TrainingLog log;
  final GymStore gymStore;

  @override
  State<NavigationHome> createState() => NavigationHomeState();
}

class NavigationHomeState extends State<NavigationHome>
    with WidgetsBindingObserver {
  DemoFigure? editedFigure;
  int tab = 2;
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
    return options.floorSelection;
  }

  Future<void> filterWrites = Future.value();
  void filter(Set<TrainingFocus> selection) {
    final next = options.withChanges({
      'floorSelection': selection.map((f) => f.label).toList(),
    });
    setState(() {
      options = next;
      focusMuscle = null;
    });
    filterWrites = filterWrites.then((_) async {
      try {
        await widget.gymStore.saveOptions(next);
      } catch (_) {
        if (mounted && identical(options, next)) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('选择未能保存，仅本次生效')));
        }
      }
    });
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
        allowClear: tab == 0,
        previous: previous,
        counts: data.todaySetsByFocus,
        onApply: (selection) async {
          final next = options.withChanges({
            'floorSelection': selection.map((f) => f.label).toList(),
          });
          await filterWrites;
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

  late Future<List<TrainingSet>> history;
  List<TrainingSet>? latest;
  void track(Future<List<TrainingSet>> next) {
    history = next;
    latest = null;
    next.then((rows) {
      if (identical(history, next)) latest = rows;
    }, onError: (Object _) {});
  }

  Set<String>? excluded;
  bool gymError = false;
  GymOptions options = const GymOptions();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    track(widget.log.read());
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

  Future<(DemoFigure, GymOptions)> openProfile({bool training = false}) async {
    var figure = widget.figure;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => NavigationHome(
          profileOnly: true,
          fromTraining: training,
          figure: figure,
          onSaveFigure: (value) async {
            await widget.onSaveFigure(value);
            figure = value;
          },
          log: widget.log,
          gymStore: widget.gymStore,
          onImported: widget.onImported,
          beforeData: widget.beforeData,
        ),
      ),
    );
    if (mounted) {
      reloadHistory();
      await loadGym();
    }
    return (figure, options);
  }

  bool savingPreferences = false;
  Future<void> preferences(bool unit) async {
    var draft = options;
    final next = await showDialog<GymOptions>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, update) {
          void change(String key, dynamic value) =>
              update(() => draft = draft.withChanges({key: value}));
          return AlertDialog(
            scrollable: true,
            title: Text(unit ? '重量单位' : '训练偏好'),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (unit)
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final pounds in [false, true])
                        ChoiceChip(
                          label: Text(pounds ? 'lb' : 'kg'),
                          selected: draft.pounds == pounds,
                          onSelected: (_) => change('pounds', pounds),
                        ),
                    ],
                  )
                else ...[
                  const Text('训练目标'),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final goal in LiftGoal.values)
                        ChoiceChip(
                          label: Text(goal.label),
                          selected: goal == draft.goal,
                          onSelected: (_) => change('goal', goal.name),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('组间休息'),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final seconds in {60, 90, 120, 180, options.rest})
                        ChoiceChip(
                          label: Text('$seconds 秒'),
                          selected: seconds == draft.rest,
                          onSelected: (_) => change('rest', seconds),
                        ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('锁屏记组'),
                    value: draft.lockLog,
                    onChanged: (v) => change('lockLog', v),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, draft),
                child: const Text('保存'),
              ),
            ],
          );
        },
      ),
    );
    if (next == null || !mounted) return;
    setState(() => savingPreferences = true);
    try {
      await widget.gymStore.saveOptions(next);
      if (mounted) setState(() => options = next);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('偏好未能保存，请重试')));
      }
    } finally {
      if (mounted) setState(() => savingPreferences = false);
    }
  }

  Future<void> manageData() async {
    await widget.beforeData?.call();
    if (!mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => DataManagementPage(
          log: widget.log,
          training: widget.fromTraining,
          onChanged: (backup) async {
            widget.onImported?.call(backup);
            if (mounted) {
              setState(() => editedFigure = backup.figure);
              await loadGym();
            }
          },
        ),
      ),
    );
  }

  final trainingKey = GlobalKey<TrainingPageState>();
  FloorTrainingSession? draft;
  TrainingPage? training;
  int? returnTab;
  bool preview = false;

  void train(String? name) {
    if (training != null) return;
    final rows = latest;
    final resume =
        rows != null &&
            draft?.name == name &&
            draft?.valid(rows, DateTime.now()) == true
        ? draft
        : null;
    setState(() {
      training = TrainingPage(
        key: trainingKey,
        log: widget.log,
        figure: widget.figure,
        initialExercise: name,
        showNavigation: true,
        draft: resume,
        openProfile: () => openProfile(training: true),
        options: options,
        onHistory: (rows) => setState(() => track(Future.value(rows))),
        onLeave: leaveTraining,
        onChooseNext: () {
          // Explicitly asking for another exercise returns to the filters.
          if (floorScroll.hasClients) floorScroll.jumpTo(0);
        },
      );
    });
  }

  void leaveTraining(int? destination, bool finished) {
    final page = trainingKey.currentState;
    if (page == null || page.writing) return;
    setState(() {
      draft = finished ? null : page.draft ?? draft;
      if (finished) occupied.clear();
      training = null;
      tab = destination ?? returnTab ?? tab;
      returnTab = null;
      preview = false;
    });
    reloadHistory();
  }

  bool beginSwipe() {
    if (training != null) {
      final page = trainingKey.currentState;
      if (page == null || page.writing || page.exercise == null) return false;
      returnTab = tab;
      if (tab != 0) setState(() => tab = 0);
      return true;
    }
    final rows = latest;
    if (tab != 0 || rows == null) return false;
    final now = DateTime.now();
    if (draft?.valid(rows, now) != true) draft = null;
    final name = draft?.name ?? Workout.active(rows, now)?.sets.last.exercise;
    if (name == null) return false;
    preview = true;
    train(name);
    return true;
  }

  void finishSwipe(bool commit) {
    if (training == null) return;
    if (preview) {
      preview = false;
      if (!commit) setState(() => training = null);
    } else if (commit) {
      leaveTraining(0, false);
    } else if (returnTab != null) {
      setState(() => tab = returnTab!);
      returnTab = null;
    }
  }

  void reloadHistory() {
    final next = widget.log.read();
    setState(() {
      track(next);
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

  Future<void> openToday(
    BuildContext context,
    List<TrainingSet> rows,
    DateTime now,
  ) async {
    final current = draft?.valid(rows, now) == true ? draft : null;
    final finished = await showFloorEditor(
      context,
      FloorEditor(
        currentId: current?.id,
        rows: rows,
        now: now,
        log: widget.log,
        options: options,
        figure: widget.figure,
        store: TodayTrainingPlan(directory: widget.log.directory),
        onSaved: (updated) {
          if (mounted) {
            setState(() {
              track(Future.value(updated));
            });
          }
        },
        onSelect: (name) {
          if (mounted) train(name);
        },
      ),
    );
    if (!mounted) return;
    if (finished) {
      occupied.clear();
      draft = null;
    }
    reloadHistory();
  }

  Future<void> saveNote(String id, String note) async {
    final updated = await widget.log.saveNote(id, note);
    if (!mounted) return;
    setState(() {
      track(Future.value(updated));
    });
  }

  Widget exerciseRow(
    Exercise e,
    int done, {
    List<TrainingSet>? previous,
    bool top = false,
    bool bottom = false,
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
    final common = previous != null;
    const radius = Radius.circular(18);
    return Builder(
      builder: (context) {
        final c = context.floorColors;
        final w = MediaQuery.sizeOf(context).width.clamp(0.0, 600.0);
        final edge = BorderSide(color: c.outlineVariant.withValues(alpha: .65));
        return Padding(
          padding: EdgeInsets.only(bottom: common ? 8 : 0),
          child: Material(
            clipBehavior: Clip.antiAlias,
            color: c.surfaceContainer,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(
                top: common || top ? radius : Radius.zero,
                bottom: common || bottom ? radius : Radius.zero,
              ),
              side: edge,
            ),
            child: InkWell(
              onTap: () => train(e.name),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: common ? 80 : 71),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(9, 7, 0, 7),
                  child: Row(
                    children: [
                      Container(
                        width: w * .2,
                        height: common ? 56 : 48,
                        decoration: c.brightness == Brightness.dark
                            ? BoxDecoration(
                                color: const Color(0xffeeeeed),
                                borderRadius: BorderRadius.circular(12),
                              )
                            : null,
                        child: illustration,
                      ),
                      SizedBox(width: w * .03),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              e.name,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: common
                                    ? (w * .044).clamp(14.0, 17.0)
                                    : 15,
                              ),
                            ),
                            if (done > 0)
                              Text(
                                '$done 组已完成',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: c.tertiary,
                                  fontWeight: FontWeight.w600,
                                ),
                              )
                            else if (!common)
                              Text(
                                primaryMuscle(e)?.floorFocus.label ?? e.region,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: c.onSurfaceVariant,
                                ),
                              )
                            else if (previous.isNotEmpty)
                              previousLine(previous),
                          ],
                        ),
                      ),
                      availabilityMenu(e),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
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
      icon: const Icon(Icons.more_horiz, size: 21),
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
    final ranked = available == null
        ? <Exercise>[]
        : data.ranked(
            {...available, ...occupied},
            scope.isEmpty ? null : scope,
            muscle: focusMuscle,
          );
    final visit = Workout.active(rows, data.now);
    final filtered = scope.isNotEmpty;
    final frequent = [...ranked];
    if (!filtered) {
      final rank = {for (final (i, e) in ranked.indexed) e: i};
      frequent.sort((a, b) {
        final diff = (data.visits[b.name]?.length ?? 0).compareTo(
          data.visits[a.name]?.length ?? 0,
        );
        return diff != 0 ? diff : rank[a]!.compareTo(rank[b]!);
      });
    }
    final picks = filtered ? ranked : frequent.take(3).toList();
    final others = filtered
        ? <Exercise>[]
        : ranked.where((e) => !picks.contains(e)).toList();
    final previous = <String, List<TrainingSet>>{};
    for (final row in rows) {
      if (workoutKey(row) == visit?.id || row.time.isAfter(data.now)) continue;
      final sets = previous[row.exercise] ??= [];
      if (sets.isEmpty || workoutKey(sets.first) == workoutKey(row)) {
        sets.add(row);
      }
    }
    return [
      const SizedBox(height: 10),
      FloorFocusStrip(
        selection: scope,
        onTap: available == null
            ? null
            : () => chooseFocus(data, sheetContext: context),
        onFilter: filter,
      ),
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
      const SizedBox(height: 3),
      Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                filtered ? '筛选结果 · ${ranked.length}' : '常用动作',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ),
          if (filtered)
            TextButton(
              onPressed: () => filter({}),
              style: TextButton.styleFrom(
                foregroundColor: context.floorColors.onSurfaceVariant,
              ),
              child: const Text('清空'),
            ),
          TextButton.icon(
            onPressed: available == null ? null : () => train(null),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              foregroundColor: context.floorColors.tertiary,
            ),
            icon: const Icon(Icons.add, size: 17),
            label: const Text('添加动作'),
          ),
        ],
      ),
      if (available == null)
        gymStatus
      else if (ranked.isEmpty) ...[
        const Text('当前条件下没有可推荐的动作。'),
        TextButton(onPressed: editGym, child: const Text('调整可用器械')),
      ],
      for (final e in picks)
        KeyedSubtree(
          key: ValueKey(e.name),
          child: exerciseRow(
            e,
            data.todayExercises[e.name]?.length ?? 0,
            previous: previous[e.name]?.reversed.toList() ?? const [],
          ),
        ),
      if (others.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 7),
          child: Text(
            '其他可练动作  ${others.length}',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          ),
        ),
        for (final (i, e) in others.indexed)
          exerciseRow(
            e,
            data.todayExercises[e.name]?.length ?? 0,
            top: i == 0,
            bottom: i == others.length - 1,
          ),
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
      onTrain: () {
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
          previous: available.map((e) => primaryMuscle(e)!.floorFocus).toSet(),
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
  Widget build(BuildContext context) => widget.profileOnly
      ? screen(context)
      : FloorTrainingSwipe(
          floor: tab == 0
              ? FloorTheme(child: Builder(builder: screen))
              : screen(context),
          training: training,
          begin: beginSwipe,
          finish: finishSwipe,
        );
  Widget screen(BuildContext context) {
    final title = ['今日训练', '一周训练', 'My Gym', '训练进展'][tab];
    final heading = Text(
      title,
      style: Theme.of(context).textTheme.headlineLarge?.copyWith(
        fontFamily: tab == 2 ? brandFont : null,
        fontWeight: tab == 2 ? FontWeight.w800 : FontWeight.bold,
      ),
    );
    final body = widget.profileOnly
        ? ProfilePage(
            figure: editedFigure ?? widget.figure,
            onSaveFigure: (figure) async {
              await widget.onSaveFigure(figure);
              if (mounted) {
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
                                child: Text('我的器械', style: GymDesign.title),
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
                title: '动作库与器械图鉴',
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ExerciseLibrary.guides(
                      figure: editedFigure ?? widget.figure,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text('设置', style: GymDesign.heading),
              if (excluded != null) ...[
                GymActionCard(
                  icon: Icons.tune,
                  title: '训练偏好',
                  subtitle: '${options.goal.label} · 休息 ${options.rest} 秒',
                  onTap: () => preferences(false),
                ),
                GymActionCard(
                  icon: Icons.scale_outlined,
                  title: '重量单位',
                  subtitle: options.unit,
                  onTap: () => preferences(true),
                ),
              ],
              GymActionCard(
                icon: Icons.storage_outlined,
                title: '数据管理',
                subtitle: '本地备份、恢复与导出',
                onTap: manageData,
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
                          Image(
                            image: brandLogo,
                            width: tab == 0 ? 34 : 42,
                            height: 42,
                            excludeFromSemantics: true,
                          ),
                        Expanded(
                          child: tab == 0 || tab == 2
                              ? FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child:
                                      tab != 0 || rows == null || data == null
                                      ? heading
                                      : Tooltip(
                                          message: '查看今日训练成果',
                                          child: InkWell(
                                            onTap: () => Navigator.push<void>(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) => WorkoutSummary(
                                                  visits: Workout.group(
                                                    data.todayExercises.values
                                                        .expand((sets) => sets),
                                                  ),
                                                  day: data.today,
                                                  rows: rows,
                                                  figure: widget.figure,
                                                  options: options,
                                                  onSaveNote: saveNote,
                                                ),
                                              ),
                                            ),
                                            child: heading,
                                          ),
                                        ),
                                )
                              : heading,
                        ),
                        if (tab == 2) ...[
                          const SizedBox(width: 10),
                          HomeDate(now),
                          ProfileButton(() => openProfile()),
                        ],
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
                      padding: EdgeInsets.fromLTRB(
                        20,
                        tab == 0 ? 15 : 20,
                        20,
                        24,
                      ),
                      children: [
                        if (tab == 0)
                          Text(
                            '${now.month} 月 ${now.day} 日 · 周${"一二三四五六日"[now.weekday - 1]}',
                            style: TextStyle(
                              color: context.floorColors.onSurfaceVariant,
                            ),
                          ),
                        header,
                        SizedBox(height: tab == 0 ? 0 : 12),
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
                            onSaveNote: saveNote,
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
    if (widget.profileOnly) {
      return PopScope(
        canPop: !savingPreferences,
        child: Scaffold(
          appBar: AppBar(title: const Text('个人中心')),
          body: AbsorbPointer(absorbing: savingPreferences, child: body),
        ),
      );
    }
    return Scaffold(
      body: body,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (tab != 2)
            FutureBuilder<List<TrainingSet>>(
              future: history,
              builder: (_, snapshot) {
                if (tab == 0) {
                  final now = DateTime.now(), rows = snapshot.data;
                  if (rows == null) return const SizedBox.shrink();
                  final today = TodayTraining(rows, now);
                  if (today.count == 0) return const SizedBox.shrink();
                  return FloorProgressBar(
                    today: today,
                    open: () => openToday(context, rows, now),
                  );
                }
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
                    onTap: () => train(last.exercise),
                  ),
                );
              },
            ),
          WorkoutNavigation(
            index: tab,
            onSelect: (i) {
              setState(() => tab = i);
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
