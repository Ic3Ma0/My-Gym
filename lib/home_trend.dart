import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'home_metrics.dart';
import 'home_overview.dart';
import 'week/report.dart';
import 'workout.dart';

class HomeTrend extends StatelessWidget {
  const HomeTrend(this.home, this.options, {super.key});
  final HomeOverview home;
  final GymOptions options;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: [
        for (final (i, end) in home.weekEnds.indexed)
          '${shortDate(end)} 截止的 7 天，${volumeAt(i)}',
      ].join('，'),
      excludeSemantics: true,
      child: Column(
        children: [
          Expanded(
            child: CustomPaint(
              painter: _VolumeChart(home.weekly, colors),
              size: Size.infinite,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final (i, end) in home.weekEnds.indexed)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        i == 5 ? '今天' : shortDate(end),
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String volumeAt(int i) => switch (home.weekly[i]) {
    null => '无记录',
    final value => '${formattedVolume(value, options)} ${options.unit}',
  };

  void open(BuildContext context, VoidCallback onWeek) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            TextButton(
              onPressed: () {
                Navigator.pop(sheet);
                onWeek();
              },
              child: const Text('查看一周训练'),
            ),
            for (var i = 5; i >= 0; i--)
              ListTile(
                title: Text(
                  '${shortDate(shiftDay(home.weekEnds[i], -6))} – ${shortDate(home.weekEnds[i])}',
                ),
                subtitle: Text(volumeAt(i)),
              ),
          ],
        ),
      ),
    );
  }
}

class _VolumeChart extends CustomPainter {
  _VolumeChart(this.values, this.colors);
  final List<double?> values;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final height = size.height - 10;
    if (height <= 0) return;
    final rule = Paint()..color = colors.outlineVariant;
    for (final y in [5.0, 5 + height / 2, 5 + height]) {
      for (double x = 0; x < size.width; x += 8) {
        canvas.drawLine(Offset(x, y), Offset(x + 4, y), rule);
      }
    }
    final peak = values.nonNulls.reduce(math.max);
    final stroke = Paint()..color = colors.tertiary;
    final path = Path();
    Offset? first;
    Offset? last;
    for (final (i, value) in values.indexed) {
      // No invented zeroes before the first observed interval.
      if (first == null && value == null) continue;
      final x = size.width * (i + .5) / values.length;
      final ratio = peak == 0 ? 0.0 : (value ?? 0) / peak;
      final y = 5 + height * (1 - .85 * ratio);
      last = Offset(x, y);
      if (first == null) {
        first = last;
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      if (value != null) canvas.drawCircle(last, i == 5 ? 4.5 : 3, stroke);
    }
    if (first == null || last == null) return;
    canvas.drawPath(
      path,
      stroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    path
      ..lineTo(last.dx, height + 5)
      ..lineTo(first.dx, height + 5)
      ..close();
    canvas.drawPath(
      path,
      Paint()..color = colors.tertiary.withValues(alpha: .08),
    );
  }

  @override
  bool shouldRepaint(_VolumeChart old) =>
      old.values != values || old.colors != colors;
}
