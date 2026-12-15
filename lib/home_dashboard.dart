import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'figure_picker.dart';
import 'home_overview.dart';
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      spacing: 16,
      children: [
        header,
        LayoutBuilder(
          builder: (_, size) {
            // Reserve space for the summary at the actual label text scale.
            final labelWidth = (MediaQuery.textScalerOf(context).scale(13) * 8)
                .clamp(102.0, 144.0);
            final mapWidth = (size.maxWidth - labelWidth).clamp(
              0.0,
              size.maxWidth * .71,
            );
            // BodyMap uses two .412 aspect ratios and 8 px of horizontal padding.
            final height = ((mapWidth - 8) / .824).clamp(0.0, 354.0);
            return Row(
              children: [
                Expanded(
                  child: Semantics(
                    label: summary,
                    button: true,
                    onTap: onWeek,
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: onWeek,
                      borderRadius: BorderRadius.circular(16),
                      child: Column(
                        spacing: 8,
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '近 7 天',
                            style: TextStyle(
                              color: mutedText,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  '${home.sessions}',
                                  style: const TextStyle(
                                    fontFamily: trainingNumberFont,
                                    fontSize: 68,
                                    height: 1.15,
                                    fontWeight: FontWeight.w800,
                                    color: bodyWhite,
                                  ),
                                ),
                                const Text(
                                  ' 次训练',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (status != null)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                status,
                                style: const TextStyle(
                                  color: mutedText,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                HomeMuscles(
                  rows: rows,
                  data: data,
                  figure: figure,
                  height: height,
                ),
              ],
            );
          },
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
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (last != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  '${last.exercise}  ·  ${options.weight(last.kg)} ${options.unit} × ${last.reps} 次',
                  textAlign: TextAlign.center,
                ),
              ),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 54)),
              onPressed: onTrain,
              icon: const Icon(Icons.play_arrow_rounded, size: 26),
              label: Text(
                last == null ? '开始训练' : '继续训练',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ],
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
        builder: (_) => SafeArea(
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
            Text(
              today ? '今天' : weekday,
              style: TextStyle(
                color: today ? bodyWhite : mutedText,
                fontSize: 12,
              ),
            ),
            Container(
              margin: const EdgeInsets.symmetric(vertical: 3),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: today ? controlFill : null,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                '${date.day}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: today
                      ? inkBlack
                      : count > 0
                      ? bodyWhite
                      : mutedText,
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
                          color: count > 0 ? gold : raisedPanel,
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
