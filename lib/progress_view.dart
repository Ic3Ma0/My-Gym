import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'design_system.dart';
import 'floor_header_type.dart';
import 'floor_header.dart';
import 'floor_focus_icon.dart';
import 'muscle_map.dart';
import 'gym_equipment.dart';
import 'figure_picker.dart';
import 'pose_demo.dart';
import 'exercise_catalog.dart';
import 'training_overview.dart';
import 'training_history.dart';
import 'training_log.dart';
import 'workout.dart';
import 'session_report.dart';

class ProgressView extends StatefulWidget {
  const ProgressView({
    super.key,
    required this.data,
    required this.figure,
    required this.options,
    required this.rows,
    required this.onTrain,
  });
  final TrainingOverview data;
  final DemoFigure figure;
  final GymOptions options;
  final List<TrainingSet> rows;
  final ValueChanged<String> onTrain;
  @override
  State<ProgressView> createState() => _ProgressViewState();
}

class _Trend {
  _Trend(this.name, this.visits, this.partialIds);

  final Set<String> partialIds;
  bool partial(int i) => partialIds.contains(visits[i].id);
  bool comparable(int a, int b) => !partial(a) && !partial(b);
  bool knownLoads(int a, int b) =>
      visits[a].sets.last.hasComparableLoad &&
      visits[b].sets.last.hasComparableLoad;
  bool get completeEndpoints => comparable(0, visits.length - 1);

  final String name;
  final List<Workout> visits;
  TrainingSet get latest => visits.last.sets.last;
  String get unit => latest.unit;
  bool get measured => unit != '次';
  late final days = [for (final v in visits) v.sets.last.time.toLocal()];
  late final weights = [for (final v in visits) v.sets.last.kg];
  late final counts = [
    for (final v in visits)
      measured
          ? v.sets.last.reps.toDouble()
          : totalReps(v.sets.where((s) => s.kg == v.sets.last.kg)).toDouble(),
  ];
  String conditions(int i, GymOptions options) {
    final sets = visits[i].sets.where((s) => s.kg == weights[i]).length;
    if (measured && weights[i] == 0) return '$sets 组 · 末组';
    final set = visits[i].sets.last;
    return '${set.loadLabel(options.weight(set.kg), options.unit)} · $sets 组';
  }

  late final delta = weights.last - weights.first;
  late final reps = completeEndpoints
      ? repChange(visits.first.sets, visits.last.sets)
      : null;
  bool get byReps =>
      measured || !latest.supportsLoad || reps != null && reps != 0;
  bool get improved =>
      completeEndpoints &&
      knownLoads(0, visits.length - 1) &&
      (latest.improvesLoad(weights.first) || (reps ?? 0) > 0);

  String change(GymOptions options) {
    if (!completeEndpoints) return '部分记录';
    if (visits.length == 1) return '仅 1 场';
    if (!knownLoads(0, visits.length - 1)) return '条件变化';
    if (byReps && reps != null) return '${signed(reps!)} $unit';
    if (measured) return '条件变化';
    if (latest.assisted && delta != 0) {
      return '辅助${delta < 0 ? "减少" : "增加"} ${options.weight(delta.abs())} ${options.unit}';
    }
    if (!latest.supportsLoad) return '条件变化';
    if (delta == 0) return reps == null ? '重量持平' : '持平';
    if (weights.first == 0) return '+${options.weight(delta)} ${options.unit}';
    final percent = delta / weights.first * 100;
    if (percent.abs() < .5) return delta > 0 ? '+<1%' : '−<1%';
    return '${signed(percent.round())}%';
  }
}

String _date(DateTime d) => '${d.month}/${d.day}';

