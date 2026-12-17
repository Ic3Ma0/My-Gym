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
        final compact = box.minHeight < 530;
        final available = box.minHeight == 0 ? 570.0 : box.minHeight;
        final height =
            (available - (compact ? 240 : 295) - (last == null ? 0 : 32)).clamp(
              174.0,
              box.maxWidth * 1.07,
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: compact ? 8 : 14,
          children: [
            header,
            Semantics(
              label:
                  '$summary，${metrics.timeLabel} ${metrics.timeText}，容量 ${metrics.volumeText(options)} ${options.unit}',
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
                        size: 27,
                      ),
                      rule,
                      metric(context, metrics.timeLabel, metrics.timeText),
                      rule,
                      metric(
                        context,
                        '容量',
                        metrics.volumeText(options),
                        unit: options.unit,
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
            Row(
              children: [
                const SizedBox(width: 12),
                Expanded(
                  flex: 43,
                  child: HomeTarget(
                    rows: rows,
                    options: options,
                    now: home.now,
                    compact: true,
                  ),
                ),
                Expanded(
                  flex: 57,
                  child: Center(
                    child: HomeMuscles(
                      rows: rows,
                      data: data,
                      figure: figure,
                      height: height,
                    ),
                  ),
                ),
              ],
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
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 54)),
                  onPressed: onTrain,
                  icon: const Icon(Icons.play_arrow_rounded, size: 26),
                  label: Text(
                    last == null ? '开始训练' : '继续训练',
                    style: GymDesign.title,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget metric(
    BuildContext context,
    String label,
    String value, {
    String? unit,
    double size = 23,
  }) => Expanded(
    child: Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 14,
                ),
              ),
            ),
            const SizedBox(height: 3),
            SizedBox(
              height: 31,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      value,
                      style: TextStyle(
                        fontFamily: trainingNumberFont,
                        fontWeight: FontWeight.w800,
                        fontSize: size,
                        height: 1.1,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    if (unit != null)
                      Text(
                        ' $unit',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          height: 1.1,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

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
          rows: valid,
          figure: figure,
          options: data.options,
        ),
      ),
    );
  }

  Widget day(BuildContext context, DateTime date) {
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
                  fontSize: 13,
                ),
              ),
            ),
            Container(
              margin: const EdgeInsets.symmetric(vertical: 3),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: today ? Theme.of(context).colorScheme.primary : null,
                borderRadius: BorderRadius.circular(14),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${date.day}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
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
