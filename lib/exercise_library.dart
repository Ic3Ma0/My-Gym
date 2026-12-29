import 'package:material_ui/material_ui.dart';

import 'design_system.dart';
import 'exercise_variants.dart';
import 'training_log.dart';
import 'workout.dart';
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
    this.latest = const {},
    this.options = const GymOptions(),
  }) : figure = null;
  final DemoFigure planFigure;
  final Set<String>? planned;
  final Set<String> logged;
  final Map<String, TrainingSet> latest;
  final GymOptions options;
  const ExerciseLibrary.guides({super.key, required DemoFigure this.figure})
    : choices = catalog,
      planned = null,
      planFigure = figure,
      logged = const {},
      options = const GymOptions(),
      latest = const {};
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

  final categoryScroll = ScrollController();
  final search = TextEditingController();

  @override
  void dispose() {
    categoryScroll.dispose();
    search.dispose();
    super.dispose();
  }

  Widget categories(ColorScheme colors) => LayoutBuilder(
    builder: (context, constraints) {
      // Leave part of the next category visible on phones.
      final width = ((constraints.maxWidth - 16) / 6.5).clamp(52.0, 62.0);
      return SingleChildScrollView(
        controller: categoryScroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            for (final item in <GuideCategory?>[null, ...GuideCategory.values])
              Builder(
                builder: (context) {
                  final active = category == item;
                  return Semantics(
                    selected: active,
                    button: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        FocusScope.of(context).unfocus();
                        setState(() => category = item);
                        Scrollable.ensureVisible(
                          context,
                          alignment: .5,
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : GymDesign.response,
                        );
                      },
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: width,
                          minHeight: 48,
                        ),
                        child: Center(
                          child: Ink(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? colors.onSurface
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              item?.label ?? '全部',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: active
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: active
                                    ? colors.surface
                                    : colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      );
    },
  );

  bool get compactControls =>
      MediaQuery.sizeOf(context).width < 360 ||
      MediaQuery.textScalerOf(context).scale(16) > 20;

  void openEquipment() {
    FocusScope.of(context).unfocus();
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const EquipmentGuide()));
  }

  Widget guidanceResults(List<ExerciseFamily> rows) {
    final colors = Theme.of(context).colorScheme;
    final compact = compactControls;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        categories(colors),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          child: Material(
            color: colors.surfaceContainerLow,
            shape: GymDesign.shape,
            clipBehavior: Clip.antiAlias,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: search,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      filled: false,
                      border: InputBorder.none,
                      isDense: true,
                      prefixIcon: compact && query.isNotEmpty
                          ? null
                          : const Icon(Icons.search_rounded, size: 22),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      hintText: compact ? '搜索' : '搜索动作',
                      hintMaxLines: 1,
                      suffixIcon: query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: '清空搜索',
                              icon: const Icon(Icons.cancel, size: 18),
                              onPressed: () {
                                search.clear();
                                setState(() => query = '');
                              },
                            ),
                    ),
                    onChanged: (v) => setState(() => query = v),
                  ),
                ),
                SizedBox(
                  height: 22,
                  child: VerticalDivider(
                    width: 1,
                    color: colors.outlineVariant,
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: '筛选器械',
                  initialValue: equipment ?? '',
                  onSelected: (v) =>
                      setState(() => equipment = v.isEmpty ? null : v),
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: '', child: Text('全部器械')),
                    for (final v in equipmentFilters(widget.choices).toSet())
                      PopupMenuItem(value: v, child: Text(v)),
                  ],
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          Text(
                            equipment ?? (compact ? '器械' : '全部器械'),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: equipment == null
                                  ? colors.onSurfaceVariant
                                  : colors.tertiary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.expand_more_rounded,
                            size: 18,
                            color: colors.tertiary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: rows.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        const Text('没有匹配的动作'),
                        TextButton(
                          onPressed: () {
                            categoryScroll.jumpTo(0);
                            search.clear();
                            FocusScope.of(context).unfocus();
                            setState(() {
                              query = '';
                              category = null;
                              equipment = null;
                            });
                          },
                          child: const Text('清空筛选'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  key: ValueKey((query, equipment, category)),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: rows.length,
                  itemBuilder: (context, i) =>
                      guideRow(rows[i], colors, i == 0, i == rows.length - 1),
                ),
        ),
      ],
    );
  }

  void select(Exercise e) {
    FocusScope.of(context).unfocus();
    if (widget.guidance) {
      openExerciseGuide(context, e, widget.figure!);
    } else {
      Navigator.pop(context, e.name);
    }
  }

  Widget guideRow(
    ExerciseFamily family,
    ColorScheme colors,
    bool first,
    bool last,
  ) {
    final e = family.preferred;
    final title = exerciseRowTitle(family);
    const corner = Radius.circular(20);
    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.vertical(
        top: first ? corner : Radius.zero,
        bottom: last ? corner : Radius.zero,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => select(e),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        ExercisePicture(
                          e,
                          widget.planFigure,
                          size: compactControls ? 46 : 58,
                          cacheWidth: 200,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: GymDesign.title),
                              const SizedBox(height: 4),
                              exerciseDetail(
                                e,
                                widget.latest[e.name],
                                widget.options,
                                color: colors.onSurfaceVariant,
                                today: widget.logged.contains(e.name),
                                title: title,
                              ),
                            ],
                          ),
                        ),
                        if (family.members.length == 1)
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: colors.onSurfaceVariant,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (family.members.length > 1)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: VariantButton(family, () async {
                    final choice = await chooseVariant(
                      context,
                      family,
                      widget.planFigure,
                      latest: widget.latest,
                      today: widget.logged,
                      options: widget.options,
                    );
                    if (mounted && choice != null) select(choice);
                  }),
                ),
            ],
          ),
          if (!last)
            Divider(
              indent: 80,
              endIndent: 16,
              height: 1,
              thickness: .5,
              color: colors.outlineVariant,
            ),
        ],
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
    onSelected: (v) {
      FocusScope.of(context).unfocus();
      setState(() => change(v == '' ? null : v));
    },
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
        recent: widget.latest.keys,
      );
    }
    final rows = groupExercises(
      widget.choices.where(
        (e) =>
            matchesExercise(e, '', region, equipment) &&
            (category == null || guideCategory(e) == category),
      ),
      search: query,
      recent: widget.latest.keys,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.guidance ? '动作指导' : '中文动作库'),
        actions: [
          if (widget.guidance && compactControls)
            IconButton(
              tooltip: '器械图鉴',
              onPressed: openEquipment,
              icon: const Icon(Icons.photo_library_outlined),
            )
          else if (widget.guidance)
            TextButton.icon(
              onPressed: openEquipment,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('器械图鉴'),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: widget.guidance ? guidanceResults(rows) : results(rows),
          ),
        ),
      ),
    );
  }

  Widget results(List<ExerciseFamily> rows) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: TextField(
          autofocus: true,
          controller: search,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            suffixIcon: query.isEmpty
                ? null
                : IconButton(
                    tooltip: '清空搜索',
                    icon: const Icon(Icons.cancel_rounded),
                    onPressed: () => setState(() {
                      search.clear();
                      query = '';
                    }),
                  ),
            prefixIcon: const Icon(Icons.search),
            hintText: '动作、肌群或器械',
          ),
          onChanged: (v) => setState(() => query = v),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: 8,
            children: [
              filter(
                '部位',
                region,
                widget.choices.map((e) => e.region),
                (v) => region = v,
              ),
              filter(
                '器械',
                equipment,
                equipmentFilters(widget.choices),
                (v) => equipment = v,
              ),
            ],
          ),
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
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                itemBuilder: (context, i) => guideRow(
                  rows[i],
                  Theme.of(context).colorScheme,
                  i == 0,
                  i == rows.length - 1,
                ),
              ),
      ),
    ],
  );
}
