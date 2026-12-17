import 'package:material_ui/material_ui.dart';

import 'design_system.dart';
import 'floor_theme.dart';

class SetGoalPicker extends StatelessWidget {
  const SetGoalPicker({
    super.key,
    required this.goal,
    required this.completed,
    required this.onChanged,
    required this.summary,
  });
  final Widget summary;
  final int goal, completed;
  final ValueChanged<int>? onChanged;

  Future<void> choose(BuildContext context) async {
    var draft = goal;
    final selected = await showModalBottomSheet<int>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      showDragHandle: false,
      sheetAnimationStyle: GymDesign.sheetMotion(context),
      builder: floorSheet(
        (sheet) => StatefulBuilder(
          builder: (context, update) => SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '目标组数',
                    style: GymDesign.heading.copyWith(
                      color: context.floorColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '只调整计划，已记组数不变',
                    style: TextStyle(
                      color: context.floorColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (completed > 12)
                    TextButton(
                      onPressed: () => Navigator.pop(sheet, completed),
                      child: const Text('取消待练组'),
                    ),
                  for (int start = 1; start <= 9; start += 4)
                    Row(
                      children: [
                        for (int n = start; n < start + 4; n++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: Semantics(
                                selected: draft == n,
                                label: '$n 组',
                                child: TextButton(
                                  key: ValueKey('set-goal-$n'),
                                  style: FilledButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(0, 48),
                                    backgroundColor: draft == n
                                        ? context.floorColors.onSurface
                                        : context
                                              .floorColors
                                              .surfaceContainerHigh,
                                    foregroundColor: draft == n
                                        ? context.floorColors.surface
                                        : context.floorColors.onSurface,
                                  ),
                                  onPressed: () => update(() => draft = n),
                                  child: ExcludeSemantics(
                                    child: Text('$n', style: GymDesign.title),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(sheet),
                        child: const Text('取消'),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.pop(sheet, draft),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('确定 · $draft 组'),
                          ),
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
    if (context.mounted && selected != null && selected != goal) {
      onChanged?.call(selected);
    }
  }

  @override
  Widget build(BuildContext context) => onChanged == null
      ? SizedBox(height: 48, child: Center(child: summary))
      : TextButton(
          style: TextButton.styleFrom(
            backgroundColor: Colors.transparent,
            foregroundColor: context.floorColors.onSurface,
            minimumSize: const Size(0, 48),
            padding: EdgeInsets.zero,
          ),
          onPressed: () => choose(context),
          child: Semantics(hint: '调整目标组数', child: summary),
        );
}
