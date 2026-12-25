import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'floor_theme.dart';

part 'workout_navigation_icon.dart';

// Declaration order is the shared bottom-bar index, including TrainingPage.leave.
enum WorkoutTab {
  floor('Floor', '今日训练'),
  week('Week', '一周训练'),
  progress('Progress', '训练进展'),
  home('Home', 'My Gym');

  const WorkoutTab(this.label, this.title);
  final String label, title;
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
        systemNavigationBarContrastEnforced: !dark,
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
          builder: (context, box) => Theme(
            data: Theme.of(context)
                .copyWith(splashFactory: NoSplash.splashFactory),
            child: NavigationBar(
              selectedIndex: index,
              height: 60,
              elevation: 0,
              backgroundColor: Colors.transparent,
              indicatorColor: Colors.transparent,
              overlayColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.pressed)
                    ? Colors.transparent
                    : null,
              ),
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
                    icon: _TabIcon(
                      tab,
                      index == tab.index,
                      colors.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
