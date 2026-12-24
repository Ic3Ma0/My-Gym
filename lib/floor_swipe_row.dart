import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

const _glide = Cubic(.22, .8, .24, 1);
const _collapse = Interval(95 / 340, 1, curve: Cubic(.36, 0, .18, 1));

// Resolve the arena before a button tap or the vertical scroll can win.
// Once rejected, a diagonal drag cannot turn into a swipe later.
class _AxisLock extends OneSequenceGestureRecognizer {
  int? pointer;
  late Offset origin;
  bool locked = false;
  late ValueChanged<double> move;
  late void Function(double?) release;

  @override
  String get debugDescription => 'floor swipe';
  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      pointer == null &&
      event.buttons == kPrimaryButton &&
      super.isPointerAllowed(event);
  @override
  void addAllowedPointer(PointerDownEvent event) {
    pointer = event.pointer;
    origin = event.position;
    startTrackingPointer(event.pointer);
  }

  @override
  void handleEvent(PointerEvent event) {
    final delta = event.position - origin;
    if (event is PointerMoveEvent) {
      if (!locked) {
        if (math.max(delta.dx.abs(), delta.dy.abs()) < 8) {
          return;
        }
        if (delta.dx.abs() < 1.25 * delta.dy.abs()) {
          resolve(GestureDisposition.rejected);
          return;
        }
        locked = true;
        resolve(GestureDisposition.accepted);
      }
      if (locked) move(delta.dx);
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      if (locked) release(event is PointerUpEvent ? delta.dx : null);
      locked = false;
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  void rejectGesture(int id) {
    if (pointer != id) return;
    if (locked) release(null);
    stopTrackingPointer(id);
  }

  @override
  void didStopTrackingLastPointer(int id) {
    pointer = null;
    locked = false;
    resolve(GestureDisposition.rejected);
  }
}

// Collapse the whole card (including its margin) when its last set leaves.
class FloorExtent extends StatelessWidget {
  const FloorExtent({
    super.key,
    required this.leaving,
    required this.child,
    required this.onRemoved,
    this.entering = false,
  });
  final bool entering, leaving;
  final Widget child;
  final VoidCallback onRemoved;
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: entering ? 0.0 : 1.0, end: leaving ? 0.0 : 1.0),
      duration: reduced
          ? Duration.zero
          : Duration(milliseconds: leaving ? 340 : 310),
      curve: leaving ? _collapse : _glide,
      onEnd: leaving ? onRemoved : null,
      builder: (_, v, child) => IgnorePointer(
        ignoring: leaving,
        child: ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: v,
            child: Opacity(opacity: v, child: child),
          ),
        ),
      ),
      child: child,
    );
  }
}

class FloorSwipeRow extends StatefulWidget {
  const FloorSwipeRow({
    super.key,
    required this.child,
    required this.copy,
    required this.remove,
    required this.leaving,
    required this.entering,
  });
  final Widget child;
  final VoidCallback copy, remove;
  final bool leaving, entering;
  @override
  State<FloorSwipeRow> createState() => _FloorSwipeRowState();
}

