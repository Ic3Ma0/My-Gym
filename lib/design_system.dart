import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';

/// Shared hierarchy for training screens, sheets and compact selectors.
abstract final class GymDesign {
  static const gutter = 18.0;
  static const gap = 12.0;
  static const shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(14)),
  );
  static const heading = TextStyle(
    color: bodyWhite,
    fontSize: 22,
    fontWeight: FontWeight.w700,
  );
  static const title = TextStyle(fontSize: 17, fontWeight: FontWeight.w700);
  static const caption = TextStyle(fontSize: 13, color: mutedText);
  static const action = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);
  static const response = Duration(milliseconds: 120);

  static AnimationStyle sheetMotion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? AnimationStyle.noAnimation
      : const AnimationStyle(
          duration: Duration(milliseconds: 210),
          reverseDuration: Duration(milliseconds: 170),
        );

  // Keep dense numeric choices independent of the primary action's padding.
  static ButtonStyle choice(bool selected) => FilledButton.styleFrom(
    padding: EdgeInsets.zero,
    minimumSize: const Size(0, 48),
    textStyle: title,
    animationDuration: response,
    shape: shape,
    backgroundColor: selected ? controlFill : raisedPanel,
    foregroundColor: selected ? inkBlack : bodyWhite,
    overlayColor: selected ? inkBlack : bodyWhite,
  );

  static ThemeData theme() {
    final base = buildBrandTheme();
    final primary = FilledButton.styleFrom(
      backgroundColor: graphite,
      foregroundColor: bodyWhite,
      disabledBackgroundColor: raisedPanel,
      disabledForegroundColor: const Color(0xff969ba5),
      minimumSize: const Size(48, 48),
      textStyle: action,
      shape: shape,
      animationDuration: response,
      overlayColor: bodyWhite,
    );
    return base.copyWith(
      filledButtonTheme: FilledButtonThemeData(style: primary),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: bodyWhite,
          textStyle: action,
          shape: shape,
          animationDuration: response,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: controlFill,
          shape: shape,
          animationDuration: response,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        modalBackgroundColor: base.colorScheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: panelLine,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      appBarTheme: const AppBarThemeData(
        backgroundColor: inkBlack,
        scrolledUnderElevation: 0,
        titleTextStyle: heading,
      ),
      listTileTheme: const ListTileThemeData(
        titleTextStyle: title,
        subtitleTextStyle: caption,
        iconColor: mutedText,
      ),
    );
  }
}
