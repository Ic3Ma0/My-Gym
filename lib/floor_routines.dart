part of 'floor_progress_bar.dart';

extension _FloorRoutines on _FloorEditorState {
  TodayArrangement get snapshot =>
      TodayArrangement(plan, order, removed, routines);

  bool get canPlan =>
      !planning && !planError && !closing && writes == 0 && exiting == null;

  Future<void> openRoutines() async {
    if (!canPlan) return;
    FocusScope.of(context).unfocus();
    final visible = cards;
    final choice = await showModalBottomSheet<RoutineChoice>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      showDragHandle: false,
      sheetAnimationStyle: GymDesign.sheetMotion(context),
      builder: floorRoute(
        (_) => RoutineShelf(
          library: routines.library,
          figure: widget.figure,
          options: widget.options,
          hasToday: visible.isNotEmpty,
        ),
      ),
    );
    if (!mounted || choice == null || !canPlan) return;
    WorkoutRoutine? item = choice.routine;
    if (choice.action != RoutineAction.use) {
      final initial = routines;
      var expected = initial;
      item = await Navigator.push<WorkoutRoutine>(
        context,
        MaterialPageRoute(
          builder: floorRoute(
            (_) => RoutinePage(
              initial: choice,
              state: initial,
              options: widget.options,
              figure: widget.figure,
              today: {
                for (final name in visible) name: goal(name).clamp(1, 12),
              },
              persist: (state) async {
                if (!canPlan || !expected.matches(routines)) return false;
                final saved = await storeRoutine(snapshot.withLibrary(state));
                if (saved) expected = state;
                return saved;
              },
              pick: (selected) => pickExercises(selected, logged: const {}),
            ),
          ),
        ),
      );
    }
    if (!mounted || item == null || !canPlan) return;
    await applyRoutine(item);
  }

  Future<bool> storeRoutine(TodayArrangement layout) => saveLayout(
    layout.names,
    layout.order,
    hidden: layout.removed,
    updated: layout.routines,
  );

  Future<void> applyRoutine(WorkoutRoutine item) async {
    final visible = cards;
    final logged = groups.keys.toSet();
    final fresh = item.exercises.keys.where((n) => !visible.contains(n)).length;
    var replace = false;
    if (visible.isNotEmpty) {
      final decision = await showModalBottomSheet<bool>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: false,
        sheetAnimationStyle: GymDesign.sheetMotion(context),
        builder: floorRoute(
          (ctx) => SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                spacing: 10,
                children: [
                  Text('使用「${item.title}」', style: GymDesign.heading),
                  Text('今天已练 ${logged.length} 个动作，已有记录会保留。相同动作只保留一份。'),
                  FilledButton(
                    onPressed: fresh == 0
                        ? null
                        : () => Navigator.pop(ctx, false),
                    child: Text('追加 $fresh 个新动作'),
                  ),
                  OutlinedButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('替换待练动作'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('取消'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      if (!mounted || decision == null || !canPlan) return;
      replace = decision;
    }
    final before = snapshot;
    final next = before.use(
      item,
      visible: visible,
      logged: logged,
      replace: replace,
    );
    if (!await storeRoutine(next) || !mounted) return;
    offerRoutineUndo(before, item.title);
  }

  Widget routineStatus() {
    final undo = priorRoutine;
    final c = context.floorColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: c.selectedFill,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.only(left: 12, right: 4),
          child: Row(
            spacing: 8,
            children: [
              Icon(Icons.list_alt_rounded, color: c.tertiary, size: 18),
              Expanded(
                child: Text(
                  undo != null ? '已使用「$appliedTitle」' : routines.active!.title,
                  style: TextStyle(
                    color: c.tertiary,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (undo != null)
                TextButton(
                  onPressed: canPlan ? () => storeRoutine(undo) : null,
                  child: const Text('撤销'),
                )
              else
                TextButton(
                  onPressed: canPlan ? openRoutines : null,
                  child: const Text('换计划'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
