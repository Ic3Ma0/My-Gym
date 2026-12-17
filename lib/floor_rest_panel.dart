import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'floor_theme.dart';
import 'rest_notification.dart';

class FloorRestPanel extends StatefulWidget {
  const FloorRestPanel({
    super.key,
    required this.clock,
    required this.compact,
    required this.onAction,
    required this.onExpired,
  });
  final RestClock clock;
  final bool compact;
  final ValueChanged<String>? onAction;
  final VoidCallback onExpired;
  @override
  State<FloorRestPanel> createState() => _FloorRestPanelState();
}

class _FloorRestPanelState extends State<FloorRestPanel> {
  Timer? timer;
  @override
  void initState() {
    super.initState();
    schedule();
  }

  @override
  void didUpdateWidget(FloorRestPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clock != widget.clock) schedule();
  }

  void schedule() {
    timer?.cancel();
    final clock = widget.clock;
    final now = DateTime.now().millisecondsSinceEpoch;
    final lifetime = (clock.expires ?? now + 43200000) - now;
    final left = clock.end.millisecondsSinceEpoch - now;
    final delay = clock.paused != null
        ? lifetime
        : left <= 0
        ? 0
        : (left - 1) % 1000 + 1;
    timer = Timer(
      Duration(milliseconds: delay > lifetime ? lifetime : delay),
      () {
        if (clock.expired(DateTime.now())) {
          widget.onExpired();
        } else {
          setState(() {});
          schedule();
        }
      },
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seconds = widget.clock.seconds(DateTime.now());
    final paused = widget.clock.paused != null;
    String digits(int n) => n.toString().padLeft(2, '0');
    final time = '${digits(seconds ~/ 60)}:${digits(seconds % 60)}';
    Widget control(String label, String action) => Expanded(
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 6),
        ),
        onPressed: widget.onAction == null
            ? null
            : () => widget.onAction!(action),
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
      ),
    );
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                paused ? '休息已暂停' : '组间休息',
                style: TextStyle(
                  color: context.floorColors.tertiary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: widget.onAction == null
                  ? null
                  : () => widget.onAction!('skip'),
              child: const Text('结束休息'),
            ),
          ],
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            time,
            style: TextStyle(
              fontFamily: trainingNumberFont,
              fontSize: widget.compact ? 72 : 104,
              height: 1.1,
              fontWeight: FontWeight.w700,
              color: context.floorColors.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        SizedBox(height: widget.compact ? 4 : 12),
        Row(
          children: [
            control('−15 秒', 'subtract'),
            const SizedBox(width: 8),
            control(paused ? '继续' : '暂停', paused ? 'resume' : 'pause'),
            const SizedBox(width: 8),
            control('+15 秒', 'add'),
          ],
        ),
      ],
    );
  }
}
