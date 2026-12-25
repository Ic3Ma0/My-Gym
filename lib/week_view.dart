import 'package:material_ui/material_ui.dart';

import 'week/report.dart';
import 'week/history_undo.dart';
import 'week/volume.dart';
import 'week/style.dart';
import 'week/muscles.dart';

import 'brand_theme.dart';
import 'figure_picker.dart';
import 'muscle_map.dart';
import 'training_log.dart';
import 'training_overview.dart';
import 'training_calendar.dart';
import 'training_history.dart';
import 'workout.dart';

class WeekView extends StatefulWidget {
  const WeekView({
    super.key,
    this.viewportHeight,
    this.header,
    this.showHomeDuration = false,
    this.save,
    this.undo,
    required this.rows,
    required this.data,
    required this.figure,
    required this.options,
    required this.onTrainMuscle,
  });
  final double? viewportHeight;
  final Widget? header;
  final bool showHomeDuration;
  final SaveHistory? save;
  final HistoryUndo? undo;
  final List<TrainingSet> rows;
  final TrainingOverview data;
  final DemoFigure figure;
  final GymOptions options;
  final ValueChanged<Muscle> onTrainMuscle;
  @override
  State<WeekView> createState() => _WeekViewState();
}

class _WeekViewState extends State<WeekView>
    with SingleTickerProviderStateMixin {
  HistoryUndo? _localUndo;
  int weeksAgo = 0;
  late final offset = AnimationController(
    vsync: this,
    lowerBound: -1,
    upperBound: 1,
    value: 0,
  );

  @override
  void dispose() {
    _localUndo?.dispose();
    offset.dispose();
    super.dispose();
  }

  void settle(double velocity, {bool cancelled = false}) {
    final dx = offset.value;
    if (dx == 0) return;
    final advance =
        dx.abs() > .26 || (velocity.abs() > 450 && velocity.sign == dx.sign);
    final delta = !cancelled && advance ? dx.sign.toInt() : 0;
    offset
        .animateTo(
          delta.toDouble(),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
        )
        .then((_) {
          if (!mounted) return;
          setState(() => weeksAgo += delta);
          offset.value = 0;
        });
  }

  Future<void> calendar(ReportHistory history, DateTime initial) async {
    final picked = await Navigator.push<DateTime>(
      context,
      MaterialPageRoute(
        builder: (_) => TrainingCalendar(initial: initial, history: history),
      ),
    );
    if (!mounted || picked == null) return;
    setState(() => weeksAgo = weeksBefore(widget.data.today, picked));
    Scrollable.maybeOf(context)?.position.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final records = ReportHistory(
      widget.rows,
      widget.data.now,
      widget.options,
      widget.figure,
    );
    // WeekView lives in a vertical ListView. Let that list measure the active
    // week; only build the adjacent week while the horizontal drag is visible.
    final pages = <int, Widget>{};
    Widget page(int index) =>
        pages.putIfAbsent(index, () => week(index, records));
    final weekPages = LayoutBuilder(
      builder: (context, box) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) => offset.stop(),
        onHorizontalDragUpdate: (d) {
          offset.value = (offset.value + d.delta.dx / box.maxWidth).clamp(
            weeksAgo == 0 ? 0.0 : -1.0,
            1.0,
          );
        },
        onHorizontalDragEnd: (d) => settle(d.primaryVelocity ?? 0),
        onHorizontalDragCancel: () {
          if (!offset.isAnimating) settle(0, cancelled: true);
        },
        child: AnimatedBuilder(
          animation: offset,
          builder: (_, child) {
            final dx = offset.value;
            return ClipRect(
              child: Stack(
                children: [
                  IgnorePointer(
                    ignoring: dx != 0,
                    child: FractionalTranslation(
                      translation: Offset(dx, 0),
                      child: page(weeksAgo),
                    ),
                  ),
                  if (dx != 0)
                    Positioned(
                      top: 0,
                      left: (dx - dx.sign) * box.maxWidth,
                      width: box.maxWidth,
                      child: IgnorePointer(
                        child: page(weeksAgo + dx.sign.toInt()),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
    if (widget.header == null) return weekPages;
    final end = weekEnd(records.today, weeksAgo);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: widget.header!),
            IconButton(
              tooltip: '训练月历',
              color: Theme.of(context).colorScheme.onSurface,
              style: IconButton.styleFrom(
                fixedSize: const Size.square(46),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.calendar_today_outlined, size: 22),
              onPressed: () =>
                  calendar(records, weeksAgo == 0 ? records.today : end),
            ),
          ],
        ),
        const SizedBox(height: 10),
        weekPages,
      ],
    );
  }

  Widget week(int index, ReportHistory h) {
    final end = weekEnd(h.today, index), start = shiftDay(end, -6);
    final days = List.generate(7, (i) => shiftDay(start, i));
    final timing = widget.showHomeDuration && index == 0
        ? h.duration(shiftDay(h.today, -6), 7)
        : null;
    final trained = days.where(h.days.containsKey).length;
    final rows = [for (final day in days) ...?h.days[day]];
    final month = index == 0 ? h.today : end;
    final c = Theme.of(context).colorScheme;
    final volume = WeekVolume(
      undo: widget.undo ?? (_localUndo ??= HistoryUndo()),
      history: h,
      start: start,
      source: widget.rows,
      save: widget.save,
    );
    void go(int n) => setState(() => weeksAgo = n);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Home covers the trailing seven days, independently of the calendar week.
        if (timing != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
            child: Text(
              '近 7 天${timing.label} ${timing.text}',
              style: TextStyle(color: c.onSurfaceVariant),
            ),
          ),
        reportCard(
          context,
          overview: true,
          padding: const EdgeInsets.fromLTRB(9, 0, 9, 5),
          Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: '上一周',
                    onPressed: () => go(index + 1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: TextButton(
                      onPressed: index == 0 ? null : () => go(0),
                      child: scaled(
                        '${shortDate(start)}   –   ${shortDate(end)}',
                        style: heading.copyWith(
                          color: c.onSurface,
                          fontFamily: brandFont,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '下一周',
                    onPressed: index == 0 ? null : () => go(index - 1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              Row(
                children: [
                  for (final day in days)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: dayTile(
                          h,
                          day,
                          onTap: () => volume.open(context, initial: day),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: '${rows.length} 组 · $trained 个训练日',
          child: volume,
        ),
        const SizedBox(height: 8),
        MuscleCard(
          // Reserve the header, overview, volume, month and gutters at
          // standard scale. Bigger text and shorter screens scroll naturally.
          rowHeight:
              (((widget.viewportHeight ?? 685) - 493) /
                      TrainingFocus.values.length)
                  .clamp(24.0, 36.0),
          history: h,
          stats: WeekMuscles(rows, h.options),
          onTrain: widget.onTrainMuscle,
        ),
        const SizedBox(height: 8),
        MonthDots(history: h, month: month, onTap: () => calendar(h, month)),
      ],
    );
  }
}
