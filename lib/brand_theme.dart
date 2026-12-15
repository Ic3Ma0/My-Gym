import 'package:material_ui/material_ui.dart';

const brandFont = 'Manrope';
const trainingNumberFont = 'Barlow';
const brandLogo = AssetImage('assets/brand/one-more-set.png');
const inkBlack = Color(0xff090a0c);
const gold = Color(0xffd6bb87);
const graphite = Color(0xff595f68);
const controlFill = Color(0xffd4d7dc);
const panel = Color(0xff1b1d21);
const raisedPanel = Color(0xff272a30);
const panelLine = Color(0xff41454d);
const bodyWhite = Color(0xfff7f8fa);
const mutedText = Color(0xffc1c5ce);

const brandColors = ColorScheme(
  brightness: Brightness.dark,
  primary: controlFill,
  onPrimary: inkBlack,
  primaryContainer: bodyWhite,
  onPrimaryContainer: inkBlack,
  secondary: controlFill,
  onSecondary: inkBlack,
  secondaryContainer: controlFill,
  onSecondaryContainer: inkBlack,
  tertiary: bodyWhite,
  onTertiary: inkBlack,
  surface: inkBlack,
  surfaceTint: Colors.transparent,
  onSurface: bodyWhite,
  onSurfaceVariant: mutedText,
  surfaceContainerLowest: inkBlack,
  surfaceContainerLow: Color(0xff15171a),
  surfaceContainer: panel,
  surfaceContainerHigh: raisedPanel,
  surfaceContainerHighest: Color(0xff363a42),
  surfaceBright: Color(0xff40444c),
  outline: Color(0xff888e99),
  outlineVariant: panelLine,
  inverseSurface: bodyWhite,
  onInverseSurface: inkBlack,
  inversePrimary: Color(0xff42464e),
  error: Color(0xffffa39e),
  onError: inkBlack,
);

ThemeData buildBrandTheme() => ThemeData(
  colorScheme: brandColors,
  scaffoldBackgroundColor: inkBlack,
  cardTheme: const CardThemeData(color: panel, elevation: 0),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: graphite,
      foregroundColor: bodyWhite,
    ),
  ),
  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: panel,
    indicatorColor: controlFill,
    iconTheme: WidgetStateProperty.resolveWith(
      (states) => IconThemeData(
        color: states.contains(WidgetState.selected) ? inkBlack : mutedText,
      ),
    ),
    labelTextStyle: WidgetStateProperty.resolveWith(
      (states) => TextStyle(
        color: states.contains(WidgetState.selected) ? bodyWhite : mutedText,
        fontFamily: brandFont,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
    ),
  ),
  inputDecorationTheme: const InputDecorationTheme(
    filled: true,
    fillColor: panel,
    border: OutlineInputBorder(),
  ),
);
