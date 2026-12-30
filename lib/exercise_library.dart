import 'package:material_ui/material_ui.dart';

import 'design_system.dart';
import 'equipment_guide.dart';
import 'exercise_atlas.dart';
import 'exercise_catalog.dart';
import 'exercise_guide.dart';
import 'exercise_variants.dart';
import 'figure_picker.dart';
import 'floor_header_type.dart';
import 'floor_theme.dart';
import 'planned_exercise_picker.dart';
import 'training_log.dart';
import 'workout.dart';

part 'exercise_gallery.dart';
part 'exercise_search_controls.dart';

/// Shared by Floor, the training sheet, guides and arrangement drafts. No queries are written to disk.
class ExerciseSearchSession {
  bool threeColumns = false;
  final _terms = <String>[];

  void _remember(String query) {
    final text = query.trim();
    if (text.isEmpty) return;
    _terms.removeWhere((term) => term.toLowerCase() == text.toLowerCase());
    _terms.insert(0, text);
    if (_terms.length > 6) _terms.removeLast();
  }
}

class ExerciseLibrary extends StatefulWidget {
  const ExerciseLibrary({
    super.key,
    required this.choices,
    this.planned,
    this.planFigure = DemoFigure.male,
    this.logged = const {},
    this.latest = const {},
    this.options = const GymOptions(),
    this.session,
    this.inTraining = false,
  }) : figure = null;
  final DemoFigure planFigure;
  final Set<String>? planned;
  final Set<String> logged;
  final Map<String, TrainingSet> latest;
  final GymOptions options;
  final ExerciseSearchSession? session;
  final bool inTraining;

  const ExerciseLibrary.guides({
    super.key,
    required DemoFigure this.figure,
    this.session,
  }) : choices = catalog,
       planned = null,
       planFigure = figure,
       logged = const {},
       options = const GymOptions(),
       latest = const {},
       inTraining = false;

  factory ExerciseLibrary.training({
    required DemoFigure figure,
    required GymOptions options,
    required Map<String, TrainingSet> latest,
    required Set<String> logged,
    required Set<String> excluded,
    required ExerciseSearchSession session,
    bool inTraining = false,
  }) => ExerciseLibrary(
    choices: options
        .choices(latest.keys)
        .where(
          (e) =>
              !excluded.contains(e.name) &&
              !requiredEquipment(e).any(excluded.contains),
        )
        .toList(),
    planFigure: figure,
    latest: latest,
    logged: logged,
    options: options,
    session: session,
    inTraining: inTraining,
  );
  final DemoFigure? figure;
  bool get guidance => figure != null;
  final List<Exercise> choices;
  @override
  State<ExerciseLibrary> createState() => _ExerciseLibraryState();
}

class _ExerciseLibraryState extends State<ExerciseLibrary> {
  final search = TextEditingController();
  final focus = FocusNode();
  final scroll = ScrollController();
  final categories = ScrollController();
  final categoryKeys = {for (final c in _categories) c: GlobalKey()};
  late final session = widget.session ?? ExerciseSearchSession();
  late final draft = widget.planned == null
      ? null
      : ExercisePlanDraft(widget.planned!, widget.logged, () {
          session._remember(query);
          setState(() {});
        });
  GuideCategory? category;
  String? equipment;
  bool atlas = false;
  bool expanded = false;
  double? dragHeight;
  String get query => search.text.trim();

  @override
  void initState() {
    super.initState();
    focus.addListener(_focusChanged);
  }

  void _focusChanged() {
    if (!mounted) return;
    setState(() {
      if (focus.hasFocus) {
        expanded = true;
        atlas = false;
      }
    });
  }

  @override
  void dispose() {
    categories.dispose();
    scroll.dispose();
    focus.dispose();
    search.dispose();
    super.dispose();
  }

  List<ExerciseFamily> _rows(GuideCategory? part, String? gear) =>
      groupExercises(
        widget.choices.where(
          (e) =>
              (part == null || guideCategory(e) == part) &&
              (gear == null || exerciseFilters(e).contains(gear)),
        ),
        search: query,
        recent: widget.latest.keys,
        recentFirst: true,
        includeVariants: true,
      );

