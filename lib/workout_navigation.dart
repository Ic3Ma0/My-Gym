import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'floor_theme.dart';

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
      text: TextSpan(text: 'Progress', style: style.copyWith(fontSize: 12)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
    )..layout();
    final width = barWidth / 5;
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
              start: index * box.maxWidth / 5,
              top: 0,
              bottom: 0,
              width: box.maxWidth / 5,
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
                NavigationDestination(
                  icon: index != 0
                      ? const Icon(Icons.fitness_center)
                      : Image(
                          image: brandLogo,
                          color: context.accentGold,
                          width: 32,
                          height: 30,
                          excludeFromSemantics: true,
                        ),
                  label: 'Floor',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.calendar_today_outlined),
                  label: 'Week',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: 'Home',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.bar_chart_rounded),
                  label: 'Progress',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: 'Me',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
