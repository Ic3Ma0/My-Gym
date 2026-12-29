import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'home_overview.dart';
import 'workout.dart';

String _gain(WeightRecord record) {
  if (record.previous <= 0) return '';
  final percent =
      (record.peak.kg - record.previous).abs() / record.previous * 100;
  if (percent < .05) return '<0.1%';
  return '${record.peak.assisted ? "辅助 −" : "+"}${percent.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')}%';
}

class HomeRecords extends StatelessWidget {
  const HomeRecords({
    super.key,
    required this.home,
    required this.options,
    required this.onProgress,
  });
  final HomeOverview home;
  final GymOptions options;
  final VoidCallback onProgress;

  void showRecords(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('近 7 天的突破'), trailing: CloseButton()),
            for (final r in home.records)
              ListTile(
                title: Text(r.peak.exercise),
                subtitle: Text(
                  '${r.peak.time.toLocal().month} 月 ${r.peak.time.toLocal().day} 日  ·  ${options.weight(r.previous)} → ${options.weight(r.peak.kg)} ${options.unit}',
                ),
                trailing: Text(
                  _gain(r),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final record = home.records.firstOrNull;
    final peak = record?.peak;
    final history = home.peaksByExercise[peak?.exercise] ?? const <double>[];
    final points = history.sublist(math.max(0, history.length - 8));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: onProgress,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 40),
                  child: Row(
                    children: [
                      Icon(
                        Icons.emoji_events_outlined,
                        color: Theme.of(context).colorScheme.tertiary,
                        size: 21,
                      ),
                      SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '最近突破',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (record != null)
              TextButton(
                onPressed: () => showRecords(context),
                child: Text('近 7 天 · ${home.records.length} 次'),
              ),
          ],
        ),
        if (record == null || peak == null)
          Text(
            home.daysAgo == null && home.active == null
                ? '下次练同一动作时，试试刷新重量纪录。'
                : '近 7 天还没有新的个人重量纪录。',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          )
        else
          InkWell(
            onTap: onProgress,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        peak.exercise,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '${options.weight(record.previous)} → ',
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                            Text(
                              '${options.weight(peak.kg)} ${options.unit}',
                              style: TextStyle(
                                fontSize: 26,
                                height: 1.2,
                                color: Theme.of(context).colorScheme.onSurface,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (record.previous > 0) const SizedBox(width: 8),
                            if (record.previous > 0)
                              Text(
                                _gain(record),
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.tertiary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Semantics(
                  container: true,
                  label:
                      '${peak.exercise}各场${peak.assisted ? "最低辅助重量" : "最高重量"}，${points.map(options.weight).join("、")} ${options.unit}',
                  child: CustomPaint(
                    size: const Size(76, 36),
                    painter: _Trend(Theme.of(context).colorScheme, points),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Trend extends CustomPainter {
  final ColorScheme scheme;
  const _Trend(this.scheme, this.points);
  final List<double> points;
  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final low = points.reduce(math.min);
    final span = points.reduce(math.max) - low;
    final path = Path();
    late Offset end;
    for (var i = 0; i < points.length; i++) {
      end = Offset(
        4 + (size.width - 8) * i / (points.length - 1),
        span == 0
            ? size.height / 2
            : size.height - 4 - (size.height - 8) * (points[i] - low) / span,
      );
      if (i == 0) {
        path.moveTo(end.dx, end.dy);
      } else {
        path.lineTo(end.dx, end.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 2
        ..color = scheme.primary,
    );
    canvas.drawCircle(end, 3.5, Paint()..color = scheme.tertiary);
  }

  @override
  bool shouldRepaint(_Trend oldDelegate) =>
      oldDelegate.scheme != scheme || points != oldDelegate.points;
}
