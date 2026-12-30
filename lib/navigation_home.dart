import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'design_system.dart';
import 'data_backup.dart';
import 'data_management_page.dart';
import 'exercise_catalog.dart';
import 'exercise_library.dart';
import 'figure_picker.dart';
import 'floor_exercise_progress.dart';
import 'floor_focus_picker.dart';
import 'floor_header.dart';
import 'floor_progress_bar.dart';
import 'floor_set_editor.dart';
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
import 'exercise_variants.dart';
import 'profile.dart';
import 'rest_notification.dart';
import 'progress_view.dart';
import 'training_effects.dart';
import 'training_log.dart';
import 'training_overview.dart';
import 'training_page.dart';
import 'week/history_undo.dart';
import 'week_view.dart';
import 'workout.dart';
import 'workout_navigation.dart';
import 'workout_summary.dart';

class NavigationHome extends StatefulWidget {
  const NavigationHome({
    super.key,
    required this.figure,
    required this.onSaveFigure,
    this.currentTime = DateTime.now,
    this.fromTraining = false,
    this.profileOnly = false,
    this.onImported,
    this.beforeData,
    this.log = const TrainingLog(),
    this.gymStore = const GymStore(),
  });
  final DateTime Function() currentTime;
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
  WorkoutTab tab = WorkoutTab.home;
  bool weekFromHome = false;
  final historyUndo = HistoryUndo();
  final floorScroll = ScrollController(keepScrollOffset: false);
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    refreshTimer?.cancel();
    historyUndo.dispose();
    floorScroll.dispose();
    super.dispose();
  }

  Muscle? focusMuscle;
  late DateTime floorDay = trainingDay(widget.currentTime());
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
              tab = WorkoutTab.floor;
              focusMuscle = null;
            });
          }
        },
      ),
    ),
  );

  Timer? refreshTimer;
  void scheduleRefresh(List<TrainingSet> rows) {
    if (widget.profileOnly) return;
    refreshTimer?.cancel();
    final now = widget.currentTime().toLocal();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    final active = Workout.active(rows, now);
    final expires = active?.sets.last.time.add(Workout.timeout);
    final next = expires != null && expires.isBefore(midnight)
        ? expires
        : midnight;
    refreshTimer = Timer(next.difference(now), () {
      if (mounted) reloadHistory();
    });
  }

  late Future<List<TrainingSet>> history;
  List<TrainingSet>? latest;
  void track(Future<List<TrainingSet>> next) {
    history = next;
    latest = null;
    next.then((rows) {
      if (!mounted || !identical(history, next)) return;
      latest = rows;
      scheduleRefresh(rows);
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

  Future<void> openProfile() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => NavigationHome(
          profileOnly: true,
          figure: widget.figure,
          onSaveFigure: widget.onSaveFigure,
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

  final searchSession = ExerciseSearchSession();
  final trainingKey = GlobalKey<TrainingPageState>();
  FloorTrainingSession? draft;
  // Visiting a Home challenge before the first set must not replace the
  // exercise the user was preparing on Floor. Both share the same visit.
  FloorTrainingSession? _challengeDraft;
  TrainingPage? training;
  WorkoutTab? returnTab;
  bool preview = false;

  void train(String name, {String? resumeId}) {
    if (training != null) return;
    final rows = latest;
    final resume =
        rows != null && draft?.valid(rows, widget.currentTime()) == true
        ? draft
        : null;
    final challenge = _challengeDraft;
    final reopen =
        resume != null &&
        !resume.recorded &&
        challenge != null &&
        challenge.id == resume.id &&
        challenge.name == name;
    setState(() {
      training = TrainingPage(
        key: trainingKey,
        searchSession: searchSession,
        excluded: excluded,
        historyUndo: historyUndo,
        log: widget.log,
        figure: widget.figure,
        initialExercise: name,
        resumeId: resumeId,
        currentTime: widget.currentTime,
        showNavigation: true,
        draft: reopen ? challenge : resume,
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
      final next = finished ? null : page.draft ?? draft;
      if (next == null ||
          next.recorded ||
          draft?.recorded == true ||
          next.id != draft?.id) {
        _challengeDraft = null;
        draft = next;
      } else if (next.name != draft?.name &&
          ((returnTab ?? tab) == WorkoutTab.home ||
              next.name == _challengeDraft?.name)) {
        _challengeDraft = next;
      } else {
        draft = next;
      }
      training = null;
      tab = destination == null
          ? returnTab ?? tab
          : WorkoutTab.values[destination];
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
      if (tab != WorkoutTab.floor) setState(() => tab = WorkoutTab.floor);
      return true;
    }
    final rows = latest;
    if (tab != WorkoutTab.floor || rows == null) return false;
    final now = widget.currentTime();
    if (draft?.valid(rows, now) != true) draft = null;
    final active = Workout.active(rows, now);
    final name = draft?.name ?? active?.sets.last.exercise;
    if (name == null) return false;
    preview = true;
    train(name, resumeId: active?.id);
    return true;
  }

  void finishSwipe(bool commit) {
    if (training == null) return;
    if (preview) {
      preview = false;
      if (!commit) setState(() => training = null);
    } else if (commit) {
      leaveTraining(WorkoutTab.floor.index, false);
    } else if (returnTab != null) {
      setState(() => tab = returnTab!);
      returnTab = null;
    }
  }

  Future<List<TrainingSet>> saveWeek(
    List<TrainingSet> original,
    List<TrainingSet> next,
  ) async {
    final List<TrainingSet> saved;
    try {
      saved = await widget.log.saveCorrection(original, next);
    } catch (_) {
      if (mounted) reloadHistory();
      rethrow;
    }
    if (mounted) setState(() => track(Future.value(saved)));
    if (next.length < original.length) {
      final today = trainingDay(widget.currentTime());
      // A transferred note/end marker can replace a surviving object.
      final remaining = {
        for (final row in next) (row.workout, restSource(row)),
      };
      await cancelRemovedRest(
        original.where(
          (s) =>
              trainingDay(s.time) == today &&
              !remaining.contains((s.workout, restSource(s))),
        ),
      );
    }
    return saved;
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
    DateTime now, {
    String? onlyExercise,
    bool startWithPlans = false,
  }) async {
    // track() invalidates the old callbacks before the next frame is built.
    if (!identical(rows, latest)) return;
    final current = draft?.valid(rows, now) == true ? draft : null;
    final finished = await showFloorEditor(
      context,
      FloorEditor(
        searchSession: searchSession,
        undo: historyUndo,
        currentId: current?.id,
        currentTime: widget.currentTime,
        onlyExercise: onlyExercise,
        startWithPlans: startWithPlans,
        rows: rows,
        now: now,
        log: widget.log,
        options: options,
        figure: widget.figure,
        store: widget.log.todayPlan,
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
      draft = null;
      _challengeDraft = null;
    }
    reloadHistory();
  }

  Widget exerciseRow(
    ExerciseFamily family,
    List<TrainingSet> today, {
    required VoidCallback variants,
    required List<Widget> alsoLogged,
    required int pending,
    required VoidCallback open,
    required bool common,
    TrainingSet? previous,
    bool top = false,
    bool bottom = false,
  }) {
    final e = family.preferred;
    final title = exerciseRowTitle(family);
    final custom = options.custom[e.name];
    final illustration = custom != null && custom.photo.isNotEmpty
        ? FutureBuilder<Directory>(
            future: localDirectory(),
            builder: (_, state) => state.hasData
                ? Image.file(
                    File('${state.requireData.path}/${custom.photo}'),
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Icon(Icons.fitness_center),
                  )
                : const SizedBox.shrink(),
          )
        : ExercisePicture(e, widget.figure, size: common ? 58 : 50);
    const radius = Radius.circular(16);
    return LayoutBuilder(
      builder: (context, constraints) {
        final c = context.floorColors;
        final w = (constraints.maxWidth + 2 * pageInset(context)).clamp(
          0.0,
          600.0,
        );
        final stackProgress =
            today.isNotEmpty &&
            (family.members.length > 1 ||
                constraints.maxWidth < 275 ||
                MediaQuery.textScalerOf(context).scale(14) > 18);
        final progress = FloorExerciseProgress(
          name: e.name,
          done: today.length,
          pending: pending,
          open: open,
        );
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
            child: Column(
              children: [
                InkWell(
                  key: ValueKey(e.name),
                  onTap: () => train(e.name),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: common ? 80 : 71),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        9,
                        7,
                        today.isEmpty ? 12 : 0,
                        7,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: w * .16,
                            height: common ? 58 : 50,
                            child: Center(child: illustration),
                          ),
                          SizedBox(width: w * .03),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: common
                                        ? (w * .044).clamp(14.0, 17.0)
                                        : 15,
                                  ),
                                ),
                                if (title != e.name)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: exerciseDetail(
                                      e,
                                      today.firstOrNull ?? previous,
                                      options,
                                      color: c.onSurfaceVariant,
                                      title: title,
                                      today: today.isNotEmpty,
                                    ),
                                  ),
                                if (today.isNotEmpty) ...[
                                  if (title == e.name)
                                    FloorLastSet(today.first, options),
                                  if (stackProgress) progress,
                                ] else if (title == e.name && !common)
                                  Text(
                                    exerciseFocus(e)?.label ?? e.region,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: c.onSurfaceVariant,
                                    ),
                                  )
                                else if (title == e.name && previous != null)
                                  previousLine(c, previous),
                              ],
                            ),
                          ),
                          if (family.members.length > 1)
                            VariantButton(family, variants),
                          if (today.isNotEmpty && !stackProgress)
                            ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: w * .4),
                              child: progress,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                ...alsoLogged,
              ],
            ),
          ),
        );
      },
    );
  }

  Widget previousLine(ColorScheme colors, TrainingSet last) {
    if (last.measured ||
        last.bodyweightPullUp ||
        last.assisted ||
        last.weightedPullUp) {
      return Text(
        '上次 ${last.result(options.weight(last.kg), options.unit)}',
        style: TextStyle(fontSize: 13, color: colors.onSurfaceVariant),
      );
    }
    final load = last.kg == 0
        ? '无负重'
        : '${perDumbbell(last.exercise) ? '单只 ' : ''}${options.weight(last.kg)} ${options.unit}';
    final dark = colors.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 7,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                color: dark
                    ? colors.surfaceContainerHigh
                    : const Color(0xfff0f2f5),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                '上次重量',
                style: TextStyle(
                  color: dark
                      ? colors.onSurfaceVariant
                      : const Color(0xff676c75),
                  fontSize: 12,
                  height: 19 / 12,
                ),
              ),
            ),
            Text(
              load,
              style: TextStyle(
                color: dark ? colors.onSurface : const Color(0xff464b54),
                fontWeight: FontWeight.w600,
                fontSize: 14,
                height: 20 / 14,
              ),
            ),
          ],
        ),
      ),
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
    }
    final available = excluded;
    final ranked = available == null
        ? <Exercise>[]
        : data.ranked(
            available,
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
    // Preserve recommendation order across families. Only saved sets can
    // change the default movement within a family.
    final latestSets = <String, TrainingSet>{};
    for (final row in rows) {
      if (!row.time.isAfter(data.now)) latestSets[row.exercise] ??= row;
    }
    final groups = groupExercises(
      filtered ? ranked : frequent,
      recent: latestSets.keys,
    );
    final picks = filtered ? groups : groups.take(3);
    final others = filtered
        ? const <ExerciseFamily>[]
        : groups.skip(3).toList();
    final logged = data.todayExercises.keys.toSet();

    Future<void> search() async {
      final choice = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: floorRoute(
            (_) => ExerciseLibrary.training(
              session: searchSession,
              excluded: available!,
              figure: widget.figure,
              latest: latestSets,
              logged: logged,
              options: options,
            ),
          ),
        ),
      );
      if (mounted && choice != null) train(choice);
    }

    final targets = SessionTargets.lookup(widget.log, visit?.id);
    final counts = visit?.counts ?? const <String, int>{};
    int pending(String name) {
      final done = counts[name] ?? 0;
      if (done == 0) return 0;
      final target = SessionTargets.goalFor(
        targets,
        name,
        data.todayExercises[name]?.firstOrNull,
      );
      return target > done ? target - done : 0;
    }

    Widget card(
      ExerciseFamily family, {
      bool common = false,
      bool top = false,
      bool bottom = false,
    }) {
      final e = family.preferred;
      final today = data.todayExercises[e.name] ?? const <TrainingSet>[];
      return exerciseRow(
        family,
        today,
        variants: () async {
          final choice = await chooseVariant(
            context,
            family,
            widget.figure,
            latest: latestSets,
            today: logged,
            options: options,
          );
          if (mounted && choice != null) train(choice.name);
        },
        // Keep the editor for each movement already logged today one tap away.
        alsoLogged: [
          for (final v in family.members)
            if (v != e && logged.contains(v.name))
              Padding(
                padding: const EdgeInsets.only(left: 18, right: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => train(v.name),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(v.name),
                          ),
                        ),
                      ),
                    ),
                    Flexible(
                      child: FloorExerciseProgress(
                        name: v.name,
                        done: data.todayExercises[v.name]!.length,
                        pending: pending(v.name),
                        open: () => openToday(
                          context,
                          rows,
                          data.now,
                          onlyExercise: v.name,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
        ],
        pending: pending(e.name),
        open: () => openToday(context, rows, data.now, onlyExercise: e.name),
        common: common,
        previous: latestSets[e.name],
        top: top,
        bottom: bottom,
      );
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
      if (focusMuscle case final m?)
        Align(
          alignment: Alignment.centerLeft,
          child: InputChip(
            label: Text('主练 · ${m.label}'),
            onDeleted: () => setState(() => focusMuscle = null),
          ),
        ),
      const SizedBox(height: 3),
      FloorActions(
        count: filtered ? groups.length : null,
        onSearch: available == null ? null : search,
        onClear: () => filter({}),
      ),
      if (available == null)
        gymStatus
      else if (ranked.isEmpty) ...[
        const Text('当前条件下没有可推荐的动作。'),
        TextButton(onPressed: editGym, child: const Text('调整可用器械')),
      ],
      for (final e in picks) card(e, common: true),
      if (others.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 7),
          child: Text(
            '其他可练动作  ${others.length}',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          ),
        ),
        for (final (i, e) in others.indexed)
          card(e, top: i == 0, bottom: i == others.length - 1),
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
      onExercise: train,
      header: header,
      home: home,
      rows: rows,
      data: data,
      figure: widget.figure,
      onWeek: () => setState(() {
        weekFromHome = true;
        tab = WorkoutTab.week;
      }),
      onTrain: () {
        final time = widget.currentTime();
        if (last != null && Workout.resumableAt(last.time, time)) {
          train(last.exercise, resumeId: home.active!.id);
          return;
        }
        // A tap may beat the midnight timer or the 12-hour expiry.
        if (last != null) setState(() {});
        final current = trainingDay(time) == data.today
            ? data
            : TrainingOverview(rows, time, options);
        final available = current.ranked(excluded!, home.lastFocus);
        chooseFocus(
          current,
          previous: available
              .map(exerciseFocus)
              .whereType<TrainingFocus>()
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
            padding: EdgeInsets.only(
              left: pageInset(context),
              right: pageInset(context),
              top: 12,
              bottom: viewport.maxHeight < 600 ? 10 : 14,
            ),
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
          floor: tab == WorkoutTab.floor
              ? FloorTheme(child: Builder(builder: screen))
              : screen(context),
          training: training,
          begin: beginSwipe,
          finish: finishSwipe,
        );
  Widget screen(BuildContext context) {
    final title = tab.title;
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
                                    child: equipmentArtwork(
                                      context,
                                      'assets/equipment-clay/list/$id.webp',
                                      height: 50,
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
                      session: searchSession,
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
                    final now = widget.currentTime();
                    final data = rows == null
                        ? null
                        : TrainingOverview(rows, now, options);
                    final header = tab == WorkoutTab.floor
                        ? FloorHeader(
                            onPlans: rows == null || excluded == null
                                ? null
                                : () => openToday(
                                    context,
                                    rows,
                                    now,
                                    startWithPlans: true,
                                  ),
                            onResults: rows == null || data == null
                                ? null
                                : () => Navigator.push<void>(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => WorkoutSummary(
                                        visits: Workout.group(
                                          data.todayExercises.values.expand(
                                            (sets) => sets,
                                          ),
                                        ),
                                        day: data.today,
                                        rows: rows,
                                        figure: widget.figure,
                                        options: options,
                                      ),
                                    ),
                                  ),
                          )
                        : tab == WorkoutTab.home
                        ? _HomeHeader(title, now, openProfile)
                        : PageHeading(title);
                    if (tab == WorkoutTab.home &&
                        !snapshot.hasError &&
                        data != null &&
                        rows != null &&
                        excluded != null) {
                      return dashboard(data, rows, now, header);
                    }
                    final progressReady =
                        tab == WorkoutTab.progress &&
                        data != null &&
                        rows != null &&
                        !snapshot.hasError;
                    Widget content({double? viewportHeight}) => ListView(
                      key: PageStorageKey(title),
                      controller: tab == WorkoutTab.floor ? floorScroll : null,
                      padding: EdgeInsets.fromLTRB(
                        pageInset(context),
                        12,
                        pageInset(context),
                        tab == WorkoutTab.week ? 10 : 24,
                      ),
                      children: [
                        if (!progressReady &&
                            (tab != WorkoutTab.week ||
                                data == null ||
                                snapshot.hasError)) ...[
                          header,
                          if (tab != WorkoutTab.floor)
                            const SizedBox(height: 10),
                        ],
                        if (snapshot.hasError)
                          TextButton(
                            onPressed: reloadHistory,
                            child: const Text('训练记录读取失败，点此重试'),
                          )
                        else if (data == null || rows == null)
                          const LinearProgressIndicator()
                        else if (tab == WorkoutTab.floor)
                          ...floor(context, data, rows)
                        else if (tab == WorkoutTab.week)
                          WeekView(
                            header: header,
                            save: saveWeek,
                            undo: historyUndo,
                            showHomeDuration: weekFromHome,
                            viewportHeight: viewportHeight,
                            rows: rows,
                            data: data,
                            figure: widget.figure,
                            options: options,
                            onTrainMuscle: (m) => setState(() {
                              tab = WorkoutTab.floor;
                              focusMuscle = m;
                            }),
                          )
                        else if (tab == WorkoutTab.home)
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
                    if (tab != WorkoutTab.week) return content();
                    return LayoutBuilder(
                      builder: (_, box) =>
                          content(viewportHeight: box.maxHeight),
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
          if (tab == WorkoutTab.floor)
            FutureBuilder<List<TrainingSet>>(
              future: history,
              builder: (_, snapshot) {
                final now = widget.currentTime(), rows = snapshot.data;
                if (rows == null) return const SizedBox.shrink();
                final today = TodayTraining(rows, now);
                if (today.count == 0) return const SizedBox.shrink();
                // FutureBuilder retains old data while a replacement read is
                // pending. Keep the bar's footprint but block stale taps.
                final ready =
                    snapshot.connectionState == ConnectionState.done &&
                    identical(rows, latest);
                return AbsorbPointer(
                  absorbing: !ready,
                  child: Opacity(
                    opacity: ready ? 1 : .5,
                    child: FloorProgressBar(
                      today: today,
                      open: () => openToday(context, rows, now),
                    ),
                  ),
                );
              },
            ),
          WorkoutNavigation(
            index: tab.index,
            onSelect: (i) {
              setState(() {
                weekFromHome = false;
                tab = WorkoutTab.values[i];
              });
            },
          ),
        ],
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader(this.title, this.now, this.openProfile);
  final String title;
  final DateTime now;
  final VoidCallback openProfile;

  @override
  Widget build(BuildContext context) {
    final heading = PageHeading(title);
    final date = Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: HomeDate(now),
    );
    final settings = ProfileButton(openProfile);
    if (MediaQuery.textScalerOf(context).scale(14) > 14) {
      return HeaderWrap(
        children: [
          heading,
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: date),
              settings,
            ],
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: heading),
        const SizedBox(width: 8),
        date,
        settings,
      ],
    );
  }
}

class HomeDate extends StatelessWidget {
  const HomeDate(this.date, {super.key});

  final DateTime date;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxWidth: 8 * MediaQuery.textScalerOf(context).scale(15),
    ),
    child: HeaderDate(date),
  );
}
