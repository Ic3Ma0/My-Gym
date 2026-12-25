import 'package:material_ui/material_ui.dart';

import 'week/day.dart';
import 'week/report.dart';
import 'week/style.dart';

export 'week/day.dart';

List<DateTime?> _cells(DateTime month) {
  final first = DateTime(month.year, month.month);
  return [
    for (var i = 1; i < first.weekday; i++) null,
    for (var d = 1; d <= DateTime(month.year, month.month + 1, 0).day; d++)
      shiftDay(first, d - 1),
  ];
}

class MonthDots extends StatelessWidget {
  const MonthDots({
    super.key,
    required this.history,
    required this.month,
    required this.onTap,
  });
  final ReportHistory history;
  final DateTime month;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final cells = _cells(month);
    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        scaled(
          monthName(month),
          style: heading,
          alignment: Alignment.centerLeft,
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('累计训练', style: TextStyle(fontSize: 14)),
            Text(
              '${history.trainedIn(month).length} 天',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            Flexible(
              child: Text(
                '查看月历',
                style: TextStyle(
                  color: gold(context),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
            Icon(Icons.chevron_right, color: gold(context), size: 17),
          ],
        ),
      ],
    );
    final compact = MediaQuery.sizeOf(context).width <= 360;
    final dots = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: compact || cells.length > 35 ? 116 : 140,
      ),
      child: GridView.count(
        shrinkWrap: true,
        primary: false,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        crossAxisCount: 7,
        children: [
          for (final day in cells)
            Padding(
              padding: const EdgeInsets.all(3),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  color: day == null
                      ? Colors.transparent
                      : history.days.containsKey(day)
                      ? c.tertiary
                      : c.surfaceContainerHigh,
                ),
              ),
            ),
        ],
      ),
    );
    return Semantics(
      button: true,
      label: '训练月历',
      child: reportCard(
        context,
        overview: true,
        onTap: onTap,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 9 : 13,
          vertical: 12,
        ),
        LayoutBuilder(
          builder: (context, box) {
            if (box.maxWidth <
                (compact ? 124 : 148) +
                    MediaQuery.textScalerOf(context).scale(134)) {
              return Column(
                children: [summary, const SizedBox(height: 12), dots],
              );
            }
            return Row(
              children: [
                Expanded(child: summary),
                dots,
              ],
            );
          },
        ),
      ),
    );
  }
}

class TrainingCalendar extends StatefulWidget {
  const TrainingCalendar({
    super.key,
    required this.initial,
    required this.history,
  });
  final DateTime initial;
  final ReportHistory history;
  @override
  State<TrainingCalendar> createState() => _TrainingCalendarState();
}

class _TrainingCalendarState extends State<TrainingCalendar> {
  ReportHistory get h => widget.history;
  late DateTime month = DateTime(widget.initial.year, widget.initial.month);
  late DateTime selected = h.trainedIn(month).lastOrNull ?? widget.initial;
  void move(int n) => setState(() {
    month = DateTime(month.year, month.month + n);
    selected = h.trainedIn(month).lastOrNull ?? month;
  });
  @override
  Widget build(BuildContext context) {
    final latest = DateTime(h.today.year, h.today.month);
    final days = h.trainedIn(month);
    final count = days.fold(0, (n, d) => n + h.days[d]!.length);
    final focus = h.focus(selected);
    final minutes = h.minutes(selected, 1);
    final best = h.bests[selected];
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: scaled('训练月历', style: heading),
        actions: [
          TextButton(
            onPressed: () => setState(() {
              month = latest;
              selected = h.today;
            }),
            child: const Text('今天'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            reportCard(
              context,
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
              Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: '上个月',
                        onPressed: () => move(-1),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Expanded(child: scaled(monthName(month), style: heading)),
                      IconButton(
                        tooltip: '下个月',
                        onPressed: month == latest ? null : () => move(1),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      for (final w in '一二三四五六日'.split(''))
                        Expanded(
                          child: scaled(
                            '周$w',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GridView.count(
                    primary: false,
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 7,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                    mainAxisExtent: (MediaQuery.sizeOf(context).width * .165)
                        .clamp(62.0, 82.0),
                    children: [
                      for (final d in _cells(month))
                        if (d == null)
                          const SizedBox.shrink()
                        else
                          dayTile(
                            h,
                            d,
                            calendar: true,
                            selected: d == selected,
                            onTap: () => setState(() => selected = d),
                          ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '训练 ${days.length} 天 · $count 组',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: scaled(
                    '${selected.month} 月 ${selected.day} 日',
                    alignment: Alignment.centerLeft,
                    style: heading,
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, selected),
                  child: Text('查看这周 ›', style: TextStyle(color: gold(context))),
                ),
              ],
            ),
            reportCard(
              context,
              onTap: () => showTrainingDay(context, selected, h),
              Row(
                children: [
                  Column(
                    children: [
                      Text(
                        weekday(selected),
                        style: const TextStyle(fontSize: 11),
                      ),
                      Text('${selected.day}', style: heading),
                    ],
                  ),
                  const SizedBox(width: 8),
                  if (focus.exercise case final name?) ...[
                    thumbnail(context, name, h.figure),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            focus.label,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '${h.days[selected]!.length} 组${minutes == '—' ? '' : ' · $minutes 分钟'}',
                            style: const TextStyle(fontSize: 13),
                          ),
                          if (best != null)
                            Text(
                              '${h.options.weight(best.values.reduce((a, b) => a > b ? a : b))} ${h.options.unit} 新高',
                              style: TextStyle(
                                fontSize: 12,
                                color: gold(context),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ] else
                    const Expanded(child: Text('当天没有训练记录')),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
