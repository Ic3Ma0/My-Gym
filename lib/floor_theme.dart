import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'floor_header_type.dart';

/// Floor routes share the application palette, including open sheets.
class FloorTheme extends StatelessWidget {
  const FloorTheme({super.key, required this.child});
  final Widget child;

  static ThemeData _theme(Brightness brightness) {
    final light = brightness == Brightness.light;
    final surface = light ? const Color(0xfff5f6f8) : const Color(0xff17191c);
    final text = light ? const Color(0xff18191b) : const Color(0xfff1f1f2);
    final subtle = light ? const Color(0xff565960) : const Color(0xffaeb3bb);
    final card = light ? Colors.white : const Color(0xff22252a);
    final raised = light ? const Color(0xffe8e9ec) : const Color(0xff30343a);
    final line = light ? const Color(0xffd6d8dd) : const Color(0xff363a40);
    final accent = light ? const Color(0xff87641d) : const Color(0xffdfc18b);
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
          tertiary: accent,
          onTertiary: light ? null : surface,
          surface: surface,
          surfaceDim: light ? null : surface,
          surfaceBright: light ? null : line,
          onSurface: text,
          onSurfaceVariant: subtle,
          surfaceTint: Colors.transparent,
          surfaceContainerLowest: light ? null : surface,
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
              systemNavigationBarContrastEnforced: light,
              systemNavigationBarIconBrightness: light
                  ? Brightness.dark
                  : Brightness.light,
            );
    return ThemeData(
      colorScheme: scheme,
      applyElevationOverlayColor: false,
      scaffoldBackgroundColor: surface,
      cardTheme: CardThemeData(color: card, elevation: 0),
      appBarTheme: AppBarThemeData(
        backgroundColor: surface,
        foregroundColor: text,
        scrolledUnderElevation: 0,
        systemOverlayStyle: overlay,
      ),
      dividerColor: line,
      chipTheme: light
          ? null
          : ChipThemeData(
              backgroundColor: card,
              selectedColor: scheme.selectedFill,
              secondarySelectedColor: scheme.selectedFill,
              checkmarkColor: accent,
              side: WidgetStateBorderSide.resolveWith(
                (states) => BorderSide(
                  color: states.contains(WidgetState.selected)
                      ? focusBorder
                      : line,
                ),
              ),
            ),
      snackBarTheme: light
          ? null
          : SnackBarThemeData(
              backgroundColor: raised,
              contentTextStyle: TextStyle(color: text, fontSize: 14),
              actionTextColor: accent,
              closeIconColor: text,
            ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: light ? graphite : const Color(0xff626c79),
          foregroundColor: bodyWhite,
          disabledBackgroundColor: light ? null : raised,
          disabledForegroundColor: light ? null : subtle,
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
        fillColor: light ? card : raised,
        border: const OutlineInputBorder(),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        modalBackgroundColor: card,
        dragHandleColor: subtle,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: light ? Colors.transparent : surface,
        indicatorColor: Colors.transparent,
        iconTheme: WidgetStatePropertyAll(IconThemeData(color: text, size: 21)),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(
            fontFamily: brandFont,
            color: text,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  static final _light = _theme(Brightness.light);
  static final _dark = _theme(Brightness.dark);
  static ThemeData theme(Brightness brightness) =>
      brightness == Brightness.light ? _light : _dark;

  @override
  Widget build(BuildContext context) => child;
}

extension FloorColors on BuildContext {
  ColorScheme get floorColors => Theme.of(this).colorScheme;
  // Applied with srcATop only to transparent exercise and equipment artwork.
  Color? get trainingImageTint => floorColors.brightness == Brightness.dark
      ? const Color(0x40ffffff)
      : null;

  Color get accentGold => floorColors.brightness == Brightness.light
      ? const Color(0xffbd932d)
      : floorColors.tertiary;
}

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
