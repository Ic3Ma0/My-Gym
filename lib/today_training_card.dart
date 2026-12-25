import 'package:material_ui/material_ui.dart';

import 'today_training_plan.dart';

class TodayTrainingCard extends StatefulWidget {
  const TodayTrainingCard({
    super.key,
    required this.today,
    required this.onOpen,
    this.onReduce,
    this.onFinish,
    this.fromList = false,
  });
  final TodayTraining today;
  final bool fromList;
  final Future<void> Function()? onOpen, onFinish;
  final VoidCallback? onReduce;

  @override
  State<TodayTrainingCard> createState() => _TodayTrainingCardState();
}

class _TodayTrainingCardState extends State<TodayTrainingCard> {
  double dy = 0;
  double? startX;
  bool open = false;

  Future<void> expand({bool finish = false}) async {
    final action = finish ? widget.onFinish : widget.onOpen;
    if (open || action == null) return;
    open = true;
    try {
      await action();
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
    final today = widget.today;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Material(
        color: dark ? const Color(0xff36383d) : const Color(0xff1a1b1e),
        borderRadius: BorderRadius.circular(13),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: 46,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: InkWell(
                  onTap: widget.onOpen == null ? null : expand,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: DefaultTextStyle(
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                        child: Row(
                          spacing: 10,
                          children: [
                            if (!widget.fromList) const Text('今日训练'),
                            if (today.count > 0)
                              Text(
                                '${widget.fromList ? '已练 ' : ''}${today.count} 组 · ${today.actual.length} 个动作',
                              ),
                            const Icon(
                              Icons.keyboard_arrow_up_rounded,
                              size: 18,
                              color: Colors.white,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (!widget.fromList || widget.onFinish != null)
                InkWell(
                  onTap: widget.onFinish == null
                      ? null
                      : () => expand(finish: true),
                  child: Container(
                    width: MediaQuery.sizeOf(context).width <= 360 ? 80 : 88,
                    decoration: const BoxDecoration(
                      border: Border(left: BorderSide(color: Colors.white24)),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '结束训练',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: widget.onFinish == null
                              ? Colors.white54
                              : const Color(0xffecd29c),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
