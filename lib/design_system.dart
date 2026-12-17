import 'package:material_ui/material_ui.dart';

import 'floor_theme.dart';

/// Shared hierarchy for training screens, sheets and compact selectors.
abstract final class GymDesign {
  static const gutter = 18.0;
  static const gap = 12.0;
  static const shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(14)),
  );
  static const heading = TextStyle(fontSize: 22, fontWeight: FontWeight.w700);
  static const title = TextStyle(fontSize: 17, fontWeight: FontWeight.w700);
  static const caption = TextStyle(fontSize: 13);
  static const action = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);
  static const response = Duration(milliseconds: 120);

  static AnimationStyle sheetMotion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? AnimationStyle.noAnimation
      : const AnimationStyle(
          duration: Duration(milliseconds: 210),
          reverseDuration: Duration(milliseconds: 170),
        );

  static ThemeData theme([Brightness brightness = Brightness.light]) =>
      FloorTheme.theme(brightness);
}
