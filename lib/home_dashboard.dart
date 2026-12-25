import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'design_system.dart';
import 'figure_picker.dart';
import 'home_overview.dart';
import 'home_target.dart';
import 'home_muscles.dart';
import 'training_log.dart';
import 'workout.dart';
import 'workout_summary.dart';
import 'training_overview.dart';

class HomeDashboard extends StatelessWidget {
  const HomeDashboard({
    super.key,
    required this.header,
    required this.home,
    required this.rows,
    required this.data,
    required this.figure,
    required this.onTrain,
    required this.onWeek,
  });

  final Widget header;
  final HomeOverview home;
  final List<TrainingSet> rows;
  final TrainingOverview data;
  final DemoFigure figure;
  final VoidCallback? onTrain;
  final VoidCallback onWeek;

  @override
  Widget build(BuildContext context) {
    final last = home.active?.sets.last;
    final options = data.options;
    final muscles = data.coverage.keys.map((m) => m.floorFocus.label).toSet();
    final status = last != null
        ? '训练中 · ${home.active!.sets.length} 组'
        : home.daysAgo == null
        ? '还没有训练记录'
        : null;
    final summary = [
      '近 7 天 ${home.sessions} 次训练',
      if (home.sessions > 0) '${data.setsPerDay.length} 天有记录',
      if (muscles.isNotEmpty) '训练部位：${muscles.join("、")}',
      ?status,
    ].join('，');
    final metrics = home.metrics;
    final rule = VerticalDivider(
      width: 1,
      thickness: 1,
      color: Theme.of(context).colorScheme.outlineVariant,
      indent: 4,
      endIndent: 4,
    );
    return LayoutBuilder(
      builder: (context, box) {
        final compact = box.minHeight < 600;
        final roomy = box.minHeight >= 760;
        final gap = compact
            ? 8.0
            : roomy
            ? 20.0
            : 17.0;
        final baseSize = (box.maxWidth * .077).clamp(22.0, 27.0);
        final size = MediaQuery.textScalerOf(context)
            .scale(baseSize)
            .clamp(20.0, box.maxWidth < 320 ? 25.0 : 31.0);
        return IntrinsicHeight(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: gap,
            children: [
              header,
              Semantics(
                label:
                    '$summary，${metrics.timeLabel} ${metrics.dashboardTime}，容量 ${metrics.volumeText(options)} ${options.unit}',
                button: true,
                onTap: onWeek,
                excludeSemantics: true,
                child: InkWell(
                  onTap: onWeek,
                  borderRadius: BorderRadius.circular(12),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        metric(
                          context,
                          '近 7 天',
                          '${home.sessions}',
                          unit: '次训练',
                          size: size,
                          flex: 28,
                          width: box.maxWidth,
                        ),
                        rule,
                        metric(
                          context,
                          metrics.timeLabel,
                          metrics.dashboardTime,
                          size: size,
                          width: box.maxWidth,
                        ),
                        rule,
                        metric(
                          context,
                          '容量',
                          metrics.volumeText(options),
                          unit: options.unit,
                          size: size,
                          width: box.maxWidth,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 6; i >= 0; i--)
                    Expanded(
                      child: day(
                        context,
                        DateTime(
                          data.today.year,
                          data.today.month,
                          data.today.day - i,
                        ),
                      ),
                    ),
                ],
              ),
              Expanded(
                child: SizedBox(
                  height: compact ? 100 : 180,
                  child: LayoutBuilder(
                    builder: (_, area) => Center(
                      child: HomeMuscles(
                        rows: rows,
                        data: data,
                        figure: figure,
                        height: area.maxHeight.clamp(0, area.maxWidth * 1.15),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: HomeTarget(
                  rows: rows,
                  options: options,
                  now: home.now,
                  compact: true,
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (last != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 10,
                        children: [
                          Text(status!, style: GymDesign.caption),
                          Text(
                            '${last.exercise}  ·  ${options.weight(last.kg)} ${options.unit} × ${last.reps} 次',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: Size(0, (box.maxWidth * .153).clamp(46, 62)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: onTrain,
                    icon: const Icon(Icons.play_arrow_rounded, size: 26),
                    label: Text(
                      last == null ? '开始训练' : '继续训练',
                      style: GymDesign.title.copyWith(
                        fontFamily: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.fontFamily,
                        fontSize: (box.maxWidth * .049).clamp(16, 20),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget metric(
    BuildContext context,
    String label,
    String value, {
    String? unit,
    required double size,
    required double width,
    int flex = 36,
  }) {
    final colors = Theme.of(context).colorScheme;
    final inset = width * (flex == 28 ? .02 : .05);
    final number = TextStyle(
      fontFamily: trainingNumberFont,
      fontWeight: FontWeight.w800,
      fontSize: size,
      height: 1.12,
      color: colors.onSurface,
    );
    final suffix = TextStyle(
      fontFamily: brandFont,
      fontSize: size * .53,
      fontWeight: FontWeight.w600,
      color: colors.onSurfaceVariant,
    );
    final spans = <InlineSpan>[
      for (final (index, part) in value.split(' ').indexed) ...[
        if (index > 0) TextSpan(text: ' ', style: suffix),
        if (part.endsWith('m') || part.endsWith('h')) ...[
          TextSpan(text: part.substring(0, part.length - 1), style: number),
          TextSpan(text: ' ${part[part.length - 1]}', style: suffix),
        ] else
          TextSpan(text: part, style: number),
      ],
      if (unit != null) TextSpan(text: ' $unit', style: suffix),
    ];
    final text = TextSpan(
      style: DefaultTextStyle.of(context).style,
      children: spans,
    );
    // Fit unusually long totals without moving the shared numeric baseline.
    final measure = TextPainter(
      text: text,
      textDirection: Directionality.of(context),
    )..layout();
    final available = (width - 2) * flex / 100 - inset - 2;
    final scale = (available / measure.width).clamp(.01, 1.0);
    measure.dispose();
    return Expanded(
      flex: flex,
      child: Padding(
        padding: EdgeInsets.only(left: inset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 21,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: width < 320 ? 12 : 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: size * 1.2,
              child: Baseline(
                baseline: size * .95,
                baselineType: TextBaseline.alphabetic,
                child: Text.rich(
                  text,
                  textScaler: TextScaler.linear(scale),
                  maxLines: 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void openDay(BuildContext context, DateTime date) {
    final valid = rows.where((s) => !s.time.isAfter(home.now)).toList();
    final visits = Workout.group(
      valid.where((s) => trainingDay(s.time) == date),
    );
    if (visits.isEmpty) {
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: ListTile(
            title: Text('${date.month} 月 ${date.day} 日'),
            subtitle: const Text('当天没有训练记录'),
            trailing: const CloseButton(),
          ),
        ),
      );
      return;
    }
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => WorkoutSummary(
          visits: visits,
          day: date,
          homeAsOf: home.now,
          rows: valid,
          figure: figure,
          options: data.options,
        ),
      ),
    );
  }

  Widget day(BuildContext context, DateTime date) {
    final diameter = (MediaQuery.sizeOf(context).width * .077).clamp(
      27.0,
      35.0,
    );
    final count = home.visitsByDay[date]?.length ?? 0;
    final today = date == data.today;
    final weekday = '周${"一二三四五六日"[date.weekday - 1]}';
    void open() => openDay(context, date);
    return Semantics(
      button: true,
      onTap: open,
      excludeSemantics: true,
      label:
          '${date.month} 月 ${date.day} 日，$weekday，${today ? "今天，" : ""}$count 场，${data.setsPerDay[date] ?? 0} 组',
      child: InkWell(
        onTap: open,
        borderRadius: BorderRadius.circular(10),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                today ? '今天' : weekday,
                style: TextStyle(
                  color: today
                      ? Theme.of(context).colorScheme.onSurface
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                  fontFamily: brandFont,
                  fontSize: MediaQuery.sizeOf(context).width < 374 ? 12 : 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Container(
              margin: const EdgeInsets.symmetric(vertical: 3),
              width: diameter,
              height: diameter,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: today ? Theme.of(context).colorScheme.primary : null,
                shape: BoxShape.circle,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${date.day}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontFamily: brandFont,
                    fontSize: 16,
                    color: today
                        ? Theme.of(context).colorScheme.surface
                        : count > 0
                        ? Theme.of(context).colorScheme.onSurface
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Row(
                children: [
                  for (int i = 0; i < count.clamp(1, 4); i++)
                    Expanded(
                      child: Container(
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          color: count > 0
                              ? Theme.of(context).colorScheme.tertiary
                              : Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHigh,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
