import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'exercise_catalog.dart';
import 'figure_picker.dart';
import 'floor_theme.dart';
import 'gym_equipment.dart';
import 'pose_demo.dart';
import 'training_log.dart';
import 'training_overview.dart';

class FloorSets extends StatefulWidget {
  const FloorSets({super.key, required this.data, required this.figure});

  final TrainingOverview data;
  final DemoFigure figure;

  @override
  State<FloorSets> createState() => _FloorSetsState();
}

class _FloorSetsState extends State<FloorSets> {
  String? open;

  @override
  Widget build(BuildContext context) {
    // TrainingLog 按时间倒序读取，todayExercises 保留动作首次出现的顺序。
    final exercises = widget.data.todayExercises.entries;
    final compact =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(15) > 18;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: context.floorColors.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (final (i, exercise) in exercises.indexed) ...[
              if (i > 0)
                Divider(height: 1, indent: compact ? 46 : 58, endIndent: 12),
              overview(exercise.key, exercise.value, compact),
              if (open == exercise.key) details(exercise.value),
            ],
          ],
        ),
      ),
    );
  }

  String result(TrainingSet set) {
    final options = widget.data.options;
    return '${options.weight(set.kg)} ${options.unit} × ${set.reps} 次';
  }

  Widget overview(String name, List<TrainingSet> sets, bool compact) {
    final latest = sets.first;
    final same = sets.every((s) => s.kg == latest.kg && s.reps == latest.reps);
    final subtitle = same ? result(latest) : '末组 ${result(latest)}';
    final expanded = open == name;
    return Semantics(
      button: true,
      expanded: expanded,
      label: '$name，${sets.length} 组，$subtitle',
      hint: expanded ? '收起组记录' : '展开组记录',
      excludeSemantics: true,
      onTap: () => toggle(name),
      child: InkWell(
        onTap: () => toggle(name),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 6 : 10,
            vertical: 8,
          ),
          child: Row(
            children: [
              SizedBox.square(
                dimension: compact ? 34 : 38,
                child: thumbnail(name),
              ),
              SizedBox(width: compact ? 6 : 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: expanded
                          ? null
                          : compact
                          ? 2
                          : 1,
                      overflow: expanded ? null : TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: context.floorColors.onSurfaceVariant,
                        fontSize: 13,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Flex(
                direction: compact ? Axis.vertical : Axis.horizontal,
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomPaint(
                    size: compact ? const Size(30, 14) : const Size(36, 18),
                    painter: _RepBars(sets, context.floorColors.primary),
                  ),
                  const SizedBox(width: 8, height: 2),
                  Text(
                    '${sets.length} 组',
                    style: TextStyle(
                      color: context.floorColors.primary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 3),
              Icon(
                expanded ? Icons.expand_less : Icons.expand_more,
                size: 18,
                color: context.floorColors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void toggle(String name) => setState(() => open = open == name ? null : name);

  Widget thumbnail(String name) {
    var asset = exerciseThumbnail(name, widget.figure);
    if (asset == null) {
      final exercise = catalog.where((e) => e.name == name).firstOrNull;
      final id = exercise == null ? null : equipmentImage(exercise);
      if (id != null) asset = 'assets/equipment-clay/list/$id.webp';
    }
    final fallback = Icon(
      Icons.fitness_center,
      color: context.floorColors.onSurfaceVariant,
    );
    return asset == null
        ? fallback
        : ColorFiltered(
            colorFilter: const ColorFilter.matrix([
              1.45,
              0,
              0,
              0,
              22,
              0,
              1.45,
              0,
              0,
              22,
              0,
              0,
              1.45,
              0,
              22,
              0,
              0,
              0,
              1,
              0,
            ]),
            child: Image.asset(
              asset,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => fallback,
            ),
          );
  }

  Widget details(List<TrainingSet> sets) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(58, 0, 16, 10),
      child: Column(
        children: [
          for (final (i, set) in sets.reversed.indexed)
            Semantics(
              container: true,
              label: '第${i + 1}组，${result(set)}',
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Text(
                      '第 ${i + 1} 组',
                      style: TextStyle(
                        color: context.floorColors.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        result(set),
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          color: context.floorColors.onSurface,
                          fontWeight: FontWeight.w600,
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
  }
}

// 从左到右按记组顺序，柱高从零起算，仅比较同一动作内的次数。
class _RepBars extends CustomPainter {
  const _RepBars(this.sets, this.color);
  final Color color;
  final List<TrainingSet> sets;

  @override
  void paint(Canvas canvas, Size size) {
    final peak = sets.fold(1, (n, s) => math.max(n, s.reps));
    final step = math.min(9.0, size.width / sets.length);
    final width = step * .65;
    final start = (size.width - step * sets.length) / 2;
    final paint = Paint()..color = color;
    for (final (i, set) in sets.reversed.indexed) {
      final height = size.height * set.reps / peak;
      final left = start + step * i + (step - width) / 2;
      final rect = Rect.fromLTWH(left, size.height - height, width, height);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(2)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_RepBars oldDelegate) =>
      sets != oldDelegate.sets || color != oldDelegate.color;
}