  void _update({bool reveal = false}) {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {});
    if (!reveal) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final child = categoryKeys[category]?.currentContext;
      if (child != null) {
        Scrollable.ensureVisible(
          child,
          alignment: .5,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : GymDesign.response,
        );
      }
    });
  }

  void _changeCategory(GuideCategory? value) {
    focus.unfocus();
    category = value == category ? null : value;
    _update(reveal: true);
  }

  void _toggleAtlas() {
    focus.unfocus();
    // If the illustration has scrolled out of view, bring it back first.
    atlas = !atlas || scroll.hasClients && scroll.offset > 190;
    if (atlas) expanded = true;
    _update();
  }

  void _reset({bool clearText = false}) {
    focus.unfocus();
    category = null;
    equipment = null;
    if (clearText) search.clear();
    _update(reveal: true);
  }

  Future<void> _filters() async {
    focus.unfocus();
    final result = await showModalBottomSheet<(GuideCategory?, String?)>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: context.floorColors.surfaceContainerLow,
      sheetAnimationStyle: GymDesign.sheetMotion(context),
      builder: (_) => _SearchFilters(
        initialPart: category,
        initialGear: equipment,
        choices: widget.choices,
        count: (part, gear) => _rows(part, gear).length,
      ),
    );
    if (mounted && result != null) {
      category = result.$1;
      equipment = result.$2;
      _update(reveal: true);
    }
  }

  void _select(Exercise e) {
    focus.unfocus();
    if (draft case final plan?) {
      plan.toggle(e.name);
      return;
    }
    session._remember(query);
    if (widget.guidance) {
      openExerciseGuide(context, e, widget.figure!);
    } else {
      Navigator.pop(context, e.name);
    }
  }

  Future<void> _variants(ExerciseFamily family) async {
    final choice = await chooseVariant(
      context,
      family,
      widget.planFigure,
      latest: widget.latest,
      plan: draft,
      today: widget.logged,
      options: widget.options,
    );
    if (mounted && choice != null) _select(choice);
  }

  Widget _header() {
    final scheme = context.floorColors;
    final three = session.threeColumns;
    final back = widget.guidance || draft != null;
    final small =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(16) > 20;
    void equipmentGuide() {
      focus.unfocus();
      Navigator.push<void>(
        context,
        MaterialPageRoute(builder: (_) => const EquipmentGuide()),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(back ? 0 : 16, 2, 10, 2),
      child: Row(
        children: [
          if (back) const BackButton(),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  draft != null
                      ? '安排动作'
                      : widget.guidance
                      ? '动作指导'
                      : '动作图鉴',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 23,
                  ),
                ),
              ),
            ),
          ),
          if (widget.guidance)
            if (small)
              IconButton(
                tooltip: '器械图鉴',
                onPressed: equipmentGuide,
                icon: const Icon(Icons.photo_library_outlined),
              )
            else
              TextButton(onPressed: equipmentGuide, child: const Text('器械图鉴')),
          IconButton(
            tooltip: three ? '切成两列' : '切成三列',
            icon: CircleAvatar(
              radius: 18,
              backgroundColor: scheme.surfaceContainerLow,
              child: Icon(
                three ? Icons.grid_view_rounded : Icons.apps_rounded,
                color: scheme.onSurface,
                size: 21,
              ),
            ),
            onPressed: () {
              focus.unfocus();
              session.threeColumns = !three;
              _update();
            },
          ),
          if (!back)
            IconButton(
              tooltip: '关闭',
              icon: CircleAvatar(
                radius: 18,
                backgroundColor: scheme.surfaceContainerLow,
                child: Icon(
                  Icons.close_rounded,
                  color: scheme.onSurfaceVariant,
                  size: 20,
                ),
              ),
              onPressed: () => Navigator.maybePop(context),
            ),
        ],
      ),
    );
  }

  Widget _strip() {
    final c = context.floorColors;
    return SizedBox(
      height: (MediaQuery.textScalerOf(context).scale(14) + 33).clamp(
        48.0,
        72.0,
      ),
      child: SingleChildScrollView(
        controller: categories,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            for (final part in _categories)
              Semantics(
                key: categoryKeys[part],
                button: true,
                selected: part == category,
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => _changeCategory(part),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Center(
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: part == category
                              ? c.onSurface
                              : c.surfaceContainerHigh,
                          shape: const StadiumBorder(),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 15,
                            vertical: 8,
                          ),
                          child: Text(
                            _label(part),
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.25,
                              color: part == category
                                  ? c.surface
                                  : c.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final c = context.floorColors;
    final rows = _rows(category, equipment);
    final showInfo = query.isNotEmpty || equipment != null;
    final history = focus.hasFocus && search.text.isEmpty
        ? session._terms
        : const <String>[];
    return LayoutBuilder(
      builder: (context, size) {
        final compact = size.maxHeight < 370;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!compact) _header(),
            if (size.maxHeight >= 255) _strip(),
            if (showInfo && rows.isNotEmpty && size.maxHeight > 285)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 2,
                ),
                child: Row(
                  children: [
                    if (equipment != null)
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: () {
                              equipment = null;
                              _update();
                            },
                            child: Text(
                              '$equipment ×',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    if (equipment == null ||
                        MediaQuery.textScalerOf(context).scale(14) <= 18)
                      Text(
                        '${rows.length} 项匹配',
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    if (equipment == null)
                      const Spacer()
                    else
                      const SizedBox(width: 6),
                    if (category != null || equipment != null)
                      TextButton(onPressed: _reset, child: const Text('清空筛选')),
                  ],
                ),
              ),
            Expanded(
              child: CustomScrollView(
                controller: scroll,
                // A three-column screen fits about twice as many items. Keep
                // those thumbnails ready before switching from two columns.
                scrollCacheExtent: session.threeColumns
                    ? null
                    : const ScrollCacheExtent.viewport(1.4),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  if (atlas)
                    SliverToBoxAdapter(
                      child: _BodyPicker(
                        figure: widget.planFigure,
                        selected: category,
                        count: rows.length,
                        onSelected: _changeCategory,
                        close: _toggleAtlas,
                      ),
                    ),
                  if (rows.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.search_off_rounded,
                                color: c.onSurfaceVariant,
                                size: 32,
                              ),
                              const SizedBox(height: 10),
                              const Text('没有匹配的动作'),
                              if (category != null || equipment != null)
                                TextButton(
                                  onPressed: () => _reset(
                                    clearText: _rows(null, null).isEmpty,
                                  ),
                                  child: const Text('清空筛选'),
                                ),
                              if (query.isNotEmpty)
                                TextButton(
                                  onPressed: () {
                                    search.clear();
                                    _update();
                                  },
                                  child: const Text('清空关键词'),
                                ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    _gallery(context, rows),
                ],
              ),
            ),
            _SearchDock(
              controller: search,
              focus: focus,
              atlas: atlas,
              part: category,
              gear: equipment,
              history: history,
              plan: draft,
              onTerm: (term) {
                focus.unfocus();
                search.value = TextEditingValue(
                  text: term,
                  selection: TextSelection.collapsed(offset: term.length),
                );
                _update();
              },
              onPurge: () => setState(session._terms.clear),
              onSubmitted: rows.isEmpty
                  ? null
                  : () => _select(rows.first.preferred),
              onChanged: _update,
              onAtlas: _toggleAtlas,
              onFilters: _filters,
            ),
          ],
        );
      },
    );
  }

  Widget _gallery(BuildContext context, List<ExerciseFamily> rows) =>
      _ExerciseGallery(
        rows: rows,
        three: session.threeColumns,
        figure: widget.planFigure,
        options: widget.options,
        latest: widget.latest,
        query: query,
        plan: draft,
        onSelect: _select,
        onVariants: _variants,
      );

  @override
  Widget build(BuildContext context) {
    if (widget.inTraining) {
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: LayoutBuilder(
          builder: (context, bounds) {
            final max = bounds.maxHeight;
            final half = (max - 182).clamp(max * .68, max);
            final height =
                dragHeight?.clamp(0.0, max) ?? (expanded ? max : half);
            void snap(bool full) {
              if (!full) focus.unfocus();
              setState(() {
                dragHeight = null;
                expanded = full;
                if (!full) atlas = false;
              });
            }

            final short = height < max - 2;
            return AnimatedContainer(
              duration:
                  dragHeight != null || MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : GymDesign.response,
              height: height,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: context.floorColors.surface,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(short ? 26 : 0),
                ),
              ),
              child: Material(
                color: Colors.transparent,
                child: SafeArea(
                  top: false,
                  child: Column(
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onVerticalDragUpdate: (d) => setState(() {
                          dragHeight = ((dragHeight ?? height) - d.delta.dy)
                              .clamp(max * .5, max);
                        }),
                        onVerticalDragEnd: (d) {
                          final v = d.primaryVelocity ?? 0;
                          final y = dragHeight ?? height;
                          if (y < half - 48 || v > 850 && !expanded) {
                            Navigator.maybePop(context);
                            return;
                          }
                          snap(v.abs() > 460 ? v < 0 : y > (half + max) / 2);
                        },
                        onVerticalDragCancel: () => snap(expanded),
                        onTap: () => snap(!expanded),
                        child: Semantics(
                          button: true,
                          label: expanded ? '缩到半屏' : '展开图鉴',
                          child: SizedBox(
                            height: 25,
                            width: double.infinity,
                            child: Center(
                              child: Container(
                                height: 4.5,
                                width: 38,
                                decoration: BoxDecoration(
                                  color: context.floorColors.outlineVariant,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(child: _body(context)),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: _body(context),
          ),
        ),
      ),
    );
  }
}
