import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';

/// Only the Floor route and its sheets use the system palette.
class FloorTheme extends StatelessWidget {
  const FloorTheme({super.key, required this.child});
  final Widget child;

  static ThemeData _theme(Brightness brightness) {
    final light = brightness == Brightness.light;
    final surface = light ? const Color(0xfff5f6f8) : const Color(0xff111214);
    final text = light ? const Color(0xff18191b) : const Color(0xfff5f5f6);
    final subtle = light ? const Color(0xff565960) : const Color(0xffc3c4c8);
    final card = light ? Colors.white : const Color(0xff1d1e21);
    final raised = light ? const Color(0xffe8e9ec) : const Color(0xff303135);
    final line = light ? const Color(0xffd6d8dd) : const Color(0xff424347);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: text,
          brightness: brightness,
          dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
        ).copyWith(
          primary: text,
          onPrimary: surface,
          primaryContainer: raised,
          onPrimaryContainer: text,
          secondary: text,
          onSecondary: surface,
          secondaryContainer: raised,
          onSecondaryContainer: text,
          tertiary: light ? const Color(0xff87641d) : gold,
          surface: surface,
          onSurface: text,
          onSurfaceVariant: subtle,
          surfaceTint: Colors.transparent,
          surfaceContainerLow: card,
          surfaceContainer: card,
          surfaceContainerHigh: raised,
          surfaceContainerHighest: line,
          outlineVariant: line,
          outline: subtle,
        );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    final overlay =
        (light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light)
            .copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: surface,
              systemNavigationBarIconBrightness: light
                  ? Brightness.dark
                  : Brightness.light,
            );
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: surface,
      appBarTheme: AppBarThemeData(
        backgroundColor: surface,
        foregroundColor: text,
        scrolledUnderElevation: 0,
        systemOverlayStyle: overlay,
      ),
      dividerColor: line,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: text,
          foregroundColor: surface,
          minimumSize: const Size(48, 48),
          shape: shape,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: shape,
          side: BorderSide(color: line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        border: const OutlineInputBorder(),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        modalBackgroundColor: card,
        dragHandleColor: subtle,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        iconTheme: WidgetStatePropertyAll(IconThemeData(color: text, size: 21)),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(
            fontFamily: brandFont,
            color: text,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  static final _light = _theme(Brightness.light);
  static final _dark = _theme(Brightness.dark);
  @override
  Widget build(BuildContext context) {
    final theme = MediaQuery.platformBrightnessOf(context) == Brightness.light
        ? _light
        : _dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: theme.appBarTheme.systemOverlayStyle!,
      child: Theme(data: theme, child: child),
    );
  }
}

extension FloorColors on BuildContext {
  ColorScheme get floorColors => Theme.of(this).colorScheme;
  Color get accentGold => floorColors.brightness == Brightness.light
      ? const Color(0xffbd932d)
      : const Color(0xffdfbe65);
}

// Routes live above the local Theme. Read brightness again while a sheet is open.
WidgetBuilder floorRoute(WidgetBuilder builder) =>
    (_) => FloorTheme(child: Builder(builder: builder));

// A modal route captures the opening Theme. Keep its own Material transparent
// so the handle and the content repaint together on an appearance change.
WidgetBuilder floorSheet(WidgetBuilder builder) => floorRoute(
  (context) => Material(
    key: const ValueKey('floor-sheet'),
    color: context.floorColors.surfaceContainer,
    borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
    clipBehavior: Clip.antiAlias,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 4,
          margin: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: context.floorColors.onSurfaceVariant.withValues(alpha: .55),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Flexible(child: Builder(builder: builder)),
      ],
    ),
  ),
);
