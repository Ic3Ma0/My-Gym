import 'package:material_ui/material_ui.dart';

import '../bench_motion.dart';
import '../bench_preferences.dart';
import '../brand_theme.dart';
import '../figure_picker.dart';

class BenchPanel extends StatefulWidget {
  const BenchPanel({
    super.key,
    required this.preferences,
    required this.name,
    required this.figure,
    required this.controls,
  });
  final BenchPreferences preferences;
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
    widget.preferences.read().catchError((_) => false).then((value) {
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
      await widget.preferences.save(value);
    } catch (_) {
      if (mounted) setState(() => saveFailed = true);
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      // Reserve room for both selector rows before sizing the demonstration.
      final height = (bounds.maxHeight - 404).clamp(126.0, 270.0);
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (collapsed == false)
              BenchMotion(
                name: widget.name,
                figure: widget.figure,
                compact: true,
                canvasHeight: height,
              ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.name,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: collapsed == true ? '展开演示' : '收起演示',
                  onPressed: toggle,
                  icon: Icon(
                    collapsed == true ? Icons.expand_more : Icons.expand_less,
                  ),
                ),
              ],
            ),
            if (saveFailed)
              const Text('演示偏好未能保存', style: TextStyle(color: mutedText)),
            widget.controls,
          ],
        ),
      );
    },
  );
}
