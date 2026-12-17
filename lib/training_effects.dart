import 'package:material_ui/material_ui.dart';

class TrainingCard extends StatelessWidget {
  const TrainingCard({super.key, required this.child, this.featured = false});
  final Widget child;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: featured
                ? Theme.of(context).colorScheme.outlineVariant
                : Theme.of(context).colorScheme.outlineVariant
                      .withValues(alpha: .6),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: const EdgeInsets.all(1), child: child),
      ),
    );
  }
}
