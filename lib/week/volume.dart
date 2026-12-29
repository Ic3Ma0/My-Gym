import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../brand_theme.dart' show trainingNumberFont;
import '../design_system.dart';
import '../session_report.dart';
import '../training_log.dart';
import '../training_log_recovery.dart';
import '../workout.dart';
import 'history_day.dart';
import 'history_undo.dart';
import 'report.dart';
import 'style.dart';

typedef SaveHistory = Future<List<TrainingSet>> Function(
  List<TrainingSet> original,
  List<TrainingSet> next,
);

class WeekVolume extends StatelessWidget {
  const WeekVolume({
    super.key,
    required this.history,
    required this.start,
    required this.source,
    required this.undo,
    this.save,
  });
  final List<TrainingSet> source;
  final HistoryUndo undo;
  final SaveHistory? save;
  final ReportHistory history;
  final DateTime start;

  List<TrainingSet> sets(DateTime day) => history.days[day] ?? const [];
  String format(double kg) {
    final value = history.options.pounds
        ? history.options.weight(kg)
        : kg.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    return value.replaceAllMapped(
      RegExp(r'\d(?=(\d{3})+(?:\.|$))'),
      (m) => '${m[0]},',
    );
  }

  String amount(double kg) => '${format(kg)} ${history.options.unit}';

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final days = [for (var i = 0; i < 7; i++) shiftDay(start, i)];
    final past = days.where((d) => !d.isAfter(history.today)).toList();
    final bars = days.map((d) => loadVolume(sets(d))).toList();
    final peak = bars.reduce(max);
    final value = loadVolume(past.expand(sets));
    final previous = past.map((d) => shiftDay(d, -7)).expand(sets).toList();
    final base = loadVolume(previous);
    final String comparison;
    if (base == 0) {
      comparison = previous.isEmpty ? '上周同期无记录' : '上周同期容量为 0';
    } else {
      final delta = ((value - base) / base * 100).toStringAsFixed(1);
      final change = delta == '-0.0' ? '0.0' : delta;
      comparison =
          '较上周同期 ${value > base && change != "0.0" ? "+" : ""}$change%';
    }
    final caption = TextStyle(
      fontSize: 12,
      height: 1.35,
      color: c.onSurfaceVariant,
    );
    String period(int offset) {
      final first = shiftDay(start, offset);
      final last = shiftDay(past.last, offset);
      if (first == last) return shortDate(first);
      return '${shortDate(first)}–${first.month == last.month ? last.day : shortDate(last)}';
    }

