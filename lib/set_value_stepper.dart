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
    this.compact = false,
  });

  final String label, unit;
  final bool compact;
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
                  return weight ? '重量须为非负数' : '$label须为正整数';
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
    final colors = context.floorColors;
    final width = MediaQuery.sizeOf(context).width < 360 ? 36.0 : 44.0;
    Widget button(bool add) {
      final next = (value + (add ? step : -step)).clamp(
        minimum,
        double.infinity,
      );
      return IconButton(
        style: IconButton.styleFrom(
          minimumSize: Size(compact ? width : 48, 48),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          backgroundColor: compact
              ? Colors.transparent
              : colors.surfaceContainerHigh,
          foregroundColor: colors.onSurface,
          disabledBackgroundColor: compact
              ? Colors.transparent
              : colors.surfaceContainerHigh,
          disabledForegroundColor: colors.brightness == Brightness.dark
              ? colors.onSurface.withValues(alpha: .42)
              : colors.outlineVariant,
        ),
        tooltip: '${add ? '增加' : '减少'}$label',
        onPressed: enabled && next.isFinite && next != value
            ? () => onChanged!(next)
            : null,
        icon: Icon(add ? Icons.add : Icons.remove),
      );
    }

    final wheel = BenchWheel(
      key: ValueKey('编辑$label'),
      label: '$label（$unit）',
      min: minimum,
      value: value,
      step: step,
      format: format,
      onChanged: onChanged,
      onCenter: enabled ? () => exact(context) : null,
      compactControl: !compact
          ? null
          : Material(
              color: colors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(14),
              child: Row(
                children: [
                  button(false),
                  Expanded(
                    child: InkWell(
                      onTap: enabled ? () => exact(context) : null,
                      child: SizedBox(
                        height: 54,
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text.rich(
                              TextSpan(
                                text: format(value),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: colors.onSurface,
                                  fontSize: 23,
                                ),
                                children: [
                                  TextSpan(
                                    text: ' $unit',
                                    style: TextStyle(
                                      color: colors.onSurfaceVariant,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  button(true),
                ],
              ),
            ),
    );
    if (compact) return wheel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          toKg == null ? label : '$label · $unit    每档 ${format(step)} $unit',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
        Row(
          spacing: 6,
          children: [
            button(false),
            Expanded(child: wheel),
            button(true),
          ],
        ),
      ],
    );
  }
}
