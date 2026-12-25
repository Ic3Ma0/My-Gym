import 'package:material_ui/material_ui.dart';

import 'today_training_plan.dart';

class TodayTrainingCard extends StatefulWidget {
  const TodayTrainingCard({
    super.key,
    required this.today,
    required this.onOpen,
    this.onReduce,
  });
  final TodayTraining today;
  final Future<void> Function()? onOpen;
  final VoidCallback? onReduce;

  @override
  State<TodayTrainingCard> createState() => _TodayTrainingCardState();
}

class _TodayTrainingCardState extends State<TodayTrainingCard> {
  double dy = 0;
  double? startX;
  bool open = false;

  Future<void> expand() async {
    if (open || widget.onOpen == null) return;
    open = true;
    try {
      await widget.onOpen!();
    } finally {
      open = false;
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerCancel: (_) {
      startX = null;
      dy = 0;
    },
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragDown: widget.onReduce == null
          ? null
          : (d) => startX = d.globalPosition.dx,
      onHorizontalDragEnd: widget.onReduce == null
          ? null
          : (d) {
              if (!open &&
                  startX != null &&
                  startX! - d.globalPosition.dx >= 36) {
                widget.onReduce?.call();
              }
              startX = null;
            },
      onVerticalDragStart: (_) => dy = 0,
      onVerticalDragUpdate: (d) => dy += d.delta.dy,
      onVerticalDragEnd: (d) {
        if (dy < -16 || (d.primaryVelocity ?? 0) < -220) expand();
      },
      child: summary(context),
    ),
  );

  Widget summary(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final today = widget.today;
    final radius = BorderRadius.circular(12);
    return InkWell(
      onTap: widget.onOpen == null ? null : expand,
      borderRadius: radius,
      child: SizedBox(
        height: 48,
        child: Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 2),
          child: Ink(
            decoration: BoxDecoration(
              color: colors.surfaceContainer,
              borderRadius: radius,
              border: Border.all(color: colors.outlineVariant, width: .8),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Icon(
                  Icons.monitor_heart_outlined,
                  size: 18,
                  color: colors.tertiary,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  flex: 2,
                  child: FittedBox(
                    alignment: Alignment.centerLeft,
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '今日训练',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: today.count == 0
                      ? const SizedBox.shrink()
                      : FittedBox(
                          alignment: Alignment.centerRight,
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${today.count} 组 · ${today.actual.length} 个动作',
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.keyboard_arrow_up_rounded,
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
