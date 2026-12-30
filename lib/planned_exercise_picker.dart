import 'package:material_ui/material_ui.dart';

import 'design_system.dart';

/// Local to the planning route. Logged exercises count once, even when they
/// are not part of the saved plan. Only the explicit save returns the draft.
class ExercisePlanDraft {
  ExercisePlanDraft(Set<String> initial, this.logged, this.onChange)
    : selected = {...initial};

  final Set<String> selected, logged;
  final VoidCallback onChange;

  bool contains(String name) =>
      logged.contains(name) || selected.contains(name);

  void toggle(String name) {
    if (logged.contains(name)) return;
    if (!selected.remove(name)) selected.add(name);
    onChange();
  }
}

class PlanFooter extends StatelessWidget {
  const PlanFooter(this.draft, {super.key});
  final ExercisePlanDraft draft;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      spacing: GymDesign.gap,
      children: [
        Expanded(
          flex: 2,
          child: FittedBox(
            alignment: Alignment.centerLeft,
            fit: BoxFit.scaleDown,
            child: Semantics(
              liveRegion: true,
              child: Text(
                '已选 ${draft.selected.union(draft.logged).length} 项',
                style: GymDesign.action,
              ),
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: FilledButton(
            onPressed: () => Navigator.pop(context, draft.selected),
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('保存安排', style: GymDesign.action),
            ),
          ),
        ),
      ],
    ),
  );
}