    final compact = MediaQuery.sizeOf(context).width <= 360;
    Widget dated(String label, int offset) {
      final parts = [
        Text(label, style: caption),
        Text(period(offset), style: caption),
      ];
      if (compact || MediaQuery.textScalerOf(context).scale(12) > 14) {
        return Wrap(spacing: 6, children: parts);
      }
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(spacing: 6, children: parts),
      );
    }

    final metrics = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        dated('自然周容量 · ${history.options.unit}', 0),
        scaled(
          format(value),
          alignment: Alignment.centerLeft,
          style: const TextStyle(
            fontFamily: trainingNumberFont,
            fontSize: 25,
            fontWeight: FontWeight.w800,
            height: 1.12,
          ),
        ),
        dated(comparison, -7),
      ],
    );
    final chart = ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final v in bars)
            Flexible(
              child: Container(
                width: 9,
                height: v == 0 ? 3 : max(3, 41 * v / peak),
                decoration: BoxDecoration(
                  color: v == 0
                      ? c.onSurface.withValues(alpha: .18)
                      : c.onSurface,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
        ],
      ),
    );
    final action = Text(
      '按天看 ›',
      style: TextStyle(
        color: gold(context),
        fontSize: compact ? 13 : 14,
        fontWeight: FontWeight.w600,
      ),
    );
    return reportCard(
      context,
      overview: true,
      padding: EdgeInsets.symmetric(horizontal: compact ? 11 : 15, vertical: 8),
      onTap: () => open(context),
      LayoutBuilder(
        builder: (context, box) {
          if (MediaQuery.textScalerOf(context).scale(260) > box.maxWidth) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                metrics,
                Row(
                  children: [
                    Flexible(child: chart),
                    Flexible(child: action),
                  ],
                ),
              ],
            );
          }
          return Row(
            children: [
              Expanded(flex: 5, child: metrics),
              Expanded(flex: 4, child: chart),
              SizedBox(width: compact ? 8 : 20),
              action,
            ],
          );
        },
      ),
    );
  }

  Future<void> open(BuildContext context, {DateTime? initial}) {
    final days = [
      for (var i = 0; i < 7; i++)
        if (!shiftDay(start, i).isAfter(history.today)) shiftDay(start, i),
    ];
    DateTime? selected = initial;
    var current = history;
    var snapshot = source;
    var busy = false;
    HistoryDeletion? restored;
    String? error;
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      sheetAnimationStyle: GymDesign.sheetMotion(context),
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          final day = selected;
          void close() {
            if (!busy) Navigator.pop(context);
          }

          Future<void> commit(
            List<TrainingSet> next, {
            HistoryDeletion? deletion,
            HistoryDeletion? restore,
          }) async {
            if (busy || save == null) return;
            update(() {
              busy = true;
              error = null;
            });
            try {
              snapshot = await save!(snapshot, next);
              if (deletion != null) undo.remember(deletion, saved: snapshot);
              if (restore != null) {
                undo.forget(restore);
                restored = restore;
              }
              current = ReportHistory(
                snapshot,
                history.now,
                history.options,
                history.figure,
              );
            } on RestoredCorrection {
              error = '保存失败，已保留原记录';
            } catch (_) {
              error = '保存失败，请重新打开核对记录';
            }
            if (context.mounted) update(() => busy = false);
          }

          void back() {
            if (busy) return;
            if (day == null || initial != null) {
              close();
              return;
            }
            update(() {
              selected = null;
              error = null;
            });
          }

          return PopScope(
            canPop: !busy && (day == null || initial != null),
            onPopInvokedWithResult: (popped, _) {
              if (!popped) back();
            },
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: back,
                        child: Text(
                          '‹ 返回',
                          style: TextStyle(color: gold(context)),
                        ),
                      ),
                      Flexible(
                        child: scaled(
                          day == null
                              ? '按天看容量'
                              : '${shortDate(day)} ${weekday(day)}',
                          style: heading,
                        ),
                      ),
                      TextButton(
                        onPressed: close,
                        child: Text(
                          '关闭',
                          style: TextStyle(color: gold(context)),
                        ),
                      ),
                    ],
                  ),
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  Flexible(
                    child: SingleChildScrollView(
                      key: PageStorageKey(day ?? 'volume'),
                      padding: EdgeInsets.symmetric(
                        horizontal: MediaQuery.sizeOf(context).width <= 360
                            ? 9
                            : 14,
                        vertical: 10,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: day == null
                            ? daily(
                                context,
                                days,
                                current,
                                (d) => update(() => selected = d),
                              )
                            : [
                                AbsorbPointer(
                                  absorbing: busy,
                                  child: HistoryDay(
                                    day: day,
                                    history: current,
                                    source: snapshot,
                                    amount: format,
                                    commit: commit,
                                    restored: restored,
                                  ),
                                ),
                              ],
                      ),
                    ),
                  ),
                  if (day != null)
                    HistoryUndoSlot(
                      undo: undo,
                      day: day,
                      onUndo: busy
                          ? null
                          : (entry) {
                              if (!busy) {
                                commit(entry.restore(snapshot), restore: entry);
                              }
                            },
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget pair(String label, String value, {TextStyle? style}) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 8,
    children: [
      Text(label, style: style),
      Text(value, style: style),
    ],
  );

  List<Widget> daily(
    BuildContext context,
    List<DateTime> days,
    ReportHistory report,
    ValueChanged<DateTime> select,
  ) {
    List<TrainingSet> rows(DateTime day) => report.days[day] ?? const [];
    final value = loadVolume(days.expand(rows));
    final base = loadVolume(days.expand((d) => rows(shiftDay(d, -7))));
    String range(int offset) =>
        '${shortDate(shiftDay(days.first, offset))} – ${shortDate(shiftDay(days.last, offset))}';
    final caption = TextStyle(
      fontSize: 13,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return [
      reportCard(
        context,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            pair(range(0), amount(value), style: heading),
            const SizedBox(height: 14),
            Text('上周同期 ${range(-7)}　${amount(base)}', style: caption),
          ],
        ),
      ),
      const SizedBox(height: 10),
      reportCard(
        context,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        Column(
          children: [
            for (final day in days) ...[
              if (day != days.first) const Divider(height: 1),
              InkWell(
                onTap: () => select(day),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: dayRow(context, day, caption, rows(day)),
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 10),
      Text('容量为每组负重 × 次数之和，不计辅助重量。', style: caption),
    ];
  }

  Widget dayRow(
    BuildContext context,
    DateTime day,
    TextStyle caption,
    List<TrainingSet> rows,
  ) {
    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${shortDate(day)} ${weekday(day)}'),
        Text(
          rows.isEmpty
              ? '休息日'
              : '${Workout.group(rows).length} 场 · ${rows.length} 组',
          style: caption,
        ),
      ],
    );
    final total = Text(amount(loadVolume(rows)), textAlign: TextAlign.end);
    return LayoutBuilder(
      builder: (context, box) {
        final stack =
            MediaQuery.textScalerOf(context).scale(260) > box.maxWidth;
        return Row(
          children: [
            if (stack)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [summary, total],
                ),
              )
            else ...[
              Expanded(child: summary),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth * .42),
                child: total,
              ),
            ],
            const Icon(Icons.chevron_right, size: 17),
          ],
        );
      },
    );
  }
}
