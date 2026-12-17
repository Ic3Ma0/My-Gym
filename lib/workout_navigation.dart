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
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: index == 0
        ? _floor(context)
        : Padding(
            padding: const EdgeInsets.fromLTRB(12, 3, 12, 4),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: panelLine),
              ),
              child: Padding(
                padding: const EdgeInsets.all(1),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: LayoutBuilder(
                    builder: (context, constraints) => NavigationBar(
                      height: 64,
                      indicatorColor: index == 2
                          ? Colors.transparent
                          : controlFill,
                      labelPadding: const EdgeInsets.only(top: 2),
                      labelTextStyle: _labels(context, constraints.maxWidth),
                      animationDuration: Duration.zero,
                      selectedIndex: index,
                      onDestinationSelected: onSelect,
                      destinations: const [
                        NavigationDestination(
                          icon: Icon(Icons.fitness_center),
                          label: 'Floor',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.calendar_month_outlined),
                          label: 'Week',
                        ),
                        NavigationDestination(
                          icon: _HomeIcon(selected: false),
                          selectedIcon: _HomeIcon(selected: true),
                          label: 'Home',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.show_chart),
                          label: 'Progress',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.person_outline_rounded),
                          selectedIcon: Icon(Icons.person_rounded),
                          label: 'Me',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
  );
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
              start: 0,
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
              height: 55,
              elevation: 0,
              labelPadding: EdgeInsets.zero,
              labelTextStyle: _labels(context, box.maxWidth),
              animationDuration: Duration.zero,
              onDestinationSelected: onSelect,
              destinations: [
                NavigationDestination(
                  icon: Image(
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
                  label: 'Home',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.bar_chart_rounded),
                  label: 'Progress',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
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

class _HomeIcon extends StatelessWidget {
  const _HomeIcon({required this.selected});
  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
    width: 50,
    height: 38,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(19),
      border: Border.all(color: selected ? controlFill : panelLine),
      color: selected ? controlFill : inkBlack,
    ),
    child: Icon(
      selected ? Icons.home_rounded : Icons.home_outlined,
      size: 29,
      color: selected ? inkBlack : mutedText,
    ),
  );
}
