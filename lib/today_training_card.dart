import 'package:material_ui/material_ui.dart';

import 'floor_theme.dart';

class TodayTrainingCard extends StatefulWidget {
  const TodayTrainingCard({super.key, required this.onOpen, this.onReduce});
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
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: widget.onOpen == null ? null : expand,
              borderRadius: BorderRadius.circular(12),
              child: const SizedBox(
                height: 48,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '今日训练',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (widget.onReduce != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 128),
              child: TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  foregroundColor: context.floorColors.onSurface,
                ),
                onPressed: widget.onReduce,
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('− 减一组'),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
