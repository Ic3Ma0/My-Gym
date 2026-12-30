import 'package:material_ui/material_ui.dart';

import 'exercise_catalog.dart';
import 'figure_picker.dart';
import 'floor_header_type.dart';
import 'planned_exercise_picker.dart';
import 'pose_demo.dart';
import 'training_log.dart';
import 'workout.dart';

/// Keep the family name when it also describes the standard lift. Otherwise
/// name the exact movement the user will get (e.g. flat vs incline press).
String exerciseRowTitle(ExerciseFamily family) =>
    family.members.any((e) => e.name == family.title)
    ? family.title
    : family.preferred.name;

String exerciseHint(Exercise e) {
  if (e.stableId == null && e.region == '未分类') return '历史动作';
  return switch (e.stableId) {
    'builtin.015' => '自重 · 只记次数',
    'builtin.016' => '记录机器辅助重量',
    'builtin.503' => '只记额外负重',
    'builtin.014' => '标准握距',
    'builtin.513' => '双手握距较宽',
    'builtin.514' => '双手靠近',
    'builtin.515' => '掌心相对',
    'builtin.516' => '左右手分开练',
    _ => '${e.region} · ${requiredEquipment(e).firstOrNull ?? e.equipment}',
  };
}

Widget exerciseDetail(
  Exercise e,
  TrainingSet? last,
  GymOptions options, {
  required Color color,
  bool today = false,
  String? title,
}) {
  final style = TextStyle(fontSize: 13, color: color);
  final variant = title != null && e.name != title;
  if (last == null) {
    return Text(variant ? e.name : exerciseHint(e), style: style);
  }
  final prefix = e.equipment == '哑铃' ? '单只 ' : '';
  final result = last.result(options.weight(last.kg), options.unit);
  final summary = '${today ? "今日" : "上次"} $prefix$result';
  if (!variant) return Text(summary, style: style);
  // Wrap between the variant and the set, keeping the value and unit together.
  final line = '${e.name} · $summary';
  return LayoutBuilder(
    builder: (context, bounds) {
      final measure = TextPainter(
        text: TextSpan(
          text: line,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout(maxWidth: bounds.maxWidth);
      final wrap = measure.didExceedMaxLines;
      measure.dispose();
      return Text(wrap ? '${e.name}\n$summary' : line, style: style);
    },
  );
}

class ExercisePicture extends StatelessWidget {
  const ExercisePicture(
    this.exercise,
    this.figure, {
    super.key,
    this.size = 56,
    this.cacheWidth,
  });
  final Exercise exercise;
  final DemoFigure figure;
  final double size;
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) {
    final path = exercise.stableId == null
        ? null
        : exerciseThumbnail(exercise.name, figure);
    final c = Theme.of(context).colorScheme;
    final fallback = Icon(
      Icons.fitness_center_rounded,
      color: c.onSurfaceVariant,
    );
    return SizedBox.square(
      dimension: size,
      child: path == null
          ? fallback
          : exerciseThumbnailImage(
              context,
              path,
              cacheWidth: cacheWidth,
              fallback: fallback,
            ),
    );
  }
}

class VariantButton extends StatelessWidget {
  const VariantButton(
    this.family,
    this.onTap, {
    super.key,
    this.expanded,
    this.compact = false,
  });
  final bool compact;
  final ExerciseFamily family;
  final VoidCallback onTap;
  final bool? expanded;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final count = family.members.length;
    final label = '${family.title}，$count 种练法';
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        container: true,
        button: true,
        label: label,
        expanded: expanded,
        onTap: onTap,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: compact ? 54 : 62,
            height: 48,
            child: Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: compact
                      ? c.selectedFill
                      : c.tertiary.withValues(alpha: .09),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Padding(
                  padding: compact
                      ? const EdgeInsets.symmetric(horizontal: 7, vertical: 5)
                      : const EdgeInsets.fromLTRB(8, 7, 3, 7),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$count 种',
                          style: TextStyle(
                            color: c.tertiary,
                            fontWeight: FontWeight.w600,
                            fontSize: compact ? 12 : 13,
                          ),
                        ),
                        if (!compact)
                          Icon(
                            switch (expanded) {
                              true => Icons.keyboard_arrow_up_rounded,
                              false => Icons.keyboard_arrow_down_rounded,
                              null => Icons.chevron_right_rounded,
                            },
                            size: 17,
                            color: c.tertiary,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<Exercise?> chooseVariant(
  BuildContext context,
  ExerciseFamily family,
  DemoFigure figure, {
  Map<String, TrainingSet> latest = const {},
  Set<String> today = const {},
  ExercisePlanDraft? plan,
  GymOptions options = const GymOptions(),
}) {
  FocusScope.of(context).unfocus();
  final colors = Theme.of(context).colorScheme;
  final dark = colors.brightness == Brightness.dark;
  return showModalBottomSheet<Exercise>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors.surfaceContainerLow,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: (context) => SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .88,
          maxWidth: 600,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      family.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 21,
                      ),
                    ),
                  ),
                  if (plan != null)
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('完成'),
                    )
                  else
                    IconButton(
                      tooltip: '关闭',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                ],
              ),
            ),
            Flexible(
              child: StatefulBuilder(
                builder: (context, redraw) => ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  itemCount: family.members.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 4,
                    thickness: .5,
                    indent: 78,
                    endIndent: 14,
                    color: colors.outlineVariant,
                  ),
                  itemBuilder: (context, i) {
                    final e = family.members[i];
                    final selected =
                        plan?.contains(e.name) ?? e == family.preferred;
                    final locked = plan?.logged.contains(e.name) ?? false;
                    return Semantics(
                      selected: selected,
                      enabled: !locked,
                      hint: locked ? '已练动作不可移除' : null,
                      button: true,
                      child: Material(
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          side: BorderSide(
                            color: selected
                                ? (dark ? focusBorder : const Color(0xffd9b05a))
                                : Colors.transparent,
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        color: selected
                            ? (dark
                                  ? colors.selectedFill
                                  : const Color(0xfffff5db))
                            : Colors.transparent,
                        child: InkWell(
                          onTap: locked
                              ? null
                              : plan == null
                              ? () => Navigator.pop(context, e)
                              : () => redraw(() => plan.toggle(e.name)),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(8, 9, 13, 9),
                            child: Row(
                              children: [
                                ExercisePicture(e, figure),
                                const SizedBox(width: 13),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        e.name,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      exerciseDetail(
                                        e,
                                        latest[e.name],
                                        options,
                                        color: colors.onSurfaceVariant,
                                        today: today.contains(e.name),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (locked)
                                  const Text('已练')
                                else
                                  Icon(
                                    selected
                                        ? Icons.check_circle_rounded
                                        : Icons.radio_button_unchecked_rounded,
                                    size: 21,
                                    color: selected
                                        ? colors.tertiary
                                        : (dark
                                              ? colors.outline
                                              : colors.outlineVariant),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
