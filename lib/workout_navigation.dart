import 'package:flutter/services.dart';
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
    final colors = context.floorColors;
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
      (states) => (theme?.resolve(states) ?? style).copyWith(
        fontSize: size,
        color: states.contains(WidgetState.selected)
            ? colors.tertiary
            : colors.onSurfaceVariant,
      ),
    );
  }

  // The transparent Material indicator still reserves 32 px of height.
  Widget _icon(WorkoutTab tab, Color color, {bool selected = false}) =>
      Transform.translate(
        offset: const Offset(0, 3),
        child: selected && tab == WorkoutTab.floor
            ? Image(
                image: brandLogo,
                color: color,
                width: 32,
                height: 30,
                excludeFromSemantics: true,
              )
            : Icon(
                selected && tab == WorkoutTab.home
                    ? Icons.home_rounded
                    : tab.icon,
                color: color,
              ),
      );

  @override
  Widget build(BuildContext context) {
    final colors = context.floorColors;
    final dark = colors.brightness == Brightness.dark;
    final background = dark
        ? Theme.of(context).navigationBarTheme.backgroundColor ??
              colors.surfaceContainer
        : colors.surfaceContainer;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        systemNavigationBarColor: background,
        systemNavigationBarContrastEnforced: dark ? false : null,
        systemNavigationBarIconBrightness: dark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          border: Border(
            top: BorderSide(
              width: 0,
              color: colors.onSurface.withValues(alpha: .12),
            ),
          ),
        ),
        // NavigationBar applies SafeArea inside its transparent Material.
        child: LayoutBuilder(
          builder: (context, box) => NavigationBar(
            selectedIndex: index,
            height: 60,
            elevation: 0,
            backgroundColor: Colors.transparent,
            indicatorColor: Colors.transparent,
            labelPadding: const EdgeInsets.only(bottom: 3),
            labelTextStyle: _labels(
              context,
              box.maxWidth - MediaQuery.paddingOf(context).horizontal,
            ),
            animationDuration: Duration.zero,
            onDestinationSelected: onSelect,
            destinations: [
              for (final tab in WorkoutTab.values)
                NavigationDestination(
                  label: tab.label,
                  icon: _icon(tab, colors.onSurfaceVariant),
                  selectedIcon: _icon(
                    tab,
                    tab == WorkoutTab.floor
                        ? context.accentGold
                        : colors.tertiary,
                    selected: true,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
