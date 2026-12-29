import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'design_system.dart';
import 'figure_picker.dart';
import 'gym_equipment.dart';
import 'home_metrics.dart';
import 'home_overview.dart';
import 'home_trend.dart';
import 'session_report.dart';
import 'training_calendar.dart';
import 'training_log.dart';
import 'training_overview.dart';
import 'week/report.dart';
import 'workout.dart';
import 'workout_summary.dart';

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
    this.onExercise,
  });

  final Widget header;
  final HomeOverview home;
  final List<TrainingSet> rows;
  final TrainingOverview data;
  final DemoFigure figure;
  final VoidCallback? onTrain;
  final VoidCallback onWeek;
  final ValueChanged<String>? onExercise;

  @override
  Widget build(BuildContext context) {
    final active = home.active != null;
    final latest = home.latest;
    final today = latest != null && trainingDay(latest.time) == data.today;
    return LayoutBuilder(
      builder: (context, box) {
        final compact = box.minHeight < 560;
        final gap = compact ? 6.0 : (box.minHeight * .023).clamp(12.0, 18.0);
        final large = MediaQuery.textScalerOf(context).scale(14) > 18;
        final showVolume = latest != null && (!today || home.hasTrend);
        final train = FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: Size(0, compact ? 48 : 56),
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          onPressed: onTrain,
          icon: const Icon(Icons.play_arrow_rounded, size: 26),
          label: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(active ? '继续训练' : '开始训练', style: GymDesign.title),
          ),
        );
        return IntrinsicHeight(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: gap,
            children: [
              header,
              Row(
                children: [
                  for (var i = 6; i >= 0; i--)
                    Expanded(child: day(context, shiftDay(data.today, -i))),
                ],
              ),
              Expanded(
                child: latest == null
                    ? SizedBox(
                        height: large
                            ? 310
                            : compact
                            ? 172
                            : 228,
                        child: intro(context),
                      )
                    : showVolume
                    ? volume(context)
                    : recent(context, latest),
              ),
              if (latest != null)
                totals(context, compact, showVolume && home.allWithinWeek),
              if (today && !active)
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: Size(0, compact ? 48 : 56),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: () => openDay(context, data.today),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('查看成绩单'),
                        ),
                      ),
                    ),
                    Expanded(child: train),
                  ],
                )
              else
                train,
            ],
          ),
        );
      },
    );
  }

  Widget equipment(BuildContext context, String? name, double width) {
    final exercise = name == null ? null : data.options.entry(name);
    final image = name == null
        ? 'barbell'
        : exercise == null
        ? null
        : equipmentImage(exercise);
    if (image == null) return const Icon(Icons.fitness_center, size: 56);
    final art = Image.asset(
      image.startsWith('extra-') ||
              const {'flat-bench', 'pull-up-bar', 'squat-rack'}.contains(image)
          ? 'assets/equipment-clay/list/$image.webp'
          : 'assets/equipment-clay/$image.png',
      width: width,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => const Icon(Icons.fitness_center, size: 56),
    );
    if (Theme.of(context).brightness == Brightness.light) return art;
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix([
        1.9,
        0,
        0,
        0,
        0,
        0,
        1.9,
        0,
        0,
        0,
        0,
        0,
        1.9,
        0,
        0,
        0,
        0,
        0,
        1,
        0,
      ]),
      child: art,
    );
  }

  Widget intro(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: equipment(context, null, 190)),
        const Text(
          '从第一个动作开始',
          style: GymDesign.heading,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 10),
        Text(
          '记下第一组，就能在这里看到训练总览。',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );

  Widget panelCard(
    BuildContext context,
    VoidCallback? onTap,
    List<Widget> children, {
    bool compact = false,
  }) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: MediaQuery.sizeOf(context).width < 360 ? 14 : 20,
            vertical: compact ? 6 : 18,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
  }

  Widget heading(
    BuildContext context,
    String title,
    String action, {
    bool active = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    final color = active ? colors.tertiary : colors.onSurfaceVariant;
    return Row(
      spacing: 6,
      children: [
        Expanded(
          flex: 3,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(title, style: GymDesign.title),
          ),
        ),
        Expanded(
          flex: 2,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  action,
                  style: TextStyle(color: color, fontWeight: FontWeight.w600),
                ),
                Icon(Icons.chevron_right, size: 20, color: color),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String get range =>
      '${shortDate(shiftDay(data.today, -6))}–${shortDate(data.today)}';

  Widget challenge(
    BuildContext context,
    LiftReport report, {
    bool showName = false,
  }) {
    final options = data.options;
    final last = report.sets.last;
    final next = report.next!;
    final goal = last.targetSets ?? 3;
    final target = sessionTarget(report.sets, options, next.kg, goal);
    final working = report.working(report.sets);
    final high = options.goal.high;
    final done = working.fold<int>(0, (sum, s) => sum + s.reps.clamp(0, high));
    final total = (working.length > goal ? working.length : goal) * high;
    final colors = Theme.of(context).colorScheme;
    final progress = Text(switch (next.status) {
      '回调' => '建议回调',
      '可加重' => '已达标 · 可加重',
      '可减少辅助' => '已达标 · 可减少辅助',
      '可增加辅助' => '可增加辅助',
      '可尝试自重' => '可尝试自重',
      _ when last.assisted => '减少辅助进度 $done/$total',
      _ => '加重进度 $done/$total',
    }, style: TextStyle(color: colors.tertiary, fontWeight: FontWeight.w600));
    return InkWell(
      onTap: onExercise == null ? onTrain : () => onExercise!(report.name),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            if (showName)
              Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    report.name,
                    style: GymDesign.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (last.kg > 0 && !last.bodyweightPullUp) progress,
                ],
              ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '下次 $target',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const Icon(Icons.chevron_right, size: 20),
              ],
            ),
            if (!showName && last.kg > 0 && !last.bodyweightPullUp) progress,
          ],
        ),
      ),
    );
  }

  Widget recent(BuildContext context, TrainingSet last) {
    final active = home.active != null;
    final count = data.setsPerDay[data.today];
    return panelCard(
      context,
      active ? onTrain : () => openDay(context, data.today),
      [
        heading(context, '今日训练', active ? '进行中' : '已结束', active: active),
        Expanded(
          child: SizedBox(
            height: 28,
            child: Center(child: equipment(context, last.exercise, 166)),
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(last.exercise, style: GymDesign.heading),
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            active
                ? '${last.result(data.options.weight(last.kg), data.options.unit)}　·　已完成 $count 组'
                : '今日已完成 $count 组',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        if (home.challenge case final report?) challenge(context, report),
      ],
      compact: MediaQuery.sizeOf(context).height <= 640,
    );
  }

  Widget volume(BuildContext context) {
    final short = MediaQuery.sizeOf(context).height <= 640;
    final trend = HomeTrend(home, data.options);
    final colors = Theme.of(context).colorScheme;
    return panelCard(
      context,
      home.hasTrend ? () => trend.open(context, onWeek) : onWeek,
      [
        Semantics(
          label: '近 7 天 ${home.sessions} 次训练，${data.setsPerDay.length} 天有记录',
          child: heading(
            context,
            '近 7 天训练容量',
            home.hasTrend ? '近 6 周' : '一周训练',
          ),
        ),
        SizedBox(
          height: MediaQuery.textScalerOf(context)
              .scale(short ? 44 : 58)
              .clamp(44, 82),
          child: Row(
            spacing: 10,
            children: [
              Expanded(
                flex: 55,
                child: number(
                  home.metrics.volumeText(data.options),
                  data.options.unit,
                  50,
                ),
              ),
              Expanded(
                flex: 45,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          range,
                          style: TextStyle(color: colors.onSurfaceVariant),
                        ),
                      ),
                    ),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          home.hasTrend
                              ? home.comparison
                              : '${home.sessions} 场训练',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: colors.tertiary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (home.hasTrend)
          Expanded(
            child: SizedBox(height: short ? 42 : 80, child: trend),
          )
        else
          Expanded(
            child: SizedBox(
              height: 28,
              child: Center(
                child: equipment(context, home.latest!.exercise, 130),
              ),
            ),
          ),
        if (home.challenge case final report?)
          challenge(context, report, showName: true)
        else if (!home.hasTrend)
          Text(
            '最近 · ${home.latest!.exercise}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
      ],
      compact: short,
    );
  }

  Widget number(String value, String unit, double size, {int? hours}) =>
      FittedBox(
        alignment: Alignment.centerLeft,
        fit: BoxFit.scaleDown,
        child: Text.rich(
          TextSpan(
            children: [
              if (hours != null) ...[
                TextSpan(
                  text: '$hours',
                  style: TextStyle(
                    fontSize: size,
                    fontFamily: trainingNumberFont,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const TextSpan(
                  text: ' 小时 ',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ],
              TextSpan(
                text: value,
                style: TextStyle(
                  fontSize: size,
                  fontFamily: trainingNumberFont,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              if (unit.isNotEmpty)
                TextSpan(
                  text: ' $unit',
                  style: TextStyle(
                    fontSize: size > 30 ? 15 : 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
      );

  Widget totals(BuildContext context, bool compact, bool sameWindow) {
    final colors = Theme.of(context).colorScheme;
    final time = home.totalTime;
    final duration = time.duration;
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    final (value, unit) = duration == Duration.zero
        ? ('—', '')
        : hours == 0
        ? (minutes == 0 ? '<1' : '$minutes', '分钟')
        : minutes == 0
        ? ('$hours', '小时')
        : ('$minutes', '分');
    Widget metric(
      IconData icon,
      String label,
      String value,
      String unit,
      int flex, {
      int? leadingHours,
    }) => Expanded(
      flex: flex,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: colors.tertiary),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: compact ? 4 : 10),
          SizedBox(
            height: 32,
            child: number(value, unit, 26, hours: leadingHours),
          ),
        ],
      ),
    );
    final divider = VerticalDivider(
      width: 20,
      thickness: 1,
      color: colors.outlineVariant,
    );
    return panelCard(
      context,
      () => Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => TrainingCalendar(
            initial: trainingDay(home.latest!.time),
            history: ReportHistory(rows, home.now, data.options, figure),
          ),
        ),
      ),
      [
        heading(context, '累计训练', '全部记录'),
        SizedBox(height: compact ? 4 : 20),
        IntrinsicHeight(
          child: Row(
            children: [
              metric(
                Icons.calendar_today_outlined,
                '天数',
                '${home.totalDays}',
                '天',
                26,
              ),
              divider,
              metric(
                Icons.schedule,
                time.estimated && duration > Duration.zero ? '估算时长' : '时长',
                value,
                unit,
                32,
                leadingHours: hours > 0 && minutes > 0 ? hours : null,
              ),
              divider,
              if (sameWindow)
                metric(
                  Icons.fitness_center,
                  '总组数',
                  '${data.setsPerDay.values.fold<int>(0, (a, b) => a + b)}',
                  '组',
                  42,
                )
              else
                metric(
                  Icons.fitness_center,
                  home.allWithinWeek ? range : '总重量',
                  formattedVolume(home.totalVolume, data.options),
                  data.options.unit,
                  42,
                ),
            ],
          ),
        ),
      ],
      compact: compact,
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: FittedBox(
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
