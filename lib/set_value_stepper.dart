import 'package:material_ui/material_ui.dart';

import 'bench_motion/wheel.dart';
import 'floor_theme.dart';

/// The wheel and buttons share the same units. Conversion for typed values
/// happens only when the user actually changes the displayed number.
class SetValueStepper extends StatelessWidget {
  const SetValueStepper({
    super.key,
    required this.label,
    required this.unit,
    required this.value,
    required this.minimum,
    required this.step,
    required this.format,
    required this.onChanged,
    this.toKg,
  });

  final String label, unit;
  final double value, minimum, step;
  final String Function(double) format;
  final ValueChanged<double>? onChanged;
  final double Function(double)? toKg;

  Future<void> exact(BuildContext context) async {
    final weight = toKg != null;
    final initial = format(value);
    final form = GlobalKey<FormState>();
    double? parsed;
    final input = await showDialog<double>(
      context: context,
      builder: floorRoute((dialog) {
        void accept() {
          if (form.currentState!.validate()) Navigator.pop(dialog, parsed);
        }

        return AlertDialog(
          scrollable: true,
          title: Text('输入$label'),
          content: Form(
            key: form,
            child: TextFormField(
              initialValue: initial,
              autofocus: true,
              selectAllOnFocus: true,
              keyboardType: TextInputType.numberWithOptions(decimal: weight),
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(labelText: label, suffixText: unit),
              onFieldSubmitted: (_) => accept(),
              validator: (text) {
                final raw = text?.trim() ?? '';
                parsed = weight
                    ? double.tryParse(raw)
                    : int.tryParse(raw)?.toDouble();
                if (parsed == null || !parsed!.isFinite || parsed! < minimum) {
                  return weight ? '重量须为非负数' : '次数须为正整数';
                }
                return null;
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('取消'),
            ),
            FilledButton(onPressed: accept, child: const Text('确定')),
          ],
        );
      }),
    );
    if (!context.mounted || input == null || input == double.parse(initial)) {
      return;
    }
    onChanged?.call(toKg?.call(input) ?? input);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    final caption = toKg == null
        ? label
        : '$label · $unit    每档 ${format(step)} $unit';
    final buttonStyle = IconButton.styleFrom(
      minimumSize: const Size.square(48),
      backgroundColor: context.floorColors.surfaceContainerHigh,
      foregroundColor: context.floorColors.onSurface,
      disabledBackgroundColor: context.floorColors.surfaceContainerHigh,
      disabledForegroundColor: context.floorColors.outlineVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          caption,
          style: TextStyle(color: context.floorColors.onSurfaceVariant),
        ),
        Row(
          children: [
            IconButton(
              style: buttonStyle,
              tooltip: '减少$label',
              onPressed: enabled && value > minimum
                  ? () => onChanged!(
                      (value - step).clamp(minimum, double.infinity),
                    )
                  : null,
              icon: const Icon(Icons.remove),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: BenchWheel(
                key: ValueKey('编辑$label'),
                label: '$label（$unit）',
                min: minimum,
                value: value,
                step: step,
                format: format,
                onChanged: onChanged,
                onCenter: enabled ? () => exact(context) : null,
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              style: buttonStyle,
              tooltip: '增加$label',
              onPressed: enabled && (value + step).isFinite
                  ? () => onChanged!(value + step)
                  : null,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
      ],
    );
  }
}
