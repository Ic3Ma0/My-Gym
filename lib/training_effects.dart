import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';

class TrainingCard extends StatelessWidget {
  const TrainingCard({super.key, required this.child, this.featured = false});
  final Widget child;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Material(
        color: featured ? raisedPanel : panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: featured ? brandColors.outline : panelLine),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: const EdgeInsets.all(1), child: child),
      ),
    );
  }
}
