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
  });
  final DateTime date;
  final WorkoutDuration timing;
  final List<LiftReport> reports;
  final List<TrainingSet> sets;
  final GymOptions options;
  final DemoFigure figure;
  final bool export;

  @override
  Widget build(BuildContext context) {
    final scheme = export ? brandColors : Theme.of(context).colorScheme;
    final record = reports.where((r) => r.best).firstOrNull;
    final gain = reports.where((r) => (r.change ?? 0) > 0).firstOrNull;
    final lift = record ?? gain;
    final value = record != null
        ? options.weight(record.peak)
        : gain != null
        ? signed(gain.change!)
        : '${totalReps(sets)}';
    final title = record != null
        ? '个人重量新高'
        : gain != null
        ? '同重量突破'
        : '累计完成';
    final volume = loadVolume(sets);
    final detail = record != null
        ? '最高重量完成 ${record.sets.firstWhere((s) => s.kg == record.peak).reps} 次'
        : gain != null
        ? '${gain.sets.last.kg == 0 ? "无负重" : "${options.weight(gain.sets.last.kg)} ${options.unit}"} · ${totalReps(gain.working(gain.previous))} → ${totalReps(gain.working(gain.sets))} 次'
        : volume > 0
        ? '负重总量 ${options.weight(volume)} ${options.unit}'
        : '无负重训练';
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
                              title,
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
                                      fontSize: 46,
                                      height: 1.15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    record == null
                                        ? '次'
                                        : perDumbbell(record.name)
                                        ? '${options.unit}/只'
                                        : options.unit,
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (lift != null)
                              Text(
                                lift.name,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            Text(
                              detail,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: export ? 120 : 92,
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: BodyMap(
                            figure: figure,
                            counts: muscleCounts(sets, options),
                            summary: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Divider(height: 30, color: scheme.outlineVariant),
                ],
                Row(
                  children: [
                    for (final item in [
                      (timing.text, timing.label),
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
                                style: const TextStyle(
                                  fontSize: 23,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              item.$2,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 13,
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
    return ColoredBox(
      color: scheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(width: 324, child: content),
        ),
      ),
    );
  }
}
