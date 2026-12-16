import 'package:material_ui/material_ui.dart';

import 'exercise_catalog.dart';
import 'exercise_guide.dart';
import 'equipment_guide.dart';

import 'figure_picker.dart';
import 'planned_exercise_picker.dart';

class ExerciseLibrary extends StatefulWidget {
  const ExerciseLibrary({
    super.key,
    required this.choices,
    this.planned,
    this.planFigure = DemoFigure.male,
    this.logged = const {},
  }) : figure = null;
  final DemoFigure planFigure;
  final Set<String>? planned;
  final Set<String> logged;
  const ExerciseLibrary.guides({super.key, required DemoFigure this.figure})
    : choices = catalog,
      planned = null,
      planFigure = figure,
      logged = const {};
  final DemoFigure? figure;
  bool get guidance => figure != null;
  final List<Exercise> choices;
  @override
  State<ExerciseLibrary> createState() => _ExerciseLibraryState();
}

class _ExerciseLibraryState extends State<ExerciseLibrary> {
  String query = '';
  String? region, equipment;
  GuideCategory? category;

  Widget categoryRail(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final present = widget.choices.map(guideCategory).toSet();
    return SizedBox(
      width: 72,
      child: Material(
        color: colors.surfaceContainerLow,
        child: ListView(
          primary: false,
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            for (final item in <GuideCategory?>[
              null,
              ...GuideCategory.values.where(present.contains),
            ])
              Semantics(
                selected: category == item,
                button: true,
                child: InkWell(
                  onTap: () => setState(() => category = item),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (category == item)
                          Positioned(
                            left: 0,
                            child: Container(
                              width: 3,
                              height: 22,
                              decoration: BoxDecoration(
                                color: colors.primary,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 8,
                          ),
                          child: Text(
                            item?.label ?? '全部',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: category == item
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                              fontWeight: category == item
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget filter(
    String label,
    String? selected,
    Iterable<String> values,
    ValueChanged<String?> change,
  ) => PopupMenuButton<String>(
    tooltip: '筛选$label',
    initialValue: selected ?? '',
    onSelected: (v) => setState(() => change(v == '' ? null : v)),
    itemBuilder: (_) => [
      PopupMenuItem(value: '', child: Text('全部$label')),
      for (final v in values.toSet()) PopupMenuItem(value: v, child: Text(v)),
    ],
    child: Chip(
      label: Text(selected ?? '全部$label'),
      avatar: const Icon(Icons.expand_more, size: 18),
    ),
  );
  @override
  Widget build(BuildContext context) {
    if (widget.planned case final plan?) {
      return PlannedExercisePicker(
        choices: widget.choices,
        planned: plan,
        logged: widget.logged,
        figure: widget.planFigure,
      );
    }
    final rows = widget.choices
        .where(
          (e) =>
              matchesExercise(e, query, region, equipment) &&
              (category == null || guideCategory(e) == category),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.guidance ? '动作指导' : '中文动作库'),
        actions: [
          if (widget.guidance)
            TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const EquipmentGuide()),
              ),
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('器械图鉴'),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: widget.guidance
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      categoryRail(context),
                      Expanded(child: results(rows)),
                    ],
                  )
                : results(rows),
          ),
        ),
      ),
    );
  }

  Widget results(List<Exercise> rows) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: '搜索动作，例如「卧推」',
          ),
          onChanged: (v) => setState(() => query = v),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Wrap(
          spacing: 8,
          children: [
            if (!widget.guidance)
              filter(
                '部位',
                region,
                widget.choices.map((e) => e.region),
                (v) => region = v,
              ),
            filter(
              '器械',
              equipment,
              widget.choices.map((e) => e.equipment),
              (v) => equipment = v,
            ),
          ],
        ),
      ),
      Expanded(
        child: rows.isEmpty
            ? const Center(child: Text('没有匹配的动作，试试其他关键词或筛选。'))
            : ListView.builder(
                key: ValueKey((query, region, equipment, category)),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                itemCount: rows.length,
                itemBuilder: (context, i) {
                  final e = rows[i];
                  return ListTile(
                    title: Text(e.name),
                    subtitle: Text(
                      e.region == '未分类'
                          ? '历史动作'
                          : '${e.region} · ${e.equipment}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      if (widget.guidance) {
                        openExerciseGuide(context, e, widget.figure!);
                      } else {
                        Navigator.pop(context, e.name);
                      }
                    },
                  );
                },
              ),
      ),
    ],
  );
}
