import 'package:material_ui/material_ui.dart';

import 'bench_motion/wheel.dart';
import 'exercise_catalog.dart';
import 'floor_theme.dart';
import 'set_value_stepper.dart';
import 'workout.dart';

class FloorControls extends StatelessWidget {
  const FloorControls({
    super.key,
    required this.kg,
    required this.reps,
    this.unit = '次',
    this.supportsLoad = true,
    required this.step,
    required this.options,
    required this.bodyweight,
    required this.weightTitle,
    required this.onWeight,
    required this.onReps,
    required this.onWeightTap,
  });
  final double kg, step;
  final int reps;
  final String unit;
  final GymOptions options;
  final bool bodyweight, supportsLoad;
  final String weightTitle;
  final ValueChanged<double>? onWeight;
  final ValueChanged<int>? onReps;
  final VoidCallback onWeightTap;

  @override
  Widget build(BuildContext context) {
    String count(double value) => value.round().toString();
    void update(double value) => onReps?.call(value.round());
    Widget column(String label, Widget wheel) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                color: context.floorColors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 8),
          wheel,
        ],
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (supportsLoad) ...[
          column(
            '$weightTitle ${options.unit}',
            BenchWheel(
              key: const ValueKey('weight'),
              label: weightTitle,
              value: kg,
              min: 0,
              step: step,
              format: (n) => bodyweight && n == 0 ? '自重' : options.weight(n),
              onChanged: onWeight,
              onCenter: onWeightTap,
              paired: true,
            ),
          ),
          Container(
            width: 1,
            height: 56,
            margin: const EdgeInsets.symmetric(horizontal: 6),
            color: context.floorColors.outlineVariant,
          ),
        ],
        column(
          measureLabel(unit),
          BenchWheel(
            key: const ValueKey('reps'),
            label: measureLabel(unit),
            value: reps.toDouble(),
            min: 1,
            format: count,
            onChanged: onReps == null ? null : update,
            paired: true,
            onCenter: () => SetValueStepper(
              label: measureLabel(unit),
              unit: unit,
              value: reps.toDouble(),
              minimum: 1,
              step: 1,
              format: count,
              onChanged: update,
            ).exact(context),
          ),
        ),
      ],
    );
  }
}
