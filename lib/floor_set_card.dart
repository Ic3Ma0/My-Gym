import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'floor_exercise_progress.dart';
import 'floor_theme.dart';
import 'floor_swipe_row.dart';

class _VerticalSort extends ReorderableDragStartListener {
  const _VerticalSort({
    required super.index,
    required super.enabled,
    required super.child,
  });
  @override
  MultiDragGestureRecognizer createRecognizer() =>
      VerticalMultiDragGestureRecognizer();
}

class FloorSetCard extends StatelessWidget {
  const FloorSetCard({
    super.key,
    required this.name,
    required this.asset,
    required this.done,
    required this.pending,
    required this.current,
    required this.expanded,
    required this.toggle,
    required this.select,
    required this.remove,
    required this.add,
    required this.supplement,
    required this.child,
    this.sortIndex,
  });

  final String name;
  final int? sortIndex;
  final String? asset;
  final int done, pending;
  final bool current, expanded;
  final VoidCallback toggle, select, supplement;
  final VoidCallback? remove, add;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.floorColors;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final compact = MediaQuery.sizeOf(context).width <= 350;
    final empty = done == 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: current ? c.surfaceContainerHigh : c.surfaceContainer,
        border: Border.all(
          color: current ? c.tertiary : c.outlineVariant,
          width: current ? 1 : .7,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          FloorSwipeHeader(
            remove: remove,
            child: Padding(
              padding: EdgeInsets.only(left: compact ? 4 : 9, right: 3),
              child: Row(
                children: [
                  // The add button, gaps and expanded set rows stay available for scrolling.
                  Expanded(
                    child: _VerticalSort(
                      index: sortIndex ?? 0,
                      enabled: sortIndex != null,
                      child: Row(
                        children: [
                          if (current)
                            Container(
                              key: ValueKey('当前动作-$name'),
                              width: 3,
                              height: 20,
                              color: c.tertiary,
                            ),
                          Tooltip(
                            message: '训练$name',
                            child: InkWell(
                              onTap: select,
                              onLongPress: empty ? null : remove,
                              borderRadius: BorderRadius.circular(10),
                              child: SizedBox.square(
                                dimension: 48,
                                child: Container(
                                  margin: EdgeInsets.all(compact ? 6 : 3),
                                  decoration:
                                      asset != null &&
                                          c.brightness == Brightness.dark
                                      ? BoxDecoration(
                                          color: const Color(0xffeeeeed),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        )
                                      : null,
                                  child: asset == null
                                      ? const Icon(Icons.fitness_center)
                                      : Image.asset(
                                          asset!,
                                          fit: BoxFit.contain,
                                          excludeFromSemantics: true,
                                        ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Semantics(
                              button: true,
                              expanded: empty ? null : expanded,
                              label: '$name，今日已练 $done 组，待练 $pending 组',
                              excludeSemantics: true,
                              onTap: empty ? select : toggle,
                              onLongPress: empty ? null : remove,
                              child: InkWell(
                                onTap: empty ? select : toggle,
                                onLongPress: empty ? null : remove,
                                borderRadius: BorderRadius.circular(12),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: compact ? 70 : 76,
                                  ),
                                  child: Row(
                                    spacing: compact ? 4 : 8,
                                    children: [
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            left: 4,
                                          ),
                                          child: Text(
                                            name,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: compact ? 14 : 16,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                      ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxWidth: compact ? 46 : 66,
                                        ),
                                        child: FloorSetBars(
                                          done: done,
                                          pending: pending,
                                        ),
                                      ),
                                      ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxWidth: compact ? 48 : 60,
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            '$done 组',
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (!empty)
                                        AnimatedRotation(
                                          duration: duration,
                                          turns: expanded ? .5 : 0,
                                          curve: Curves.easeOutCubic,
                                          child: Icon(
                                            Icons.keyboard_arrow_down_rounded,
                                            size: 19,
                                            color: c.onSurfaceVariant,
                                          ),
                                        ),
                                      const SizedBox.shrink(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 22,
                    child: VerticalDivider(
                      width: 1,
                      color: c.outlineVariant,
                      thickness: .7,
                    ),
                  ),
                  IconButton(
                    style: IconButton.styleFrom(
                      minimumSize: const Size.square(48),
                    ),
                    tooltip: empty ? '补记一组' : '再来一组',
                    onPressed: add,
                    onLongPress: empty ? null : supplement,
                    color: c.tertiary,
                    icon: const Icon(Icons.add_rounded, size: 24),
                  ),
                ],
              ),
            ),
          ),
          TweenAnimationBuilder<double>(
            tween: Tween(end: expanded ? 1 : 0),
            duration: duration,
            curve: Curves.easeInOutCubic,
            builder: (_, value, content) => ClipRect(
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: value,
                child: IgnorePointer(
                  ignoring: !expanded,
                  child: Offstage(offstage: value == 0, child: content),
                ),
              ),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 5 : 10,
                0,
                compact ? 5 : 10,
                12,
              ),
              child: Column(
                children: [
                  Divider(height: 1, thickness: .6, color: c.outlineVariant),
                  child,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
