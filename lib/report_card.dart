import 'workout_duration.dart';
import 'exercise_catalog.dart';

import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'figure_picker.dart';
import 'muscle_map.dart';
import 'session_report.dart';
import 'training_effects.dart';
import 'training_log.dart';
import 'workout.dart';

class ReportCard extends StatelessWidget {
  const ReportCard({
    super.key,
    required this.date,
    required this.timing,
    required this.reports,
    required this.sets,
    required this.options,
    required this.figure,
    this.export = false,
    this.showSeconds = false,
  });
  final DateTime date;
  final WorkoutDuration timing;
  final List<LiftReport> reports;
  final List<TrainingSet> sets;
  final GymOptions options;
  final DemoFigure figure;
  final bool export;
  final bool showSeconds;

  @override
  Widget build(BuildContext context) {
    final scheme = export ? brandColors : Theme.of(context).colorScheme;
    final record = reports.where((r) => r.best).firstOrNull;
    final gain = reports.where((r) => (r.change ?? 0) > 0).firstOrNull;
    final lift = record ?? gain;
    final volume = loadVolume(sets);
    final showSets = sets.any((s) => s.measured);
    final value = volume > 0
        ? options.weight(volume)
        : showSets
        ? '${sets.length}'
        : '${totalReps(sets)}';
    final elapsed = timing.duration;
    final time = elapsed == Duration.zero
        ? '—'
        : elapsed.inMinutes == 0
        ? '<1m'
        : [
            if (elapsed.inHours > 0) '${elapsed.inHours}h',
            '${elapsed.inMinutes % 60}m',
          ].join(' ');
    final peakSet = record?.sets.firstWhere((s) => s.kg == record.peak);
    final detail = record != null
        ? '${options.weight(record.peak)} ${options.unit}${perDumbbell(record.name) ? "/只" : ""} × ${peakSet!.reps}${peakSet.measured ? ' ${peakSet.unit}' : ''}'
        : gain != null
        ? '${totalReps(gain.working(gain.previous))} → ${totalReps(gain.working(gain.sets))} 次'
        : '';
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${date.year} 年 ${date.month} 月 ${date.day} 日',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
              const Image(image: brandLogo, width: 36, height: 36),
              Text(
                'My Gym',
                style: TextStyle(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 14),
          child: Text(
            sets.isEmpty ? '今天还没有训练记录' : '训练完成',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: sets.isEmpty ? 22 : 30,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        TrainingCard(
          featured: sets.isNotEmpty,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                if (sets.isNotEmpty) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              volume > 0
                                  ? "总训练量"
                                  : showSets
                                  ? "总组数"
                                  : "总次数",
                              style: TextStyle(
                                color: (export ? gold : scheme.tertiary),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    value,
                                    style: TextStyle(
                                      color: scheme.onSurface,
                                      fontSize: 58,
                                      fontFamily: trainingNumberFont,
                                      height: 1.15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    volume > 0
                                        ? options.unit
                                        : showSets
                                        ? '组'
                                        : '次',
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: export ? 108 : 92,
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: BodyMap(
                            figure: figure,
                            counts: muscleCounts(sets, options),
                            summary: true,
                            brightBase: scheme.brightness == Brightness.dark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (lift != null) ...[
                    const SizedBox(height: 12),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          Text(
                            record?.sets.last.recordLabel ?? '同重量突破',
                            style: TextStyle(
                              color: export ? gold : scheme.tertiary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            lift.name,
                            style: TextStyle(color: scheme.onSurface),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            detail,
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  Divider(height: 30, color: scheme.outlineVariant),
                ],
                Row(
                  children: [
                    for (final item in [
                      (showSeconds ? timing.text : time, timing.label),
                      (sets.length, '组'),
                      (reports.length, '个动作'),
                    ])
                      Expanded(
                        child: Column(
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${item.$1}',
                                style: TextStyle(
                                  color: scheme.onSurface,
                                  fontSize: 23,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                item.$2,
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
    if (!export) return content;
    // TrainingCard and BodyMap also read the inherited palette.
    return Theme(
      data: buildBrandTheme(),
      child: ColoredBox(
        color: scheme.surface,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(width: 324, child: content),
          ),
        ),
      ),
    );
  }
}
