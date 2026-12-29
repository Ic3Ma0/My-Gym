import 'package:material_ui/material_ui.dart';

import 'floor_theme.dart';
import 'training_log.dart';
import 'workout.dart';

class FloorLastSet extends StatelessWidget {
  const FloorLastSet(this.last, this.options, {super.key});
  final TrainingSet last;
  final GymOptions options;

  @override
  Widget build(BuildContext context) {
    final c = context.floorColors;
    final unloaded = last.kg == 0 && !last.requiresPositiveLoad;
    final load = unloaded
        ? '自重'
        : '${last.loadPrefix}${options.weight(last.kg)}';
    final unit = unloaded ? '' : options.unit;
    final number = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      color: c.onSurface,
    );
    final small = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w500,
      color: c.onSurfaceVariant,
    );
    if (last.measured && last.kg == 0) return Text(last.summary, style: number);
    return Semantics(
      label:
          '末组 ${unit.isEmpty ? load : '$load $unit'}，${last.reps} ${last.unit}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(load, style: number),
                  if (unit.isNotEmpty) Text(' $unit', style: small),
                  Container(
                    height: 13,
                    width: 1,
                    margin: const EdgeInsets.symmetric(horizontal: 7),
                    color: c.onSurfaceVariant.withValues(alpha: .35),
                  ),
                  Text('${last.reps}', style: number),
                  Text(' ${last.unit}', style: small),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class FloorExerciseProgress extends StatelessWidget {
  const FloorExerciseProgress({
    super.key,
    required this.name,
    required this.done,
    required this.pending,
    required this.open,
  });
  final String name;
  final int done, pending;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) {
    final c = context.floorColors;
    return Semantics(
      button: true,
      label: '$name，今日已练 $done 组，待练 $pending 组，编辑组记录',
      excludeSemantics: true,
      onTap: open,
      child: InkWell(
        onTap: open,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: FloorSetBars(done: done, pending: pending),
              ),
              const SizedBox(width: 9),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth:
                      MediaQuery.sizeOf(context).width.clamp(0, 600) * .16,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$done 组',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.expand_more, size: 18, color: c.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class FloorSetBars extends StatelessWidget {
  const FloorSetBars({super.key, required this.done, required this.pending});
  final int done, pending;

  @override
  Widget build(BuildContext context) {
    final c = context.floorColors;
    final total = done + pending;
    if (total <= 0) return const SizedBox.shrink();
    return SizedBox(
      width: total * 9.0 - 3,
      height: 20,
      child: LayoutBuilder(
        builder: (_, box) {
          final scale = box.maxWidth / (total * 9 - 3);
          return Row(
            spacing: 3 * scale,
            children: [
              for (var i = 0; i < total; i++)
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: i < done ? c.onSurface : c.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
