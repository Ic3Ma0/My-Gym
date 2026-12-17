import 'package:material_ui/material_ui.dart';

import '../bench_motion.dart';
import '../bench_preferences.dart';
import '../exercise_motion.dart';
import '../figure_picker.dart';
import '../floor_theme.dart';

class BenchPanel extends StatefulWidget {
  const BenchPanel({
    super.key,
    required this.preferences,
    required this.name,
    required this.figure,
    required this.controls,
    required this.detail,
  });
  final BenchPreferences? preferences;
  final String detail;
  final String name;
  final DemoFigure figure;
  final Widget controls;
  @override
  State<BenchPanel> createState() => _BenchPanelState();
}

class _BenchPanelState extends State<BenchPanel> {
  bool? collapsed;
  bool saveFailed = false;
  @override
  void initState() {
    super.initState();
    widget.preferences?.read().catchError((_) => false).then((value) {
      if (mounted && collapsed == null) setState(() => collapsed = value);
    });
  }

  Future<void> toggle() async {
    final value = collapsed != true;
    setState(() {
      collapsed = value;
      saveFailed = false;
    });
    try {
      await widget.preferences!.save(value);
    } catch (_) {
      if (mounted) setState(() => saveFailed = true);
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final demo = widget.preferences != null;
      // The adjustable barbell press has both the angle slider and the
      // full target row. Reserve that row above the pinned save button.
      final motion = exerciseMotions[widget.name];
      final extra = motion?.demoAngle != null && motion?.equipment == 'bar'
          ? MediaQuery.textScalerOf(context).scale(14) + 10
          : 0.0;
      final height = (bounds.maxHeight - 316 - extra).clamp(146.0, 272.0);
      return SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: bounds.maxHeight),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: demo && collapsed == false
                ? MainAxisAlignment.spaceBetween
                : MainAxisAlignment.spaceEvenly,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.name,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (widget.detail.isNotEmpty)
                          Text(
                            widget.detail,
                            style: TextStyle(
                              color: context.floorColors.onSurfaceVariant,
                              fontSize: 14,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (demo)
                    IconButton(
                      tooltip: collapsed == true ? '展开演示' : '收起演示',
                      onPressed: toggle,
                      icon: Icon(
                        collapsed == true
                            ? Icons.expand_more
                            : Icons.expand_less,
                      ),
                    ),
                ],
              ),
              if (saveFailed) const Text('演示偏好未能保存'),
              if (demo && collapsed == false)
                BenchMotion(
                  name: widget.name,
                  figure: widget.figure,
                  compact: true,
                  canvasHeight: height,
                ),
              widget.controls,
            ],
          ),
        ),
      );
    },
  );
}
