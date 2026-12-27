import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:material_ui/material_ui.dart';

import '../brand_theme.dart';
import '../floor_theme.dart';

/// Values stay in training units (kg even when the formatted label is in lb).
class BenchWheel extends StatefulWidget {
  const BenchWheel({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    this.max = double.infinity,
    this.step = 1,
    required this.format,
    required this.onChanged,
    this.onCenter,
    this.paired = false,
    this.compactControl,
  });
  final bool paired;
  final Widget? compactControl;
  final String label;
  final double value, min, max, step;
  final String Function(double) format;
  final ValueChanged<double>? onChanged;
  final VoidCallback? onCenter;
  @override
  State<BenchWheel> createState() => _BenchWheelState();
}

class _BenchWheelState extends State<BenchWheel>
    with SingleTickerProviderStateMixin {
  late final snap = AnimationController.unbounded(vsync: this);
  double? origin;
  int selected = 0;
  bool pressed = false;
  @override
  void dispose() {
    snap.dispose();
    super.dispose();
  }

  double? option(int index) {
    final n = (origin ?? widget.value) + index * widget.step;
    if (n > widget.max || !n.isFinite) return null;
    if (n < widget.min) return n + widget.step > widget.min ? widget.min : null;
    return n;
  }

  void pick(double? v) {
    if (v != null && v != widget.value) widget.onChanged?.call(v);
  }

  void drag(double delta) {
    origin ??= widget.value;
    final min = ((widget.min - origin!) / widget.step).floor();
    final max = widget.max.isFinite
        ? ((widget.max - origin!) / widget.step).floor()
        : double.infinity;
    final raw = (selected + snap.value + delta).clamp(min, max).toDouble();
    final index = raw.round();
    if (index != selected) {
      selected = index;
      pick(option(index));
    }
    snap.value = raw - selected;
  }

  void release() {
    origin = null;
    selected = 0;
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      snap.value = 0;
    } else {
      snap.animateTo(
        0,
        duration: const Duration(milliseconds: 145),
        curve: Curves.easeOutCubic,
      );
    }
    if (pressed) setState(() => pressed = false);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onChanged != null;
    final colors = context.floorColors;
    final reduced = MediaQuery.disableAnimationsOf(context);
    Widget slot(int i, double v) {
      final label = widget.label.contains('重量') ? '重量' : widget.label;
      final color = i == 0 ? colors.onSurface : colors.onSurfaceVariant;
      final style = FilledButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: Size.zero,
        backgroundColor: Colors.transparent,
        disabledBackgroundColor: Colors.transparent,
        foregroundColor: color,
        disabledForegroundColor: color,
      );
      final selected = i == 0 && widget.paired;
      final text = FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          widget.format(v),
          style: TextStyle(
            fontFamily: selected ? trainingNumberFont : null,
            fontSize: selected
                ? 30
                : i == 0
                ? 21
                : 17,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w400,
          ),
        ),
      );
      final button = i == 0
          ? TextButton(
              style: style,
              onPressed: enabled ? widget.onCenter : null,
              child: text,
            )
          : FilledButton(
              style: style,
              onPressed: enabled ? () => pick(v) : null,
              child: text,
            );
      if (!widget.paired || i.abs() > 1) return button;
      return Tooltip(
        message: i == 0
            ? (label == '重量' ? '选择重量档位' : '输入$label')
            : '${i < 0 ? "减少" : "增加"}$label',
        child: button,
      );
    }

    return Semantics(
      label: widget.label,
      value: widget.format(widget.value),
      increasedValue: option(1) == null ? null : widget.format(option(1)!),
      decreasedValue: option(-1) == null ? null : widget.format(option(-1)!),
      onIncrease: enabled && option(1) != null ? () => pick(option(1)) : null,
      onDecrease: enabled && option(-1) != null ? () => pick(option(-1)) : null,
      child: LayoutBuilder(
        builder: (context, box) {
          final width = box.maxWidth;
          final wide = width >= 238;
          final stride = width / (wide ? 5 : 3);
          return Listener(
            onPointerDown: enabled
                ? (_) {
                    snap.stop();
                    setState(() => pressed = true);
                  }
                : null,
            onPointerUp: (_) => release(),
            onPointerCancel: (_) => release(),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              dragStartBehavior: DragStartBehavior.down,
              onHorizontalDragUpdate: enabled
                  ? (e) => drag(-e.delta.dx / (width / (wide ? 7 : 5)))
                  : null,
              onHorizontalDragEnd: (_) => release(),
              onHorizontalDragCancel: release,
              child:
                  widget.compactControl ??
                  SizedBox(
                    height: 56,
                    child: Center(
                      child: AnimatedContainer(
                        width: width,
                        height: 56,
                        duration: reduced
                            ? Duration.zero
                            : const Duration(milliseconds: 120),
                        curve: Curves.easeOutCubic,
                        decoration: BoxDecoration(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: AnimatedBuilder(
                          animation: snap,
                          builder: (context, _) {
                            final spacing = pressed
                                ? width / (wide ? 7 : 5)
                                : stride;
                            return Stack(
                              fit: StackFit.passthrough,
                              alignment: Alignment.center,
                              children: [
                                Center(
                                  child: AnimatedContainer(
                                    duration: reduced
                                        ? Duration.zero
                                        : const Duration(milliseconds: 120),
                                    width: pressed ? spacing : stride * 1.22,
                                    height: 52,
                                    decoration: BoxDecoration(
                                      color: colors.onSurface.withValues(
                                        alpha: pressed
                                            ? 0.14
                                            : colors.brightness ==
                                                  Brightness.dark
                                            ? 0.10
                                            : .05,
                                      ),
                                      borderRadius: BorderRadius.circular(19),
                                    ),
                                  ),
                                ),
                                for (int i = -4; i <= 4; i++)
                                  if ((i - snap.value).abs() * spacing <
                                      width / 2)
                                    if (option(selected + i) case final v?)
                                      Positioned(
                                        key: ValueKey(i),
                                        left:
                                            width / 2 +
                                            (i -
                                                    snap.value -
                                                    (i == 0 && !pressed
                                                        ? 0.6
                                                        : .5)) *
                                                spacing,
                                        width: i == 0 && !pressed
                                            ? spacing * 1.2
                                            : spacing,
                                        top: 0,
                                        bottom: 0,
                                        child: slot(i, v),
                                      ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
            ),
          );
        },
      ),
    );
  }
}