class _FloorSwipeRowState extends State<FloorSwipeRow>
    with SingleTickerProviderStateMixin {
  late final motion = AnimationController(vsync: this);
  double offset = 0, width = 0;
  bool ready = false;
  double get limit => math.min(72, width * .21);
  void move(double dx) {
    motion.stop();
    FocusManager.instance.primaryFocus?.unfocus();
    final distance = dx.abs(), extra = math.max(0.0, distance - limit);
    setState(() {
      offset = dx.sign * (math.min(distance, limit) + extra / (1 + extra / 90));
      ready = distance >= limit;
    });
  }

  void release(double? dx) {
    if (dx != null && dx.abs() >= limit) {
      move(dx);
      if (dx < 0) {
        widget.remove();
        return;
      }
      widget.copy();
      animate(265, 0, _glide);
    } else {
      ready = false;
      animate(260, 0, _glide);
    }
  }

  late double start, end;
  late Curve curve;
  void animate(int ms, double to, Curve easing) {
    start = offset;
    end = to;
    curve = easing;
    motion.duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Duration(milliseconds: ms);
    motion.forward(from: 0);
  }

  @override
  void initState() {
    super.initState();
    motion.addListener(() {
      setState(
        () => offset = start + (end - start) * curve.transform(motion.value),
      );
    });
  }

  @override
  void didUpdateWidget(FloorSwipeRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.leaving && !oldWidget.leaving) {
      ready = true;
      animate(190, -width, const Cubic(.35, 0, .48, 1));
    }
  }

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      width = box.maxWidth;
      final copy = offset > 0;
      final reduced = MediaQuery.disableAnimationsOf(context);
      return RawGestureDetector(
        gestures: {
          _AxisLock: GestureRecognizerFactoryWithHandlers<_AxisLock>(
            _AxisLock.new,
            (g) {
              g.move = move;
              g.release = release;
            },
          ),
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            children: [
              if (offset != 0)
                Positioned.fill(
                  child: ColoredBox(
                    color: copy
                        ? (ready
                              ? const Color(0xffefd18c)
                              : const Color(0x33efd18c))
                        : (ready
                              ? const Color(0xffc73332)
                              : const Color(0x1ce94639)),
                    child: Align(
                      alignment: copy
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: AnimatedScale(
                          scale: ready ? 1 : .91,
                          duration: Duration(milliseconds: reduced ? 0 : 150),
                          curve: Curves.ease,
                          child: Icon(
                            copy ? Icons.add : Icons.remove,
                            size: 23,
                            color: copy
                                ? (ready
                                      ? const Color(0xff46330a)
                                      : Theme.of(context).colorScheme.tertiary)
                                : (ready
                                      ? Colors.white
                                      : const Color(0xffcd3933)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(offset, 0),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: widget.entering ? 0.0 : 1.0, end: 1.0),
                  duration: Duration(milliseconds: reduced ? 0 : 288),
                  curve: const Interval(38 / 288, 1, curve: _glide),
                  builder: (_, v, child) => Opacity(
                    opacity: v,
                    child: Transform.translate(
                      offset: Offset(0, 12 * (v - 1)),
                      child: child,
                    ),
                  ),
                  child: widget.child,
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

// Unlike a set swipe, dragging the header only reveals an action.
class FloorSwipeHeader extends StatefulWidget {
  const FloorSwipeHeader({
    super.key,
    required this.child,
    required this.remove,
  });
  final Widget child;
  final VoidCallback? remove;
  @override
  State<FloorSwipeHeader> createState() => _FloorSwipeHeaderState();
}

class _FloorSwipeHeaderState extends State<FloorSwipeHeader> {
  static const width = 56.0;
  bool open = false;
  double? drag;

  void show(bool value) => setState(() {
    open = value;
    drag = null;
  });

  @override
  Widget build(BuildContext context) {
    final offset = widget.remove == null ? 0.0 : drag ?? (open ? width : 0.0);
    return TapRegion(
      onTapOutside: open ? (_) => show(false) : null,
      child: RawGestureDetector(
        gestures: {
          if (widget.remove != null)
            _AxisLock: GestureRecognizerFactoryWithHandlers<_AxisLock>(
              _AxisLock.new,
              (g) {
                g.move = (dx) => setState(() {
                  drag = ((open ? width : 0.0) - dx).clamp(0.0, width);
                });
                g.release = (dx) =>
                    show(dx == null ? open : drag! >= width / 2);
              },
            ),
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: offset),
            duration: drag != null || MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 160),
            curve: _glide,
            child: widget.child,
            builder: (context, distance, child) => Stack(
              children: [
                Transform.translate(offset: Offset(-distance, 0), child: child),
                if (distance > 0)
                  Positioned(
                    top: 0,
                    bottom: 0,
                    right: distance - width,
                    width: width,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xffc73332),
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.zero,
                        shape: const RoundedRectangleBorder(),
                      ),
                      onPressed: () {
                        show(false);
                        widget.remove?.call();
                      },
                      child: const FittedBox(child: Text('移除')),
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
