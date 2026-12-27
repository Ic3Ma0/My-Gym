import 'package:material_ui/material_ui.dart';

import 'design_system.dart';
import 'exercise_catalog.dart';
import 'figure_picker.dart';
import 'floor_theme.dart';
import 'pose_demo.dart';

/// Keep the draft local to the route. Only the explicit save action returns it.
class PlannedExercisePicker extends StatefulWidget {
  const PlannedExercisePicker({
    super.key,
    required this.choices,
    required this.planned,
    required this.logged,
    required this.figure,
  });
  final List<Exercise> choices;
  final Set<String> planned, logged;
  final DemoFigure figure;
  @override
  State<PlannedExercisePicker> createState() => _PlannedExercisePickerState();
}

class _PlannedExercisePickerState extends State<PlannedExercisePicker> {
  late final selected = {...widget.planned};
  final search = TextEditingController();
  String? region, equipment;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Widget filter(
    String label,
    String? value,
    Iterable<String> values,
    ValueChanged<String?> change,
  ) {
    final active = value != null;
    final color = active
        ? context.floorColors.tertiary
        : context.floorColors.onSurfaceVariant;
    return PopupMenuButton<String>(
      tooltip: '筛选$label',
      initialValue: value ?? '',
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (v) => setState(() => change(v.isEmpty ? null : v)),
      itemBuilder: (_) => [
        for (final v in ['', ...values.toSet()])
          PopupMenuItem(
            value: v,
            child: Row(
              children: [
                Expanded(child: Text(v.isEmpty ? '全部$label' : v)),
                if (v == (value ?? ''))
                  Icon(
                    Icons.check_rounded,
                    size: 19,
                    color: context.floorColors.tertiary,
                  ),
              ],
            ),
          ),
      ],
      child: Center(
        child: Container(
          decoration: ShapeDecoration(
            shape: const StadiumBorder(),
            color: active
                ? context.floorColors.surfaceContainerHigh
                : context.floorColors.surfaceContainer,
          ),
          padding: const EdgeInsets.fromLTRB(14, 8, 9, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value ?? '全部$label',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.expand_more_rounded, color: color, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget get searchField => TextField(
    controller: search,
    textInputAction: TextInputAction.search,
    onChanged: (_) => setState(() {}),
    decoration: InputDecoration(
      hintText: '搜索动作',
      hintStyle: TextStyle(color: context.floorColors.onSurfaceVariant),
      filled: true,
      fillColor: context.floorColors.surfaceContainer,
      contentPadding: const EdgeInsets.symmetric(vertical: 14),
      border: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
        borderSide: BorderSide.none,
      ),
      prefixIcon: Icon(
        Icons.search_rounded,
        size: 23,
        color: context.floorColors.onSurfaceVariant,
      ),
      suffixIcon: search.text.isEmpty
          ? null
          : IconButton(
              tooltip: '清空搜索',
              icon: Icon(
                Icons.cancel_rounded,
                color: context.floorColors.onSurfaceVariant,
                size: 20,
              ),
              onPressed: () => setState(search.clear),
            ),
    ),
  );

  Widget get filters => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        filter(
          '部位',
          region,
          widget.choices.map((e) => e.region),
          (v) => region = v,
        ),
        const SizedBox(width: 8),
        filter(
          '器械',
          equipment,
          widget.choices.expand((e) => e.equipmentSet),
          (v) => equipment = v,
        ),
      ],
    ),
  );

  Widget row(Exercise e) {
    final locked = widget.logged.contains(e.name);
    final chosen = locked || selected.contains(e.name);
    final asset = e.stableId == null
        ? null
        : exerciseThumbnail(e.name, widget.figure);
    final fallback = Icon(
      Icons.fitness_center_rounded,
      size: 24,
      color: context.floorColors.onSurfaceVariant,
    );
    void toggle() {
      FocusScope.of(context).unfocus();
      setState(() {
        if (!selected.remove(e.name)) selected.add(e.name);
      });
    }

    return Semantics(
      button: true,
      enabled: !locked,
      selected: chosen,
      hint: locked ? '已练动作不可移除' : null,
      child: Material(
        animationDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : GymDesign.response,
        color: chosen && !locked
            ? context.floorColors.surfaceContainerHigh
            : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: locked ? null : toggle,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 9, 12, 9),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: context.floorColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: asset == null
                      ? fallback
                      : ColorFiltered(
                          colorFilter: const ColorFilter.matrix([
                            1.45,
                            0,
                            0,
                            0,
                            22,
                            0,
                            1.45,
                            0,
                            0,
                            22,
                            0,
                            0,
                            1.45,
                            0,
                            22,
                            0,
                            0,
                            0,
                            1,
                            0,
                          ]),
                          child: Image.asset(
                            asset,
                            fit: BoxFit.contain,
                            excludeFromSemantics: true,
                            errorBuilder: (_, _, _) => fallback,
                          ),
                        ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.name, style: GymDesign.title),
                      const SizedBox(height: 3),
                      Text(
                        e.region == '未分类'
                            ? '历史动作'
                            : '${e.region} · ${e.equipment}',
                        style: GymDesign.caption.copyWith(
                          color: context.floorColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (locked)
                  Text(
                    '已练',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: context.floorColors.onSurfaceVariant,
                    ),
                  )
                else
                  Icon(
                    chosen
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 23,
                    color: chosen
                        ? context.floorColors.tertiary
                        : Theme.of(context).colorScheme.outline,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget get footer => ColoredBox(
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      '已选 ${selected.union(widget.logged).length} 项',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: context.floorColors.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: GymDesign.gap),
              Expanded(
                flex: 3,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 50),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: () => Navigator.pop(context, selected),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '保存安排',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final rows = widget.choices
        .where((e) => matchesExercise(e, search.text, region, equipment))
        .toList();
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final controls = Padding(
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 6),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: filters,
      ),
    );
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        backgroundColor: context.floorColors.surface,
        centerTitle: false,
        titleSpacing: 0,
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '安排动作',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
        ),
      ),
      bottomNavigationBar: footer,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
                  child: searchField,
                ),
                if (!keyboard) controls,
                Expanded(
                  child: CustomScrollView(
                    key: ValueKey((region, equipment, search.text)),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      if (keyboard) SliverToBoxAdapter(child: controls),
                      if (rows.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              '没有匹配的动作，试试其他关键词或筛选。',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: context.floorColors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(10, 0, 10, 24),
                          sliver: SliverList.separated(
                            itemCount: rows.length,
                            separatorBuilder: (_, _) => Divider(
                              height: 5,
                              thickness: .5,
                              indent: 78,
                              endIndent: 12,
                              color: context.floorColors.surfaceContainerHigh,
                            ),
                            itemBuilder: (_, i) => row(rows[i]),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
