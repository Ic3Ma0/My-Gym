import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart' show brandFont;
import 'floor_focus_icon.dart';
import 'floor_header_type.dart';
import 'workout.dart';

class FloorFocusPicker extends StatefulWidget {
  const FloorFocusPicker({
    super.key,
    required this.selected,
    this.previous = const {},
    required this.counts,
    required this.onApply,
  });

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
    if (saving || draft.isEmpty) return;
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
          Material(
            color: Theme.of(context).colorScheme.surfaceContainer,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(17),
              side: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
                width: .6,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 7),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final scaler = MediaQuery.textScalerOf(context);
                  final minWidth = (scaler.scale(14) * 3 + 16).clamp(
                    60.0,
                    double.infinity,
                  );
                  final columns = constraints.maxWidth >= minWidth * 4
                      ? 4
                      : constraints.maxWidth >= minWidth * 2
                      ? 2
                      : 1;
                  return Wrap(
                    runSpacing: 6,
                    children: [
                      for (final focus in FloorFocusStrip.order)
                        SizedBox(
                          width: constraints.maxWidth / columns,
                          child: _FocusButton(
                            focus: focus,
                            active: draft.contains(focus),
                            count: widget.counts[focus] ?? 0,
                            onPressed: saving
                                ? null
                                : () => setState(() {
                                    if (!draft.remove(focus)) draft.add(focus);
                                  }),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (failed) const Text('选择未能保存，请重试。'),
          LayoutBuilder(builder: _actions),
        ],
      ),
    ),
  );

  Widget _actions(BuildContext context, BoxConstraints box) {
    final colors = Theme.of(context).colorScheme;
    final light = colors.brightness == Brightness.light;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          if (draft.isNotEmpty)
            SizedBox(
              width: box.maxWidth * .27,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: colors.surface,
                  foregroundColor: colors.onSurface,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: saving ? null : () => setState(draft.clear),
                child: const Text('清空'),
              ),
            ),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                backgroundColor: light
                    ? const Color(0xff202328)
                    : const Color(0xff45474c),
                foregroundColor: Colors.white,
                disabledBackgroundColor: light
                    ? const Color(0xff595f69)
                    : const Color(0xff333538),
                disabledForegroundColor: light
                    ? const Color(0xfff1f2f5)
                    : const Color(0xff989aa1),
              ),
              onPressed: saving || draft.isEmpty ? null : apply,
              child: Text(
                draft.isEmpty ? '应用选择' : '应用选择（${draft.length}）',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }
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

  static const order = [
    TrainingFocus.chest,
    TrainingFocus.back,
    TrainingFocus.legs,
    TrainingFocus.shoulders,
    TrainingFocus.triceps,
    TrainingFocus.biceps,
    TrainingFocus.glutes,
    TrainingFocus.core,
  ];

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final labelSize = MediaQuery.textScalerOf(context).scale(14);

    return Material(
      color: c.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: c.outlineVariant, width: .6),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (_, box) {
                final width = (box.maxWidth / 5).clamp(48.0, 84.0);
                final item = width < labelSize * 2 + 12
                    ? labelSize * 2 + 12
                    : width;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      for (final focus in order)
                        SizedBox(
                          width: item,
                          child: _FocusButton(
                            focus: focus,
                            active: selection.contains(focus),
                            onPressed: onTap == null
                                ? null
                                : () {
                                    final next = {...selection};
                                    if (!next.remove(focus)) next.add(focus);
                                    onFilter(next);
                                  },
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          SizedBox(
            height: 42,
            child: VerticalDivider(
              width: 1,
              thickness: .7,
              color: c.outlineVariant,
            ),
          ),
          IconButton(
            tooltip: '训练部位',
            onPressed: onTap,
            icon: CustomPaint(
              size: const Size.square(20),
              painter: _Sliders(onTap == null ? c.outline : c.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}

class _FocusButton extends StatelessWidget {
  const _FocusButton({
    required this.focus,
    required this.active,
    required this.onPressed,
    this.count,
  });
  final TrainingFocus focus;
  final bool active;
  final VoidCallback? onPressed;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    // Only the page strip uses the overview palette. The sheet shows counts.
    final strip = count == null;
    final label = switch (focus) {
      TrainingFocus.core => '腹部',
      TrainingFocus.triceps || TrainingFocus.biceps => focus.label,
      _ => '${focus.label}部',
    };
    final ink = active && !strip ? const Color(0xff38220d) : c.onSurface;
    final fill = strip ? c.selectedFill : const Color(0xfffff5df);
    final edge = strip ? focusBorder : const Color(0xffd5a32b);
    return MergeSemantics(
      child: Semantics(
        selected: active,
        child: TextButton(
          style: TextButton.styleFrom(
            animationDuration: reduce
                ? Duration.zero
                : const Duration(milliseconds: 120),
            foregroundColor: ink,
            padding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(11),
            ),
          ),
          onPressed: onPressed,
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 5),
            decoration: BoxDecoration(
              color: active ? fill : null,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: active ? edge : Colors.transparent,
                width: .8,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 2,
              children: [
                CustomPaint(
                  painter: FloorFocusIcon(focus, ink, active),
                  size: const Size(36, 28.8),
                ),
                if (strip)
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: brandFont,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      height: 1.25,
                      color: ink,
                      fontFamilyFallback: const ['PingFang SC', 'sans-serif'],
                    ),
                  )
                else
                  FloorHeaderText(label, 14, color: ink),
                if (count case final sets?)
                  Text(
                    '$sets 组',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.25,
                      fontWeight: FontWeight.w400,
                      color: active
                          ? const Color(0xff755523)
                          : c.onSurfaceVariant,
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

class _Sliders extends CustomPainter {
  const _Sliders(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.5;
    for (final (i, x) in const [14.0, 6.5, 10.0].indexed) {
      final y = 4.0 + i * 6;
      canvas.drawLine(Offset(2, y), Offset(x - 1.7, y), pen);
      canvas.drawCircle(Offset(x, y), 1.7, pen);
      canvas.drawLine(Offset(x + 1.7, y), Offset(18, y), pen);
    }
  }

  @override
  bool shouldRepaint(_Sliders old) => color != old.color;
}
