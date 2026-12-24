import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../design_system.dart';
import '../session_report.dart';
import '../training_log.dart';
import '../workout.dart';
import 'report.dart';
import 'style.dart';

class WeekVolume extends StatelessWidget {
  const WeekVolume({super.key, required this.history, required this.start});
  final ReportHistory history;
  final DateTime start;

  List<TrainingSet> sets(DateTime day) => history.days[day] ?? const [];
  String format(double kg) => history.options
      .weight(kg)
      .replaceAllMapped(RegExp(r'\d(?=(\d{3})+(?:\.|$))'), (m) => '${m[0]},');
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
    final metrics = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('本周容量 · ${history.options.unit}', style: caption),
        scaled(
          format(value),
          alignment: Alignment.centerLeft,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            height: 1.3,
          ),
        ),
        scaled(comparison, style: caption, alignment: Alignment.centerLeft),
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
      style: TextStyle(color: gold(context), fontWeight: FontWeight.w600),
    );
    return reportCard(
      context,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
      onTap: () => open(context, past, value, base),
      LayoutBuilder(
        builder: (context, box) {
          if (MediaQuery.textScalerOf(context).scale(290) > box.maxWidth) {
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
              const SizedBox(width: 20),
              action,
            ],
          );
        },
      ),
    );
  }

  Future<void> open(
    BuildContext context,
    List<DateTime> days,
    double value,
    double base,
  ) {
    DateTime? selected;
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      sheetAnimationStyle: GymDesign.sheetMotion(context),
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          final day = selected;
          void close() => Navigator.pop(context);
          void back() => day == null ? close() : update(() => selected = null);
          return PopScope(
            canPop: day == null,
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
                  Flexible(
                    child: SingleChildScrollView(
                      key: PageStorageKey(day ?? 'volume'),
                      padding: const EdgeInsets.fromLTRB(15, 10, 15, 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: day == null
                            ? daily(
                                context,
                                days,
                                value,
                                base,
                                (d) => update(() => selected = d),
                              )
                            : details(context, day),
                      ),
                    ),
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
    double value,
    double base,
    ValueChanged<DateTime> select,
  ) {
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
                  child: dayRow(context, day, caption),
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 10),
      Text('容量为每组重量 × 次数之和。', style: caption),
    ];
  }

  Widget dayRow(BuildContext context, DateTime day, TextStyle caption) {
    final rows = sets(day);
    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${shortDate(day)}　${rows.length} 组'),
        Text(
          rows.isEmpty ? '休息' : displayExercises(rows).join('、'),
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

  List<Widget> details(BuildContext context, DateTime day) {
    final rows = sets(day);
    if (rows.isEmpty) return [const Text('当天没有训练记录')];
    final groups = {
      for (final name in displayExercises(rows)) name: <TrainingSet>[],
    };
    for (final row in rows) {
      groups[row.exercise]!.add(row);
    }
    final options = history.options;
    final time = history
        .elapsedParts(day, 1)
        .map((p) => '${p.$1} ${p.$2}'.trim())
        .join(' ');
    return [
      Text('${rows.length} 组 · ${amount(loadVolume(rows))} · $time'),
      for (final entry in groups.entries) ...[
        const SizedBox(height: 10),
        reportCard(
          context,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              pair(entry.key, amount(loadVolume(entry.value)), style: heading),
              for (final (i, set) in entry.value.indexed) ...[
                if (i > 0) const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: pair(
                    '第 ${i + 1} 组',
                    '${options.weight(set.kg)} ${options.unit} × ${set.reps} 次',
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ];
  }
}
