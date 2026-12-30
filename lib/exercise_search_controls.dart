part of 'exercise_library.dart';

const _categories = <GuideCategory?>[
  null,
  GuideCategory.chest,
  GuideCategory.back,
  GuideCategory.legs,
  GuideCategory.shoulders,
  GuideCategory.glutes,
  GuideCategory.biceps,
  GuideCategory.triceps,
  GuideCategory.abs,
  GuideCategory.forearms,
  GuideCategory.neck,
  GuideCategory.cardio,
];

String _label(GuideCategory? part) => switch (part) {
  null => '全部',
  GuideCategory.abs => '核心',
  GuideCategory.chest ||
  GuideCategory.back ||
  GuideCategory.shoulders ||
  GuideCategory.glutes ||
  GuideCategory.legs => '${part.label}部',
  _ => part.label,
};

class _SearchDock extends StatelessWidget {
  const _SearchDock({
    required this.controller,
    required this.focus,
    required this.atlas,
    required this.part,
    required this.gear,
    required this.history,
    required this.plan,
    required this.onTerm,
    required this.onPurge,
    required this.onSubmitted,
    required this.onChanged,
    required this.onAtlas,
    required this.onFilters,
  });
  final TextEditingController controller;
  final FocusNode focus;
  final bool atlas;
  final GuideCategory? part;
  final String? gear;
  final List<String> history;
  final ExercisePlanDraft? plan;
  final ValueChanged<String> onTerm;
  final VoidCallback onPurge, onChanged, onAtlas, onFilters;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final c = context.floorColors;
    final tint = c.brightness == Brightness.dark
        ? c.surfaceContainerHigh
        : c.surface;
    final small =
        MediaQuery.sizeOf(context).width < 365 ||
        MediaQuery.textScalerOf(context).scale(14) > 18;
    final typed = controller.text.isNotEmpty;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(15),
    );
    Widget action(String title, Widget child, VoidCallback tap, bool active) {
      return Tooltip(
        message: title,
        excludeFromSemantics: true,
        child: Semantics(
          button: true,
          selected: active,
          label: title,
          excludeSemantics: true,
          onTap: tap,
          child: Material(
            shape: shape,
            color: active ? c.selectedFill : tint,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: tap,
              child: Container(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                alignment: Alignment.center,
                child: child,
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surfaceContainerLow,
        border: Border(top: BorderSide(color: c.outlineVariant, width: .5)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: small ? 10 : 14,
            vertical: 9,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (history.isNotEmpty)
                SizedBox(
                  height: 46,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      Icon(
                        Icons.history_rounded,
                        size: 19,
                        color: c.onSurfaceVariant,
                      ),
                      for (final term in history)
                        TextButton(
                          onPressed: () => onTerm(term),
                          child: Text(term),
                        ),
                      TextButton(
                        onPressed: onPurge,
                        child: Text('清除', style: TextStyle(color: c.tertiary)),
                      ),
                    ],
                  ),
                ),
              Row(
                spacing: small ? 6 : 8,
                children: [
                  Expanded(
                    child: Material(
                      shape: focus.hasFocus
                          ? shape.copyWith(
                              side: BorderSide(
                                color: context.accentGold,
                                width: 1.4,
                              ),
                            )
                          : shape,
                      color: tint,
                      clipBehavior: Clip.antiAlias,
                      child: Row(
                        children: [
                          const SizedBox(width: 10),
                          if (!typed && !small) ...[
                            Icon(
                              Icons.search_rounded,
                              size: 21,
                              color: c.onSurfaceVariant,
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            // Keep the editable element when the leading icon gives way to actions.
                            key: const ValueKey('search-input'),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 48),
                              child: Center(
                                child: TextField(
                                  controller: controller,
                                  focusNode: focus,
                                  maxLines: 1,
                                  textInputAction: TextInputAction.search,
                                  onChanged: (_) => onChanged(),
                                  onSubmitted: (_) => onSubmitted?.call(),
                                  style: const TextStyle(fontSize: 16),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    filled: false,
                                    contentPadding: EdgeInsets.zero,
                                    border: InputBorder.none,
                                    hintText: small
                                        ? '搜索动作'
                                        : part == null
                                        ? '搜动作或器械'
                                        : '搜${_label(part)}动作',
                                    hintMaxLines: 1,
                                    hintStyle: TextStyle(
                                      color: c.onSurfaceVariant,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (typed) ...[
                            IconButton(
                              tooltip: '清空搜索',
                              onPressed: () {
                                controller.clear();
                                focus.requestFocus();
                                onChanged();
                              },
                              icon: Icon(
                                Icons.cancel_rounded,
                                size: 19,
                                color: c.onSurfaceVariant,
                              ),
                            ),
                            if (!small)
                              IconButton(
                                tooltip: plan != null ? '切换第一项选择' : '打开第一项',
                                onPressed: onSubmitted,
                                icon: CircleAvatar(
                                  radius: 16,
                                  backgroundColor: c.onSurface,
                                  child: Icon(
                                    Icons.arrow_upward_rounded,
                                    size: 19,
                                    color: c.surface,
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  action(
                    atlas ? '收起肌群图' : '展开肌群图',
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: small ? 0 : 10),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.accessibility_new_rounded,
                            size: 21,
                            color: c.tertiary,
                          ),
                          if (!small) ...[
                            const SizedBox(width: 5),
                            Text(
                              '肌群',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: atlas ? c.tertiary : c.onSurface,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    onAtlas,
                    atlas,
                  ),
                  action(
                    '筛选器械',
                    Icon(
                      Icons.tune_rounded,
                      size: 21,
                      color: gear == null ? c.onSurface : c.tertiary,
                    ),
                    onFilters,
                    gear != null,
                  ),
                ],
              ),
              if (plan != null && MediaQuery.viewInsetsOf(context).bottom == 0)
                PlanFooter(plan!),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchFilters extends StatefulWidget {
  const _SearchFilters({
    required this.initialPart,
    required this.initialGear,
    required this.choices,
    required this.count,
  });
  final GuideCategory? initialPart;
  final String? initialGear;
  final List<Exercise> choices;
  final int Function(GuideCategory?, String?) count;
  @override
  State<_SearchFilters> createState() => _SearchFiltersState();
}

class _SearchFiltersState extends State<_SearchFilters> {
  late GuideCategory? part = widget.initialPart;
  late String? gear = widget.initialGear;
  late final gearChoices = equipmentFilters(widget.choices);

  Widget option(String title, bool active, VoidCallback onPressed) {
    final c = context.floorColors;
    return Semantics(
      selected: active,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          minimumSize: const Size(46, 38),
          backgroundColor: active ? c.onSurface : c.surface,
          foregroundColor: active ? c.surface : c.onSurfaceVariant,
        ),
        child: Text(title),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.count(part, gear);
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 600,
          maxHeight: MediaQuery.sizeOf(context).height * .88,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(child: Text('筛选动作', style: GymDesign.heading)),
                  IconButton(
                    tooltip: '关闭筛选',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  children: [
                    const Text('训练部位', style: GymDesign.title),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 7,
                      children: [
                        for (final p in _categories)
                          option(
                            _label(p),
                            part == p,
                            () => setState(() => part = part == p ? null : p),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Text('使用器械', style: GymDesign.title),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 7,
                      children: [
                        option(
                          '全部器械',
                          gear == null,
                          () => setState(() => gear = null),
                        ),
                        for (final g in gearChoices)
                          option(
                            g,
                            gear == g,
                            () => setState(() => gear = gear == g ? null : g),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                spacing: 12,
                children: [
                  OutlinedButton(
                    onPressed: () => setState(() {
                      part = null;
                      gear = null;
                    }),
                    child: const Text('重置'),
                  ),
                  Expanded(
                    child: FilledButton(
                      onPressed: count == 0
                          ? null
                          : () => Navigator.pop(context, (part, gear)),
                      child: Text('查看 $count 项'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
