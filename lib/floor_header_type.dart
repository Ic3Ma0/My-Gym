import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';

/// Keep the fill as real text. The outline underneath rounds the terminals
/// even when the platform falls back to its standard Chinese font.
class FloorHeaderText extends StatelessWidget {
  const FloorHeaderText(
    this.label,
    this.size, {
    super.key,
    this.color,
    this.heading = false,
    this.semanticsLabel,
  });

  final String label;
  final double size;
  final Color? color;
  final bool heading;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final inherited = DefaultTextStyle.of(context).style;
    final ink =
        color ?? inherited.color ?? Theme.of(context).colorScheme.onSurface;
    final style = inherited.copyWith(
      fontFamily: brandFont,
      fontFamilyFallback: const [
        'Yuanti SC',
        'PingFang SC',
        'sans-serif-rounded',
      ],
      fontWeight: FontWeight.w200,
      color: ink,
      fontSize: size,
      height: 1.25,
      letterSpacing: .4,
    );
    // Keep Latin and fallback Chinese headings on the same baseline.
    final strut = heading
        ? StrutStyle.fromTextStyle(style, forceStrutHeight: true)
        : null;
    final scaler = MediaQuery.textScalerOf(context);
    final outline = Theme.of(context).platform == TargetPlatform.iOS
        ? .045
        : .022;
    final bold = MediaQuery.boldTextOf(context);
    return Stack(
      children: [
        if (!bold)
          Positioned.fill(
            child: ExcludeSemantics(
              child: RichText(
                textScaler: scaler,
                strutStyle: strut,
                text: TextSpan(
                  text: label,
                  style: style.copyWith(
                    foreground: Paint()
                      ..color = ink
                      ..style = PaintingStyle.stroke
                      ..strokeJoin = StrokeJoin.round
                      ..strokeCap = StrokeCap.round
                      ..strokeWidth =
                          scaler.scale(size) * (outline + (heading ? .014 : 0)),
                  ),
                ),
              ),
            ),
          ),
        Text(
          label,
          style: style,
          strutStyle: strut,
          semanticsLabel: semanticsLabel,
        ),
      ],
    );
  }
}

extension ContentSelection on ColorScheme {
  Color get selectedFill => brightness == Brightness.dark
      ? const Color(0xff362e20)
      : const Color(0xfffff6e3);
}

const focusBorder = Color(0xffcca040);
