import 'package:material_ui/material_ui.dart';

import 'floor_header_type.dart';

enum DemoFigure {
  male('男性形象', 'body'),
  female('女性形象', 'female-body');

  const DemoFigure(this.label, this._stem);
  final String label, _stem;
  String get front => 'assets/demo-figures/$_stem-front.webp';
  String get back => 'assets/demo-figures/$_stem-back.webp';
}

class FigurePicker extends StatefulWidget {
  const FigurePicker({super.key, required this.initial, required this.onSave});
  final DemoFigure initial;
  final Future<void> Function(DemoFigure) onSave;
  @override
  State<FigurePicker> createState() => _FigurePickerState();
}

class _FigurePickerState extends State<FigurePicker> {
  late DemoFigure choice = widget.initial;
  bool back = false, saving = false;
  String? error;

  Future<void> save() async {
    final figure = choice;
    if (saving) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.onSave(figure);
    } catch (_) {
      if (mounted) setState(() => error = '未能保存形象，请重试。');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget card(DemoFigure figure) {
    final active = choice == figure;
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final image = Image.asset(
      back ? figure.back : figure.front,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
    );
    return Expanded(
      child: Semantics(
        selected: active,
        button: true,
        child: Material(
          color: active
              ? (dark ? colors.selectedFill : colors.surfaceContainerHigh)
              : colors.surfaceContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              width: 2,
              color: active
                  ? (dark ? focusBorder : colors.primary)
                  : colors.outlineVariant,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: saving ? null : () => setState(() => choice = figure),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 16, 8, 12),
              child: Column(
                children: [
                  SizedBox(
                    height: (MediaQuery.sizeOf(context).height * .30).clamp(
                      170.0,
                      282.0,
                    ),
                    width: double.infinity,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: dark
                            ? colors.surfaceContainerHigh
                            : colors.outlineVariant,
                        borderRadius: BorderRadius.all(Radius.circular(10)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        // The source figures are near black. Preserve their
                        // shading while lifting the shadows above the panel.
                        child: dark
                            ? ColorFiltered(
                                colorFilter: const ColorFilter.matrix([
                                  3, 0, 0, 0, 50, // red
                                  0, 3, 0, 0, 50, // green
                                  0, 0, 3, 0, 50, // blue
                                  0, 0, 0, 1, 0, // alpha
                                ]),
                                child: image,
                              )
                            : image,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [
                      Icon(
                        active
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        color: active
                            ? (dark ? colors.tertiary : colors.primary)
                            : colors.onSurfaceVariant,
                        size: 18,
                      ),
                      Text(
                        figure.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(title: const Text('我的形象')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'My Gym',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    '选择你的形象',
                    style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text('动作讲解会使用你选的人物，不影响训练重量或记录。'),
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerRight,
                    child: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: false, label: Text('正面')),
                        ButtonSegment(value: true, label: Text('背面')),
                      ],
                      selected: {back},
                      onSelectionChanged: saving
                          ? null
                          : (v) => setState(() => back = v.single),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      card(DemoFigure.male),
                      const SizedBox(width: 10),
                      card(DemoFigure.female),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  FilledButton(
                    onPressed: saving ? null : save,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 52),
                    ),
                    child: Text(saving ? '正在保存…' : '保存形象'),
                  ),
                  const SizedBox(height: 8),
                  const Text('以后可以在 Me 中更换。', textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
