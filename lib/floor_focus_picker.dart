import 'package:material_ui/material_ui.dart';

import 'workout.dart';

class FloorFocusPicker extends StatefulWidget {
  const FloorFocusPicker({
    super.key,
    required this.selected,
    this.previous = const {},
    this.allowClear = false,
    required this.counts,
    required this.onApply,
  });

  final bool allowClear;
  final Set<TrainingFocus> selected, previous;
  final Map<TrainingFocus, int> counts;
  final Future<void> Function(Set<TrainingFocus>) onApply;

  @override
  State<FloorFocusPicker> createState() => _FloorFocusPickerState();
}

class _FloorFocusPickerState extends State<FloorFocusPicker> {
  late final draft = {...widget.selected};
  bool saving = false, failed = false;

  Future<void> apply() async {
    if (saving || (draft.isEmpty && !widget.allowClear)) return;
    setState(() {
      saving = true;
      failed = false;
    });
    try {
      await widget.onApply(TrainingFocus.values.where(draft.contains).toSet());
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '选择训练部位',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: '关闭',
                icon: const Icon(Icons.close),
                onPressed: saving ? null : () => Navigator.pop(context),
              ),
            ],
          ),
          if (widget.previous.isNotEmpty &&
              (widget.selected.length != widget.previous.length ||
                  !widget.selected.containsAll(widget.previous)))
            TextButton.icon(
              onPressed: saving
                  ? null
                  : () => setState(() {
                      draft
                        ..clear()
                        ..addAll(widget.previous);
                    }),
              icon: const Icon(Icons.history),
              label: Text(
                '沿用上次 · ${widget.previous.map((f) => f.label).join('、')}',
              ),
            )
          else
            const Text('可组合训练，也可单练一个部位。'),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (_, constraints) {
              final columns =
                  constraints.maxWidth >=
                      280 * MediaQuery.textScalerOf(context).scale(1)
                  ? 4
                  : 2;
              final width =
                  (constraints.maxWidth - (columns - 1) * 8) / columns;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final f in TrainingFocus.values)
                    SizedBox(
                      width: width,
                      child: Semantics(
                        selected: draft.contains(f),
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 3,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            foregroundColor: draft.contains(f)
                                ? Theme.of(context).colorScheme.surface
                                : Theme.of(context).colorScheme.onSurface,
                            backgroundColor: draft.contains(f)
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context)
                                      .colorScheme
                                      .surfaceContainer,
                            side: BorderSide(
                              color: draft.contains(f)
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(context)
                                        .colorScheme
                                        .outlineVariant,
                            ),
                          ),
                          onPressed: saving
                              ? null
                              : () => setState(() {
                                  if (!draft.remove(f)) draft.add(f);
                                }),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(f.label),
                              Text(
                                '${widget.counts[f] ?? 0} 组',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          if (widget.allowClear)
            TextButton(
              onPressed: saving ? null : () => setState(draft.clear),
              child: const Text('清空'),
            ),
          if (failed) const Text('选择未能保存，请重试。'),
          FilledButton(
            onPressed: saving || (draft.isEmpty && !widget.allowClear)
                ? null
                : apply,
            child: Text(draft.isEmpty ? '应用选择' : '应用选择 · ${draft.length} 个部位'),
          ),
        ],
      ),
    ),
  );
}

class FloorFocusStrip extends StatelessWidget {
  const FloorFocusStrip({
    super.key,
    required this.selection,
    required this.onTap,
    required this.onFilter,
  });
  final Set<TrainingFocus> selection;
  final VoidCallback? onTap;
  final ValueChanged<Set<TrainingFocus>> onFilter;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: 7,
              children: [
                for (final focus in const [
                  TrainingFocus.chest,
                  TrainingFocus.back,
                  TrainingFocus.legs,
                  TrainingFocus.shoulders,
                  TrainingFocus.triceps,
                  TrainingFocus.biceps,
                  TrainingFocus.glutes,
                  TrainingFocus.core,
                ])
                  Semantics(
                    selected: selection.contains(focus),
                    child: TextButton(
                      style: TextButton.styleFrom(
                        backgroundColor: selection.contains(focus)
                            ? (c.brightness == Brightness.dark
                                  ? const Color(0xff404145)
                                  : const Color(0xff202124))
                            : c.surfaceContainerHigh,
                        foregroundColor: selection.contains(focus)
                            ? Colors.white
                            : c.onSurfaceVariant,
                        minimumSize: const Size(0, 40),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      onPressed: onTap == null
                          ? null
                          : () {
                              final next = {...selection};
                              if (!next.remove(focus)) next.add(focus);
                              onFilter(next);
                            },
                      child: Text(switch (focus) {
                        TrainingFocus.core => '腹部',
                        TrainingFocus.triceps ||
                        TrainingFocus.biceps => focus.label,
                        _ => '${focus.label}部',
                      }),
                    ),
                  ),
              ],
            ),
          ),
        ),
        IconButton(
          tooltip: '训练部位',
          onPressed: onTap,
          icon: const Icon(Icons.tune, size: 19),
        ),
      ],
    );
  }
}
