import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'floor_theme.dart';

// Declaration order is the shared bottom-bar index, including TrainingPage.leave.
enum WorkoutTab {
  floor('Floor', '今日训练', Icons.fitness_center),
  week('Week', '一周训练', Icons.calendar_today_outlined),
  progress('Progress', '训练进展', Icons.bar_chart_rounded),
  home('Home', 'My Gym', Icons.home_outlined);

  const WorkoutTab(this.label, this.title, this.icon);
  final String label, title;
  final IconData icon;
}

class WorkoutNavigation extends StatelessWidget {
  const WorkoutNavigation({
    super.key,
    required this.index,
    required this.onSelect,
  });
  final int index;
  final ValueChanged<int> onSelect;
  WidgetStateProperty<TextStyle?> _labels(
    BuildContext context,
    double barWidth,
  ) {
    final theme = Theme.of(context).navigationBarTheme.labelTextStyle;
    final style =
        theme?.resolve({WidgetState.selected}) ??
        const TextStyle(fontWeight: FontWeight.w600);
    final measure = TextPainter(
      text: TextSpan(
        text: WorkoutTab.progress.label,
        style: style.copyWith(fontSize: 12),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
    )..layout();
    final width = barWidth / WorkoutTab.values.length;
    final size = 12 * ((width - 2) / measure.width).clamp(0.0, 1.0);
    measure.dispose();
    return WidgetStateProperty.resolveWith(
      (states) => (theme?.resolve(states) ?? style).copyWith(fontSize: size),
    );
  }

  @override
  Widget build(BuildContext context) =>
      SafeArea(top: false, child: _floor(context));
  Widget _floor(BuildContext context) {
    final colors = context.floorColors;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 5, 12, 4),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: colors.surfaceContainer.withValues(alpha: .85),
        border: Border.all(color: colors.onSurface.withValues(alpha: .09)),
        borderRadius: BorderRadius.circular(34),
      ),
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            PositionedDirectional(
              start: index * box.maxWidth / WorkoutTab.values.length,
              top: 0,
              bottom: 0,
              width: box.maxWidth / WorkoutTab.values.length,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: context.accentGold.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(26),
                ),
              ),
            ),
            NavigationBar(
              selectedIndex: index,
              height: 55,
              elevation: 0,
              labelPadding: EdgeInsets.zero,
              labelTextStyle: _labels(context, box.maxWidth),
              animationDuration: Duration.zero,
              onDestinationSelected: onSelect,
              destinations: [
                for (final tab in WorkoutTab.values)
                  NavigationDestination(
                    label: tab.label,
                    icon: tab == WorkoutTab.floor && index == tab.index
                        ? Image(
                            image: brandLogo,
                            color: context.accentGold,
                            width: 32,
                            height: 30,
                            excludeFromSemantics: true,
                          )
                        : Icon(tab.icon),
                    selectedIcon: tab == WorkoutTab.home
                        ? const Icon(Icons.home_rounded)
                        : null,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
