import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;

import '../brand_theme.dart';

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
  });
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
    snap.animateTo(
      0,
      duration: const Duration(milliseconds: 145),
      curve: Curves.easeOutCubic,
    );
    if (pressed) setState(() => pressed = false);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onChanged != null;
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
              child: SizedBox(
                height: 56,
                child: Center(
                  child: AnimatedContainer(
                    width: width,
                    height: pressed ? 56 : 48,
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      color: pressed ? panelLine : raisedPanel,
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
                                duration: const Duration(milliseconds: 150),
                                width: math.min(width * .46, stride * 1.09),
                                height: pressed ? 50 : 40,
                                clipBehavior: Clip.antiAlias,
                                decoration: BoxDecoration(
                                  color: pressed
                                      ? const Color(0x36ffffff)
                                      : const Color(0x1affffff),
                                  border: Border.all(
                                    color: pressed
                                        ? const Color(0x80ffffff)
                                        : panelLine,
                                  ),
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                child: pressed
                                    ? BackdropFilter(
                                        filter: ImageFilter.blur(
                                          sigmaX: 4,
                                          sigmaY: 4,
                                        ),
                                        child: const SizedBox.expand(),
                                      )
                                    : null,
                              ),
                            ),
                            for (int i = -4; i <= 4; i++)
                              if ((i - snap.value).abs() * spacing < width / 2)
                                if (option(selected + i) case final v?)
                                  Positioned(
                                    key: ValueKey(i),
                                    left:
                                        width / 2 +
                                        (i - snap.value - .5) * spacing,
                                    width: spacing,
                                    top: 0,
                                    bottom: 0,
                                    child: FilledButton(
                                      style: FilledButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                        minimumSize: Size.zero,
                                        backgroundColor: Colors.transparent,
                                        disabledBackgroundColor:
                                            Colors.transparent,
                                        foregroundColor: i == 0
                                            ? bodyWhite
                                            : mutedText,
                                        disabledForegroundColor: i == 0
                                            ? bodyWhite
                                            : mutedText,
                                      ),
                                      onPressed: !enabled
                                          ? null
                                          : i == 0
                                          ? widget.onCenter
                                          : () => pick(v),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          widget.format(v),
                                          style: TextStyle(
                                            fontSize: i == 0
                                                ? (pressed ? 24 : 21)
                                                : 15,
                                            fontWeight: i == 0
                                                ? FontWeight.w800
                                                : FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ),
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
