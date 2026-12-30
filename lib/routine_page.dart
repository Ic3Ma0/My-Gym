import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'design_system.dart';
import 'exercise_catalog.dart';
import 'exercise_variants.dart';
import 'figure_picker.dart';
import 'floor_theme.dart';
import 'floor_header_type.dart';
import 'workout.dart';
import 'workout_routine.dart';

part 'routine_editor.dart';

enum RoutineAction { library, create, saveToday, details, use }

typedef RoutineChoice = ({RoutineAction action, WorkoutRoutine? routine});

Widget _picture(
  String name,
  GymOptions options,
  DemoFigure figure,
  double size,
) => ExercisePicture(
  options.entry(name) ?? Exercise(name, '未分类', '自定义'),
  figure,
  size: size,
);

Widget _card(BuildContext context, Widget child) {
  final c = context.floorColors;
  return Material(
    color: c.surfaceContainerLow,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: c.outlineVariant, width: .8),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

Widget _name(WorkoutRoutine item, {bool large = false}) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisSize: MainAxisSize.min,
  children: [
    Text(
      item.title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: large ? GymDesign.heading : GymDesign.title,
    ),
    const SizedBox(height: 4),
    Builder(
      builder: (context) => Text(
        item.summary,
        style: GymDesign.caption.copyWith(
          color: context.floorColors.onSurfaceVariant,
        ),
      ),
    ),
  ],
);

