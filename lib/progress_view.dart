import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'design_system.dart';
import 'floor_header_type.dart';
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
  _Trend(this.name, this.visits);

  final String name;
  final List<Workout> visits;
  late final days = [for (final v in visits) v.sets.last.time.toLocal()];
  late final weights = [for (final v in visits) v.sets.last.kg];
  late final counts = [
    for (final v in visits)
      totalReps(v.sets.where((s) => s.kg == v.sets.last.kg)).toDouble(),
  ];
  late final delta = weights.last - weights.first;
  late final reps = repChange(visits.first.sets, visits.last.sets);
  bool get byReps => reps != null && reps != 0;
  bool get improved => delta > 0 || (reps ?? 0) > 0;

  String change(GymOptions options) {
    if (visits.length == 1) return '仅 1 场';
    if (byReps) return '${signed(reps!)} 次';
    if (delta == 0) return reps == null ? '重量持平' : '持平';
    if (weights.first == 0) return '+${options.weight(delta)} ${options.unit}';
    final percent = delta / weights.first * 100;
    if (percent.abs() < .5) return delta > 0 ? '+<1%' : '−<1%';
    return '${signed(percent.round())}%';
  }
}

String _date(DateTime d) => '${d.month}/${d.day}';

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
    final now = widget.data.now.toLocal();
    final rows = range.select(widget.rows, now);
    final history = exerciseHistory(rows);
    final parts = {
      for (final c in muscleContributions(
        history.values.map((v) => v.last.sets.last),
        widget.options,
      ))
        if (c.primary) c.set.exercise: c.muscle.floorFocus,
    };
    final groups = <TrainingFocus?, List<_Trend>>{};
    bool hasData = false;
    for (final e in history.entries) {
      final part = parts[e.key];
      if (focus != null && part != focus) continue;
      hasData = true;
      final trend = _Trend(e.key, e.value);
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
        Padding(
          // Progress has 12/10 list insets, Floor has 20/15.
          padding: const EdgeInsets.fromLTRB(8, 5, 8, 0),
          child: _header(colors),
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PopupMenuButton<ProgressRange>(
              tooltip: '选择统计范围',
              position: PopupMenuPosition.under,
              // Reserve the check column plus five em for the longest label.
              constraints: BoxConstraints.tightFor(
                width: 58 + 5 * MediaQuery.textScalerOf(context).scale(15),
              ),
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
                          Flexible(
                            child: FloorHeaderText(
                              value.label,
                              15,
                              color: colors.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
              child: Container(
                constraints: const BoxConstraints(minHeight: 40),
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 5,
                  children: [
                    const Icon(Icons.calendar_today_outlined, size: 16),
                    Flexible(
                      child: FloorHeaderText(
                        range.label,
                        14,
                        color: colors.onSurface,
                      ),
                    ),
                    const Icon(Icons.expand_more, size: 18),
                  ],
                ),
              ),
            ),
            if (start != null) _rangeDates(colors, start, now),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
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

  Widget _rangeDates(ColorScheme colors, DateTime start, DateTime end) {
    final until = start.year == end.year
        ? _date(end)
        : '${end.year}/${_date(end)}';
    final dates = '${_date(start)} – $until';
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '${start.year} · $dates',
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Text(
              '${start.year}',
              style: TextStyle(
                fontFamily: brandFont,
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: colors.onSurfaceVariant,
                height: 1.25,
              ),
            ),
            SizedBox.square(
              dimension: 4,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.tertiary,
                ),
              ),
            ),
            Text(
              dates,
              style: TextStyle(
                fontFamily: brandFont,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: colors.onSurface,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(ColorScheme colors) {
    final title = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: const Color(0xff101010),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Image(image: brandLogo, excludeFromSemantics: true),
          ),
          Flexible(
            child: FloorHeaderText(
              '训练进展',
              28,
              color: colors.onSurface,
              heading: true,
            ),
          ),
        ],
      ),
    );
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
    return LayoutBuilder(
      builder: (context, box) {
        final scaler = MediaQuery.textScalerOf(context);
        // Both labels have four full-width characters. Allow for logo, switch and spacing.
        if (box.maxWidth < 112 + 4 * (scaler.scale(28) + scaler.scale(14))) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title,
              Align(alignment: Alignment.centerRight, child: toggle),
            ],
          );
        }
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [title, toggle],
        );
      },
    );
  }

  Widget _filter(TrainingFocus? part, ColorScheme colors) {
    final selected = focus == part;
    final ink = selected ? const Color(0xff38220d) : colors.onSurface;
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
                  color: const Color(0xfffff5df),
                  border: Border.all(color: const Color(0xffd5a32b)),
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
    final entry = catalog.where((e) => e.name == trend.name).firstOrNull;
    final id = entry == null ? null : equipmentImage(entry);
    final asset =
        exerciseThumbnail(trend.name, widget.figure) ??
        (id == null ? null : 'assets/equipment-clay/list/$id.webp');
    final weight = '${options.weight(trend.weights.last)} ${options.unit}';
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
            ),
          ),
        ),
        Flexible(
          child: Text(
            trend.change(options),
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
      padding: EdgeInsets.only(bottom: compact ? 6 : 8),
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
            constraints: BoxConstraints(minHeight: compact ? 64 : 72),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 8 : 11,
              vertical: 8,
            ),
            child: Row(
              spacing: compact ? 7 : 10,
              children: [
                SizedBox.square(
                  dimension: compact ? 36 : 43,
                  child: asset == null
                      ? const Icon(Icons.fitness_center)
                      : Image.asset(
                          asset,
                          fit: BoxFit.contain,
                          color: colors.brightness == Brightness.dark
                              ? const Color(0x35ffffff)
                              : null,
                          colorBlendMode: BlendMode.srcATop,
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
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        trend.byReps
                            ? '$weight × ${trend.counts.last.toInt()} 次'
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
                ? '${v.toInt()} 次'
                : '${metric == 2 ? "≈ " : ""}${options.weight(v)} ${options.unit}';
            final day = trend.days[selected];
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
                            '${trend.days.length} 次训练 · ${trend.days.first.year}/${_date(trend.days.first)} – ${trend.days.last.year}/${_date(trend.days.last)}',
                            style: TextStyle(color: colors.onSurfaceVariant),
                          ),
                          divider,
                          Wrap(
                            spacing: 6,
                            children: [
                              for (final (i, title) in [
                                '重量',
                                '次数',
                                '预估 1RM',
                              ].indexed)
                                ChoiceChip(
                                  showCheckmark: false,
                                  label: Text(title),
                                  selected: metric == i,
                                  onSelected: (_) => update(() => metric = i),
                                ),
                            ],
                          ),
                          Text(
                            values.length == 1
                                ? '仅 1 场 · ${formatted(values.last)}'
                                : '${formatted(values.first)} → ${formatted(values.last)}',
                            style: heading,
                          ),
                          if (values.length > 1)
                            _visitChart(
                              context,
                              trend.days,
                              values,
                              selected,
                              (index) => update(() => selected = index),
                            ),
                          Text(
                            active
                                ? '本场记录中 · 结束训练后更新下次建议'
                                : '下次起始建议 · ${options.weight(advice.kg)} ${options.unit} · ${advice.status}',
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
                                '${_date(day)} · 第 ${selected + 1} 场',
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                          for (final (i, s)
                              in trend.visits[selected].sets.indexed)
                            Text(
                              '第 ${i + 1} 组 · ${options.weight(s.kg)} ${options.unit} × ${s.reps} 次',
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
                                        '${trend.days[i].year}/${_date(trend.days[i])} · ${trend.days[i].hour.toString().padLeft(2, '0')}:${trend.days[i].minute.toString().padLeft(2, '0')}',
                                      ),
                                      Text(formatted(values[i])),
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
  List<DateTime> days,
  List<double> values,
  int selected,
  ValueChanged<int> onSelect,
) {
  final chart = _Chart(
    Theme.of(context).colorScheme,
    values,
    grid: true,
    dates: days,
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
  const _Chart(
    this.scheme,
    this.values, {
    this.grid = false,
    this.dates,
    this.selected,
  });
  final int? selected;
  final List<double> values;
  final bool grid;
  final List<DateTime>? dates;
  double x(int i, double width) {
    final fraction = values.length == 1
        ? 0.5
        : dates == null
        ? i / (values.length - 1)
        : dates![i].difference(dates!.first).inMicroseconds /
              math.max(1, dates!.last.difference(dates!.first).inMicroseconds);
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
      if (prev != null) {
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
        3,
        Paint()..color = scheme.tertiary,
      );
    }
  }

  @override
  bool shouldRepaint(_Chart old) =>
      old.scheme != scheme ||
      old.values != values ||
      old.grid != grid ||
      old.dates != dates ||
      old.selected != selected;
}
