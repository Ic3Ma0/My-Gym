import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'design_system.dart';

String setProgressLabel(int count, int goal) =>
    count > goal ? '$goal/$goal 组 · 加练 ${count - goal} 组' : '$count/$goal 组';

class SetGoalPicker extends StatelessWidget {
  const SetGoalPicker({super.key, required this.goal, required this.onChanged});
  final int goal;
  final ValueChanged<int>? onChanged;

  Future<void> choose(BuildContext context) async {
    var draft = goal;
    final selected = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      sheetAnimationStyle: GymDesign.sheetMotion(context),
      builder: (sheet) => StatefulBuilder(
        builder: (context, update) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('目标组数', style: GymDesign.heading),
                const SizedBox(height: 6),
                const Text('只调整计划，已记组数不变', style: TextStyle(color: mutedText)),
                const SizedBox(height: 16),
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
                                style: GymDesign.choice(draft == n),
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
    );
    if (context.mounted && selected != null && selected != goal) {
      onChanged?.call(selected);
    }
  }

  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(
      backgroundColor: raisedPanel,
      foregroundColor: bodyWhite,
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 12),
    ),
    onPressed: onChanged == null ? null : () => choose(context),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('目标 $goal 组'),
          const SizedBox(width: 4),
          const Icon(Icons.expand_more, size: 18),
        ],
      ),
    ),
  );
}