class RoutineShelf extends StatelessWidget {
  const RoutineShelf({
    super.key,
    required this.library,
    required this.figure,
    required this.options,
    required this.hasToday,
  });
  final List<WorkoutRoutine> library;
  final DemoFigure figure;
  final GymOptions options;
  final bool hasToday;
  @override
  Widget build(BuildContext context) {
    final c = context.floorColors;
    void choose(RoutineAction action, [WorkoutRoutine? routine]) =>
        Navigator.pop(context, (action: action, routine: routine));
    return Material(
      color: c.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(15, 10, 15, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: c.outlineVariant,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Expanded(
                    child: FittedBox(
                      alignment: Alignment.centerLeft,
                      fit: BoxFit.scaleDown,
                      child: Text('动作计划', style: GymDesign.heading),
                    ),
                  ),
                  if (!hasToday)
                    TextButton.icon(
                      onPressed: () => choose(RoutineAction.create),
                      icon: const Icon(Icons.add_rounded, size: 19),
                      label: const Text('新建'),
                      style: TextButton.styleFrom(foregroundColor: c.tertiary),
                    ),
                  IconButton(
                    tooltip: '关闭计划',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 21),
                  ),
                ],
              ),
              if (hasToday)
                _RoutineActions(
                  onCreate: () => choose(RoutineAction.create),
                  onSave: () => choose(RoutineAction.saveToday),
                ),
              if (library.isNotEmpty) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '最近计划',
                        style: GymDesign.caption.copyWith(
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => choose(RoutineAction.library),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('全部计划', style: TextStyle(color: c.tertiary)),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: c.tertiary,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                _card(
                  context,
                  Column(
                    children: [
                      for (final p in library.take(3)) ...[
                        if (p != library.first)
                          const Divider(height: 1, indent: 12, endIndent: 12),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 4, 12, 4),
                          child: Row(
                            spacing: 8,
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () => choose(RoutineAction.details, p),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      spacing: 10,
                                      children: [
                                        _picture(
                                          p.exercises.keys.first,
                                          options,
                                          figure,
                                          50,
                                        ),
                                        Expanded(child: _name(p)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => choose(RoutineAction.use, p),
                                style: TextButton.styleFrom(
                                  backgroundColor: c.selectedFill,
                                  foregroundColor: c.tertiary,
                                  minimumSize: const Size(56, 40),
                                ),
                                child: const Text('使用'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ] else
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    hasToday ? '保存后，下次可以直接使用今天的动作和目标组数。' : '新建第一套计划，下次直接用。',
                    style: TextStyle(color: c.onSurfaceVariant),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class RoutinePage extends StatefulWidget {
  const RoutinePage({
    super.key,
    required this.initial,
    required this.state,
    required this.options,
    required this.figure,
    required this.today,
    required this.persist,
    required this.pick,
  });
  final RoutineChoice initial;
  final RoutineState state;
  final GymOptions options;
  final DemoFigure figure;
  final Map<String, int> today;
  final Future<bool> Function(RoutineState state) persist;
  final Future<Set<String>?> Function(Set<String> names) pick;
  @override
  State<RoutinePage> createState() => _RoutinePageState();
}

class _RoutineActions extends StatelessWidget {
  const _RoutineActions({required this.onCreate, required this.onSave});

  final VoidCallback onCreate, onSave;

  @override
  Widget build(BuildContext context) {
    final c = context.floorColors;
    final style = TextButton.styleFrom(
      foregroundColor: c.onSurface,
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    );
    final create = TextButton.icon(
      onPressed: onCreate,
      style: style,
      icon: const Icon(Icons.add_rounded, size: 20),
      label: const Text('新建计划'),
    );
    final save = TextButton.icon(
      onPressed: onSave,
      style: style,
      icon: const Icon(Icons.bookmark_border_rounded, size: 19),
      label: const Text('保存今日安排'),
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        if (bounds.maxWidth / 2 <
            MediaQuery.textScalerOf(context).scale(15) * 6 + 40) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [create, save],
          );
        }
        return Row(
          children: [
            Expanded(child: create),
            SizedBox(
              height: 18,
              child: VerticalDivider(width: 1, color: c.outlineVariant),
            ),
            Expanded(child: save),
          ],
        );
      },
    );
  }
}

enum _View { library, details, editor }

class _RoutinePageState extends State<RoutinePage> {
  late RoutineState state = widget.state;
  _View view = _View.library;
  _View? previous;
  WorkoutRoutine? detail;
  final title = TextEditingController(), query = TextEditingController();
  final draft = <String, int>{};
  String? original;
  String? error, notice;
  Timer? noticeTimer;
  bool saving = false, fromToday = false, dirty = false;
  @override
  void initState() {
    super.initState();
    final request = widget.initial;
    switch (request.action) {
      case RoutineAction.saveToday:
      case RoutineAction.create:
        edit(today: request.action == RoutineAction.saveToday);
      case RoutineAction.details:
        detail = request.routine;
        view = _View.details;
      default:
        break;
    }
  }

  @override
  void dispose() {
    noticeTimer?.cancel();
    title.dispose();
    query.dispose();
    super.dispose();
  }

  String unique(String base) {
    var candidate = base;
    for (var n = 2; state.library.any((p) => p.title == candidate); n++) {
      candidate = '$base $n';
    }
    return candidate;
  }

  void change(VoidCallback update) {
    setState(() {
      dirty = true;
      error = null;
      update();
    });
  }

  void edit({WorkoutRoutine? item, bool today = false, bool copy = false}) {
    previous = view;
    view = _View.editor;
    fromToday = today;
    original = copy ? null : item?.title;
    title.text = copy
        ? unique('${item!.title} 副本')
        : today
        ? unique('我的训练')
        : item?.title ?? '';
    draft
      ..clear()
      ..addAll(today ? widget.today : item?.exercises ?? const {});
    dirty = false;
    error = null;
  }

  Future<bool> confirm(
    String heading,
    String description,
    String action,
  ) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(heading),
          content: Text(description),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> back() async {
    if (saving) return;
    if (view == _View.library) {
      Navigator.pop(context);
      return;
    }
    if (view == _View.editor &&
        dirty &&
        !await confirm('放弃修改？', '未保存的改动会丢失。', '放弃修改')) {
      return;
    }
    if (mounted) {
      setState(() {
        error = null;
        view = view == _View.editor ? previous! : _View.library;
      });
    }
  }

  Future<void> persist(RoutineState next, String message) async {
    if (saving) return;
    setState(() {
      saving = true;
      error = null;
    });
    final ok = await widget.persist(next);
    if (!mounted) return;
    setState(() {
      saving = false;
      if (!ok) {
        error = '计划未保存，请重试。如安排已变化，请重新打开。';
        return;
      }
      state = next;
      view = _View.library;
      query.clear();
    });
    if (ok) {
      notice = message;
      noticeTimer?.cancel();
      noticeTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => notice = null);
      });
    }
  }

  Future<void> save() async {
    final value = title.text.trim();
    if (value.isEmpty ||
        draft.isEmpty ||
        state.library.any((p) => p.title == value && value != original)) {
      setState(
        () => error = value.isEmpty
            ? '请填写计划名称'
            : draft.isEmpty
            ? '请先选择动作'
            : '已有同名计划，请换个名称',
      );
      return;
    }
    await persist(
      state.recent(WorkoutRoutine(value, draft), replaces: original),
      '计划已保存',
    );
  }

  Future<void> remove(WorkoutRoutine p) async {
    if (await confirm('删除「${p.title}」？', '已安排到今天的动作和训练记录都会保留。', '删除计划') &&
        mounted) {
      await persist(state.without(p.title), '计划已删除');
    }
  }

  void open(WorkoutRoutine p) => setState(() {
    detail = p;
    view = _View.details;
    error = null;
  });
  void use(WorkoutRoutine p) => Navigator.pop(context, p);

  @override
  Widget build(BuildContext context) {
    final lib = view == _View.library;
    return PopScope(
      canPop: lib && !saving,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) back();
      },
      child: Scaffold(
        appBar: lib
            ? null
            : AppBar(
                leading: IconButton(
                  onPressed: saving ? null : back,
                  icon: const Icon(Icons.arrow_back_rounded),
                  tooltip: '返回',
                ),
                title: Text(
                  view == _View.details
                      ? '计划详情'
                      : original != null
                      ? '编辑计划'
                      : fromToday
                      ? '存为计划'
                      : '新建计划',
                  style: GymDesign.heading,
                ),
                actions: [
                  if (view == _View.details)
                    TextButton.icon(
                      onPressed: saving
                          ? null
                          : () => setState(() => edit(item: detail)),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('编辑'),
                    ),
                ],
              ),
        body: SafeArea(
          child: AbsorbPointer(
            absorbing: saving,
            child: Column(
              children: [
                if (saving) const LinearProgressIndicator(),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(color: context.floorColors.error),
                  ),
                Expanded(
                  child: switch (view) {
                    _View.library => library(context),
                    _View.details => details(context, detail!),
                    _View.editor => editor(context),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget library(BuildContext context) {
    final c = context.floorColors;
    final items = state.library;
    final term = query.text.trim().toLowerCase();
    final results = items
        .where(
          (p) => [
            p.title,
            ...p.exercises.keys,
          ].any((s) => s.toLowerCase().contains(term)),
        )
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 6, 4),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: c.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: back,
                          child: const FittedBox(
                            child: Text('今日训练', style: GymDesign.action),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Container(
                          alignment: Alignment.center,
                          height: 40,
                          decoration: BoxDecoration(
                            color: c.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const FittedBox(
                            child: Text('我的计划', style: GymDesign.action),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                onPressed: back,
                tooltip: '关闭计划库',
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        notice ?? '全部计划 · ${items.length}',
                        style: GymDesign.action,
                      ),
                    ),
                  ),
                  if (widget.today.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => setState(() => edit(today: true)),
                      style: TextButton.styleFrom(foregroundColor: c.tertiary),
                      icon: const Icon(Icons.bookmark_border_rounded, size: 18),
                      label: const Text('保存今日安排'),
                    ),
                ],
              ),
              if (items.length > 3)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: query,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                      hintText: '搜计划或动作',
                    ),
                  ),
                ),
              if (results.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(items.isEmpty ? '还没有计划' : '没有匹配的计划'),
                  ),
                ),
              for (final p in results)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: planCard(context, p),
                ),
            ],
          ),
        ),
        _footer('新建计划', () => setState(() => edit()), add: true),
      ],
    );
  }

  Widget planCard(BuildContext context, WorkoutRoutine p) {
    return _card(
      context,
      InkWell(
        onTap: () => open(p),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 13, 10, 10),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: _name(p)),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(60, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: () => use(p),
                    child: const Text('使用'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      alignment: Alignment.centerLeft,
                      fit: BoxFit.scaleDown,
                      child: Row(
                        spacing: 6,
                        children: [
                          for (final name in p.exercises.keys.take(5))
                            _picture(name, widget.options, widget.figure, 55),
                          if (p.exercises.length > 5)
                            Text('+${p.exercises.length - 5}'),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '编辑${p.title}',
                    onPressed: () => setState(() => edit(item: p)),
                    icon: const Icon(Icons.edit_outlined, size: 19),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget details(BuildContext context, WorkoutRoutine p) => Column(
    children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _name(p, large: true),
            const SizedBox(height: 16),
            _card(
              context,
              Column(
                children: [
                  for (final e in p.exercises.entries)
                    ListTile(
                      leading: _picture(
                        e.key,
                        widget.options,
                        widget.figure,
                        46,
                      ),
                      title: Text(e.key, style: GymDesign.action),
                      trailing: Text('${e.value} 组'),
                    ),
                ],
              ),
            ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: () => setState(() => edit(item: p, copy: true)),
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('另存一份'),
                ),
                TextButton.icon(
                  onPressed: () => remove(p),
                  style: TextButton.styleFrom(
                    foregroundColor: context.floorColors.error,
                  ),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('删除计划'),
                ),
              ],
            ),
          ],
        ),
      ),
      _footer('用于今日训练', () => use(p)),
    ],
  );
}

Widget _footer(String label, VoidCallback onPressed, {bool add = false}) =>
    Padding(
      padding: const EdgeInsets.fromLTRB(15, 8, 15, 12),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: onPressed,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 6,
            children: [
              if (add) const Icon(Icons.add_rounded, size: 20),
              Text(label, style: GymDesign.action),
            ],
          ),
        ),
      ),
    );
