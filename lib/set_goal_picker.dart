import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class SetGoalPicker extends StatefulWidget {
  const SetGoalPicker({
    super.key,
    required this.goal,
    required this.completed,
    required this.onChanged,
    required this.summary,
  });
  final Widget Function(int) summary;
  final int goal, completed;
  final ValueChanged<int>? onChanged;
  @override
  State<SetGoalPicker> createState() => _SetGoalPickerState();
}

class _SetGoalPickerState extends State<SetGoalPicker> {
  double? origin;
  int? preview;
  int get minimum => math.max(1, widget.completed);
  int get base => math.max(minimum, widget.goal);

  @override
  void didUpdateWidget(SetGoalPicker old) {
    super.didUpdateWidget(old);
    if (old.goal != widget.goal ||
        old.completed != widget.completed ||
        widget.onChanged == null) {
      origin = null;
      preview = null;
    }
  }

  void finish(bool commit) {
    final target = preview;
    origin = null;
    setState(() => preview = null);
    if (commit && target != null && target != base) {
      widget.onChanged?.call(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onChanged != null;
    return Semantics(
      hint: '左滑减组，右滑加组，只调整待练组',
      onIncrease: enabled && base < 12
          ? () => widget.onChanged?.call(base + 1)
          : null,
      onDecrease: enabled && base > minimum
          ? () => widget.onChanged?.call(base - 1)
          : null,
      child: Listener(
        onPointerCancel: (_) => finish(false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          dragStartBehavior: DragStartBehavior.down,
          onHorizontalDragStart: enabled
              ? (d) => origin = d.globalPosition.dx
              : null,
          onHorizontalDragUpdate: enabled
              ? (d) {
                  if (origin == null) return;
                  final steps = ((d.globalPosition.dx - origin!) / 40).round();
                  final target = (base + steps)
                      .clamp(minimum, math.max(base, 12))
                      .toInt();
                  if (target == (preview ?? base)) return;
                  HapticFeedback.selectionClick();
                  setState(() => preview = target);
                }
              : null,
          onHorizontalDragEnd: enabled ? (_) => finish(true) : null,
          onHorizontalDragCancel: enabled ? () => finish(false) : null,
          child: SizedBox(
            height: 56,
            child: Center(child: widget.summary(preview ?? widget.goal)),
          ),
        ),
      ),
    );
  }
}
