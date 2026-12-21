import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:material_ui/material_ui.dart';

/// Both panels stay in the same gesture arena. Descendant horizontal drags
/// (goal, wheels, focus strip) get first refusal.
class FloorTrainingSwipe extends StatefulWidget {
  const FloorTrainingSwipe({
    super.key,
    required this.floor,
    required this.training,
    required this.begin,
    required this.finish,
  });
  final Widget floor;
  final Widget? training;
  final bool Function() begin;
  final void Function(bool commit) finish;
  @override
  State<FloorTrainingSwipe> createState() => _FloorTrainingSwipeState();
}

class _FloorTrainingSwipeState extends State<FloorTrainingSwipe>
    with SingleTickerProviderStateMixin {
  late final slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  Offset? origin;
  bool dragging = false, opening = false;
  double get direction => opening ? -1 : 1;

  @override
  void dispose() {
    slide.dispose();
    super.dispose();
  }

  void update(DragUpdateDetails d) {
    final start = origin;
    if (start == null) return;
    final delta = d.globalPosition - start;
    final width = context.size!.width;
    final distance = delta.dx * direction;
    if (!dragging) {
      if (distance <= 0 ||
          distance < delta.dy.abs() * 1.4 ||
          ModalRoute.of(context)?.isCurrent != true ||
          !widget.begin()) {
        origin = null;
        return;
      }
      dragging = true;
    }
    slide.value = (distance / width).clamp(0, 1);
  }

  Future<void> end(bool released) async {
    origin = null;
    if (!dragging) return;
    dragging = false;
    final commit =
        released &&
        slide.value * context.size!.width >=
            (context.size!.width * .25).clamp(64, 120);
    if (!MediaQuery.disableAnimationsOf(context)) {
      await slide.animateTo(commit ? 1 : 0, curve: Curves.easeOutCubic);
    }
    if (!mounted) return;
    widget.finish(commit && ModalRoute.of(context)?.isCurrent == true);
    slide.reset();
  }

  Widget panel(Widget? child, bool training) => AnimatedBuilder(
    animation: slide,
    child: child,
    builder: (context, child) {
      final moving = dragging || slide.isAnimating || slide.value != 0;
      final visible = widget.training != null;
      final position = moving
          ? (opening ? slide.value : 1 - slide.value)
          : (visible ? 1.0 : 0.0);
      final hidden = training ? position == 0 : position == 1;
      return Offstage(
        offstage: hidden,
        child: TickerMode(
          enabled: !hidden,
          child: FractionalTranslation(
            translation: Offset((training ? 1 : 0) - position, 0),
            child: IgnorePointer(ignoring: moving, child: child),
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    dragStartBehavior: DragStartBehavior.down,
    onHorizontalDragStart: (d) {
      if (dragging) return;
      final edge = MediaQuery.systemGestureInsetsOf(context);
      final x = d.localPosition.dx;
      if (x < edge.left.clamp(24, double.infinity) ||
          context.size!.width - x < edge.right.clamp(24, double.infinity)) {
        return;
      }
      origin = d.globalPosition;
      if (slide.isAnimating) {
        // A second drag can reverse the settling animation in place.
        slide.stop();
        dragging = true;
        origin =
            d.globalPosition -
            Offset(direction * slide.value * context.size!.width, 0);
      } else {
        opening = widget.training == null;
      }
    },
    onHorizontalDragUpdate: update,
    onHorizontalDragEnd: (_) => end(true),
    onHorizontalDragCancel: () => end(false),
    child: ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [panel(widget.floor, false), panel(widget.training, true)],
      ),
    ),
  );
}