String _visitTime(Workout visit) {
  final start = visit.start.toLocal();
  final end = visit.end.toLocal();
  String clock(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  if (trainingDay(start) != trainingDay(end)) {
    final endYear = start.year == end.year ? '' : '${end.year}/';
    return '${start.year}/${_date(start)} ${clock(start)} → $endYear${_date(end)} ${clock(end)}';
  }
  final last = visit.sets.last.time.toLocal();
  return '${last.year}/${_date(last)} · ${clock(last)}';
}

class _ProgressViewState extends State<ProgressView> {
  ProgressRange range = ProgressRange.eightWeeks;
  TrainingFocus? focus;
  bool only = false;
  final folded = <TrainingFocus?>{};
  final _focusScroll = ScrollController();

  @override
  void dispose() {
    _focusScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final rangeStyle = TextStyle(
      inherit: false,
      fontFamily: brandFont,
      fontFamilyFallback: const [
        'PingFang SC',
        'Noto Sans CJK SC',
        'sans-serif',
      ],
      fontSize: 16,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
      height: 1.25,
      color: colors.onSurface,
    );
    final rangeEm = MediaQuery.textScalerOf(context)
        .scale(rangeStyle.fontSize!);
    final now = widget.data.now.toLocal();
    final rows = range.select(widget.rows, now);
    final history = exerciseHistory(rows);
    // A session can cross the range boundary. Only missing sets of this
    // exercise affect its comparison, even when another lift started earlier.
    final cutoff = range.start(now);
    final partial = <String, Set<String>>{};
    if (cutoff != null) {
      final visibleIds = {for (final row in rows) workoutKey(row)};
      for (final row in widget.rows) {
        if (!row.time.isBefore(cutoff) || row.workout == null) continue;
        final id = workoutKey(row);
        if (visibleIds.contains(id)) (partial[row.exercise] ??= {}).add(id);
      }
    }
    final parts = {
      for (final e in history.entries)
        e.key: exerciseFocus(
          widget.options.recordedEntry(e.value.last.sets.last),
        ),
    };
    final groups = <TrainingFocus?, List<_Trend>>{};
    bool hasData = false;
    for (final e in history.entries) {
      final part = parts[e.key];
      if (focus != null && part != focus) continue;
      hasData = true;
      final trend = _Trend(e.key, e.value, partial[e.key] ?? const {});
      if (!only || trend.improved) (groups[part] ??= []).add(trend);
    }
    for (final members in groups.values) {
      members.sort((a, b) => b.days.last.compareTo(a.days.last));
    }
    final start =
        range.start(now) ??
        (rows.isEmpty
            ? null
            : rows
                  .map((s) => s.time.toLocal())
                  .reduce((a, b) => a.isBefore(b) ? a : b));
    final compact = MediaQuery.sizeOf(context).width < 360;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(colors),
        const SizedBox(height: 10),
        Wrap(
          runSpacing: 6,
          spacing: 6,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PopupMenuButton<ProgressRange>(
              tooltip: '选择统计范围',
              position: PopupMenuPosition.under,
              // Allow six full-width glyphs, including spaces in “近 3 个月”.
              constraints: BoxConstraints.tightFor(width: 58 + 6 * rangeEm),
              offset: const Offset(0, 4),
              color: colors.surfaceContainerLow,
              surfaceTintColor: Colors.transparent,
              elevation: 4,
              clipBehavior: Clip.antiAlias,
              menuPadding: const EdgeInsets.symmetric(vertical: 4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: colors.outlineVariant),
              ),
              onSelected: (value) => setState(() => range = value),
              itemBuilder: (_) => [
                for (final value in ProgressRange.values) ...[
                  if (value != ProgressRange.values.first)
                    PopupMenuDivider(
                      height: 1,
                      thickness: .75,
                      indent: 14,
                      endIndent: 14,
                      color: colors.outlineVariant,
                    ),
                  PopupMenuItem(
                    value: value,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Semantics(
                      checked: range == value,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 8,
                        children: [
                          SizedBox.square(
                            dimension: 18,
                            child: range == value
                                ? Icon(
                                    Icons.check_rounded,
                                    size: 18,
                                    color: colors.tertiary,
                                  )
                                : null,
                          ),
                          Flexible(child: Text(value.label, style: rangeStyle)),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
              child: Container(
                constraints: const BoxConstraints(minHeight: 46),
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 5,
                  children: [
                    const Icon(Icons.calendar_today_outlined, size: 16),
                    Flexible(child: Text(range.label, style: rangeStyle)),
                    const Icon(Icons.expand_more, size: 18),
                  ],
                ),
              ),
            ),
            if (start != null)
              _rangeDates(rangeStyle, colors.tertiary, start, now),
          ],
        ),
        const SizedBox(height: 8),
        Material(
          color: colors.surfaceContainer,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: LayoutBuilder(
              builder: (_, box) => SingleChildScrollView(
                controller: _focusScroll,
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final part in [null, ...TrainingFocus.values])
                      SizedBox(
                        width:
                            box.maxWidth /
                            (box.maxWidth / 46).floor().clamp(
                              1,
                              TrainingFocus.values.length + 1,
                            ),
                        height: 46,
                        child: _filter(part, colors),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (groups.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 38),
            child: Column(
              children: [
                Text(
                  widget.rows.isEmpty
                      ? '记下第一组后，这里会显示这个动作的重量变化。'
                      : hasData
                      ? '暂无进步记录'
                      : rows.isEmpty
                      ? '所选时段没有训练记录'
                      : '暂无训练记录',
                ),
                if (widget.rows.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() {
                      only = false;
                      if (!hasData) {
                        _focusScroll.jumpTo(0);
                        focus = null;
                        folded.clear();
                        if (rows.isEmpty) range = ProgressRange.all;
                      }
                    }),
                    child: Text(
                      hasData
                          ? '查看所有变化'
                          : rows.isEmpty
                          ? '查看全部历史'
                          : '查看全部动作',
                    ),
                  ),
              ],
            ),
          ),
        for (final part in [...TrainingFocus.values, null])
          if (groups[part] case final members?) ...[
            Semantics(
              button: true,
              expanded: !folded.contains(part),
              child: InkWell(
                onTap: () => setState(() {
                  if (!folded.remove(part)) folded.add(part);
                }),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(
                    spacing: 6,
                    children: [
                      const SizedBox(width: 1),
                      Expanded(
                        child: Text(
                          part?.label ?? '未分类',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      FloorHeaderText(
                        '${members.length} 个动作',
                        13,
                        color: colors.onSurfaceVariant,
                      ),
                      Icon(
                        folded.contains(part)
                            ? Icons.chevron_right
                            : Icons.expand_more,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (!folded.contains(part))
              for (final trend in members)
                _preview(trend, rows, compact, colors),
          ],
      ],
    );
  }

  Widget _rangeDates(TextStyle style, Color dot, DateTime start, DateTime end) {
    final until = start.year == end.year
        ? _date(end)
        : '${end.year}/${_date(end)}';
    final dates = '${_date(start)} – $until';
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '${start.year} · $dates',
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Text('${start.year}', style: style),
              SizedBox.square(
                dimension: 4,
                child: DecoratedBox(
                  decoration: BoxDecoration(shape: BoxShape.circle, color: dot),
                ),
              ),
              Text(_date(start), style: style),
            ],
          ),
          Text('– $until', style: style),
        ],
      ),
    );
  }

  Widget _header(ColorScheme colors) {
    final toggle = MergeSemantics(
      child: InkWell(
        onTap: () => setState(() => only = !only),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Flexible(child: FloorHeaderText('只看进步', 14)),
            Switch.adaptive(
              value: only,
              activeTrackColor: colors.tertiary,
              onChanged: (v) => setState(() => only = v),
            ),
          ],
        ),
      ),
    );
    return HeaderWrap(children: [const PageHeading('训练进展'), toggle]);
  }

  Widget _filter(TrainingFocus? part, ColorScheme colors) {
    final selected = focus == part;
    final ink = colors.onSurface;
    final label = switch (part) {
      null => '全部',
      TrainingFocus.biceps || TrainingFocus.triceps => '${part.label}肌',
      TrainingFocus.core => '核心',
      _ => '${part.label}部',
    };
    return Semantics(
      label: label,
      selected: selected,
      button: true,
      child: InkWell(
        onTap: () => setState(() {
          focus = part;
          if (part != null) folded.remove(part);
        }),
        child: Container(
          alignment: Alignment.center,
          decoration: selected
              ? BoxDecoration(
                  color: colors.selectedFill,
                  border: Border.all(color: focusBorder),
                  borderRadius: BorderRadius.circular(10),
                )
              : null,
          child: part == null
              ? Icon(Icons.accessibility_new_rounded, color: ink, size: 30)
              : CustomPaint(
                  painter: FloorFocusIcon(part, ink, selected),
                  size: const Size(36, 28.8),
                ),
        ),
      ),
    );
  }

  Widget _preview(
    _Trend trend,
    List<TrainingSet> rows,
    bool compact,
    ColorScheme colors,
  ) {
    final options = widget.options;
    final entry = options.entry(trend.name);
    final id = entry == null ? null : equipmentImage(entry);
    final asset =
        (entry?.stableId == null
            ? null
            : exerciseThumbnail(trend.name, widget.figure)) ??
        (id == null ? null : 'assets/equipment-clay/list/$id.webp');
    final weight = trend.latest.loadLabel(
      options.weight(trend.weights.last),
      options.unit,
    );
    final change = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        SizedBox(
          width: compact ? 34 : 40,
          height: 20,
          child: CustomPaint(
            painter: _Chart(
              colors,
              trend.byReps ? trend.counts : trend.weights,
              trend,
            ),
          ),
        ),
        Flexible(
          child: DefaultTextStyle.merge(
            child: Wrap(
              spacing: 4,
              alignment: WrapAlignment.end,
              children: [
                if (trend.visits.length > 1) const Text('期内'),
                Text(trend.change(options)),
              ],
            ),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: trend.improved ? colors.tertiary : colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
    final stack = MediaQuery.textScalerOf(context).scale(14) > 17;
    return Padding(
      padding: EdgeInsets.only(bottom: 8),
      child: Material(
        color: colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.outlineVariant, width: .8),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _detail(trend, rows),
          child: Container(
            constraints: BoxConstraints(minHeight: compact ? 68 : 78),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 8 : 11,
              vertical: 8,
            ),
            child: Row(
              spacing: compact ? 7 : 10,
              children: [
                SizedBox.square(
                  dimension: compact ? 44 : 54,
                  child: asset == null
                      ? const Icon(Icons.fitness_center)
                      : Image.asset(
                          asset,
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.fitness_center),
                        ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trend.name,
                        style: TextStyle(
                          fontSize: compact ? 15 : 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        trend.byReps
                            ? '${trend.measured && trend.weights.last == 0 ? '' : '$weight × '}${trend.counts.last.toInt()} ${trend.unit}'
                            : weight,
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 14,
                        ),
                      ),
                      if (stack) change,
                    ],
                  ),
                ),
                if (!stack)
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: compact ? 103 : 120),
                    child: change,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _detail(_Trend trend, List<TrainingSet> rows) async {
    final options = widget.options;
    final active =
        Workout.active(rows, widget.data.now)?.counts.containsKey(trend.name) ==
        true;
    final advice = loadAdvice(trend.name, rows, options);
    // Keep range-filtered sets for metrics, but date the entire workout
    // like its report, including exercises on either side of midnight.
    final ids = trend.visits.map((v) => v.id).toSet();
    final sessions = {
      for (final v in Workout.group(
        widget.rows.where(
          (s) =>
              !s.time.isAfter(widget.data.now) && ids.contains(workoutKey(s)),
        ),
      ))
        v.id: v,
    };
    final times = [
      for (final (i, v) in trend.visits.indexed)
        '${_visitTime(sessions[v.id]!)}${trend.partial(i) ? " · 部分记录" : ""}',
    ];
    final seen = <String>{};
    final duplicates = {
      for (final time in times)
        if (!seen.add(time)) time,
    };
    final periodStart = sessions[trend.visits.first.id]!.start.toLocal();
    final periodEnd = sessions[trend.visits.last.id]!.end.toLocal();
    var metric = trend.byReps ? 1 : 0;
    var selected = trend.visits.length - 1;
    final train = await showModalBottomSheet<bool>(
      context: context,
      sheetAnimationStyle: GymDesign.sheetMotion(context),
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: .88,
        child: StatefulBuilder(
          builder: (context, update) {
            final values = switch (metric) {
              0 => trend.weights,
              1 => trend.counts,
              _ => [
                for (final visit in trend.visits)
                  visit.sets
                      .map((s) => s.kg * (1 + s.reps / 30))
                      .reduce(math.max),
              ],
            };
            String formatted(double v) => metric == 1
                ? '${v.toInt()} ${trend.unit}'
                : '${metric == 2 ? "≈ " : ""}${options.weight(v)} ${options.unit}';
            String comparison(int from, int to) {
              if (!trend.comparable(from, to)) return '仅含部分组，暂不比较';
              if (!trend.knownLoads(from, to)) return '条件变化';
              if (metric == 1) {
                final change = repChange(
                  trend.visits[from].sets,
                  trend.visits[to].sets,
                );
                if (change == null) return '条件变化';
                return change == 0 ? '持平' : '${signed(change)} ${trend.unit}';
              }
              final delta = values[to] - values[from];
              final amount = options.weight(delta.abs());
              if (amount == '0') return '持平';
              if (trend.latest.assisted) {
                return '辅助${delta < 0 ? "减少" : "增加"} $amount ${options.unit}';
              }
              return '${delta > 0 ? '+' : '-'}$amount ${options.unit}';
            }

            String point(int i) => metric == 1
                ? '${trend.conditions(i, options)} · ${formatted(values[i])}'
                : formatted(values[i]);
            final last = values.length - 1;
            final theme = Theme.of(context);
            final colors = theme.colorScheme;
            final heading = theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
            );
            final divider = Divider(
              color: colors.outlineVariant,
              height: 12,
              thickness: .75,
            );
            return SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            trend.name,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: '返回',
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 10,
                        children: [
                          Text(
                            '${trend.days.length} 次训练 · ${periodStart.year}/${_date(periodStart)} – ${periodEnd.year}/${_date(periodEnd)}',
                            style: TextStyle(color: colors.onSurfaceVariant),
                          ),
                          divider,
                          Wrap(
                            spacing: 6,
                            children: [
                              for (final (i, title) in [
                                trend.latest.loadTitle,
                                measureLabel(trend.unit),
                                if (!trend.measured &&
                                    !trend.latest.assisted &&
                                    !trend.latest.bodyweightPullUp)
                                  '预估 1RM',
                              ].indexed)
                                if (i != 0 ||
                                    trend.visits.last.sets.last.supportsLoad)
                                  ChoiceChip(
                                    showCheckmark: false,
                                    label: Text(title),
                                    selected: metric == i,
                                    onSelected: (_) => update(() => metric = i),
                                  ),
                            ],
                          ),
                          if (last == 0)
                            Text(
                              '${trend.partial(0) ? '部分记录' : '仅 1 场'} · ${formatted(values.last)}',
                              style: heading,
                            )
                          else
                            Wrap(
                              spacing: 10,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  '期内 ${comparison(0, last)}',
                                  style: heading,
                                ),
                                if (trend.completeEndpoints &&
                                    (metric != 1 || trend.reps != null))
                                  Text(
                                    '${formatted(values.first)} → ${formatted(values.last)}',
                                  )
                                else if (trend.completeEndpoints)
                                  Text('首场 ${point(0)}'),
                              ],
                            ),
                          if (values.length > 1)
                            _visitChart(
                              context,
                              values,
                              trend,
                              selected,
                              (index) => update(() => selected = index),
                            ),
                          if (last > 0 || metric == 1)
                            Wrap(
                              spacing: 10,
                              runSpacing: 4,
                              children: [
                                Text(
                                  '第 ${selected + 1} 场 · ${times[selected]}',
                                  style: TextStyle(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                Text(point(selected), style: heading),
                                if (selected > 0)
                                  Text(
                                    trend.comparable(selected - 1, selected)
                                        ? '较上场 ${comparison(selected - 1, selected)}'
                                        : trend.partial(selected)
                                        ? '本场仅计期内组'
                                        : '上场仅计期内组',
                                  ),
                              ],
                            ),
                          if (!trend.measured && !trend.latest.bodyweightPullUp)
                            Text(
                              active
                                  ? '本场记录中 · 结束训练后更新下次建议'
                                  : '下次起始建议 · ${trend.latest.loadLabel(options.weight(advice.kg), options.unit)} · ${advice.status}',
                              style: TextStyle(color: colors.onSurfaceVariant),
                            ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              icon: const Icon(Icons.fitness_center),
                              label: const Text('记录这个动作'),
                              onPressed: () => Navigator.pop(context, true),
                            ),
                          ),
                          divider,
                          Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text('逐组记录', style: heading),
                              Text(
                                '第 ${selected + 1} 场 · ${times[selected]}',
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                          for (final (i, s)
                              in trend.visits[selected].sets.indexed)
                            Text(
                              '第 ${i + 1} 组 · ${s.result(options.weight(s.kg), options.unit)}',
                            ),
                          divider,
                          Text('全部场次', style: heading),
                          for (var i = trend.days.length - 1; i >= 0; i--)
                            Semantics(
                              selected: i == selected,
                              button: true,
                              child: InkWell(
                                onTap: () => update(() => selected = i),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  child: Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    spacing: 8,
                                    children: [
                                      Text(
                                        duplicates.contains(times[i])
                                            ? '第 ${i + 1} 场 · ${times[i]}'
                                            : times[i],
                                      ),
                                      Text(point(i)),
                                      if (i == selected)
                                        const Icon(Icons.check, size: 18),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    if (train == true && mounted) widget.onTrain(trend.name);
  }
}

Widget _visitChart(
  BuildContext context,
  List<double> values,
  _Trend trend,
  int selected,
  ValueChanged<int> onSelect,
) {
  final chart = _Chart(
    Theme.of(context).colorScheme,
    values,
    trend,
    grid: true,
    selected: selected,
  );
  return SizedBox(
    height: 82,
    child: LayoutBuilder(
      builder: (_, box) => GestureDetector(
        key: const ValueKey('progress-visit-chart'),
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics:
            true, // The session list exposes the same actions.
        onTapUp: (event) {
          double distance(int i) =>
              (chart.x(i, box.maxWidth) - event.localPosition.dx).abs();
          onSelect(
            values.asMap().keys.reduce(
              (a, b) => distance(a) < distance(b) ? a : b,
            ),
          );
        },
        child: CustomPaint(painter: chart),
      ),
    ),
  );
}

class _Chart extends CustomPainter {
  final ColorScheme scheme;
  final _Trend trend;
  const _Chart(
    this.scheme,
    this.values,
    this.trend, {
    this.grid = false,
    this.selected,
  });
  final int? selected;
  final List<double> values;
  final bool grid;
  double x(int i, double width) {
    // Space visits by ordinal so close or coincident timestamps remain selectable.
    final fraction = values.length == 1 ? 0.5 : i / (values.length - 1);
    return 2 + fraction * (width - 4);
  }

  @override
  void paint(Canvas c, Size s) {
    final low = values.reduce(math.min), high = values.reduce(math.max);
    if (grid) {
      final rule = Paint()..color = scheme.outlineVariant;
      for (var i = 0; i <= 3; i++) {
        c.drawLine(
          Offset(0, i * (s.height - 1) / 3),
          Offset(s.width, i * (s.height - 1) / 3),
          rule,
        );
      }
    }
    final p = Paint()
      ..color = scheme.primary
      ..strokeWidth = grid ? 2 : 1.4;
    final path = Path();
    final points = <Offset>[];
    Offset? prev;
    for (var i = 0; i < values.length; i++) {
      final point = Offset(
        x(i, s.width),
        high == low
            ? s.height / 2
            : 3 + (high - values[i]) / (high - low) * (s.height - 6),
      );
      if (prev != null && trend.comparable(i - 1, i)) {
        final corner = Offset(point.dx, prev.dy);
        path.lineTo(corner.dx, corner.dy);
        path.lineTo(point.dx, point.dy);
      } else {
        path.moveTo(point.dx, point.dy);
      }
      points.add(point);
      prev = point;
    }
    p.style = PaintingStyle.stroke;
    c.drawPath(path, p);
    p.style = PaintingStyle.fill;
    for (final point in points) {
      c.drawCircle(point, grid ? 2.4 : 1.2, p);
    }
    if (grid) {
      c.drawCircle(
        points[selected ?? points.length - 1],
        4,
        Paint()..color = scheme.tertiary,
      );
    }
  }

  @override
  bool shouldRepaint(_Chart old) =>
      old.trend != trend ||
      old.scheme != scheme ||
      old.values != values ||
      old.grid != grid ||
      old.selected != selected;
}
