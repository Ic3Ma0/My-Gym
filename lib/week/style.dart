import 'report.dart';

import 'package:material_ui/material_ui.dart';

import '../brand_theme.dart';
import '../floor_header_type.dart';
import '../figure_picker.dart';
import '../pose_demo.dart';

Color gold(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xffd6bb87)
    : const Color(0xff896421);

const heading = TextStyle(fontSize: 17, fontWeight: FontWeight.w700);

Widget reportCard(
  BuildContext context,
  Widget child, {
  VoidCallback? onTap,
  bool overview = false,
  EdgeInsets padding = const EdgeInsets.all(14),
}) {
  final c = Theme.of(context).colorScheme;
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(overview ? 16 : 19),
    side: overview
        ? BorderSide.none
        : BorderSide(color: c.outlineVariant.withValues(alpha: .65), width: .8),
  );
  final content = Padding(padding: padding, child: child);
  return Material(
    color: c.surfaceContainer,
    shape: shape,
    clipBehavior: Clip.antiAlias,
    child: onTap == null ? content : InkWell(onTap: onTap, child: content),
  );
}

Widget thumbnail(
  BuildContext context,
  String name,
  DemoFigure figure, {
  double size = 38,
}) {
  final asset = exerciseThumbnail(name, figure);
  final fallback = Icon(Icons.fitness_center, size: size * .65);
  return SizedBox.square(
    dimension: size,
    child: asset == null
        ? fallback
        : Image.asset(
            asset,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => fallback,
          ),
  );
}

Widget scaled(
  String text, {
  TextStyle? style,
  Alignment alignment = Alignment.center,
}) => FittedBox(
  fit: BoxFit.scaleDown,
  alignment: alignment,
  child: Text(text, style: style),
);

Future<T?> reportSheet<T>(
  BuildContext context,
  String title,
  List<Widget> children,
) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Theme.of(context).colorScheme.surface,
  builder: (ctx) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(15, 10, 15, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: heading)),
              const CloseButton(),
            ],
          ),
          const SizedBox(height: 6),
          ...children,
        ],
      ),
    ),
  ),
);

Widget dayTile(
  ReportHistory h,
  DateTime date, {
  required VoidCallback onTap,
  bool calendar = false,
  bool selected = false,
}) {
  final active = h.days.containsKey(date), enabled = !date.isAfter(h.today);
  final highlight = calendar ? selected : date == h.today;
  final best = h.recordSummary(date, includeWeight: false);
  return Builder(
    builder: (context) {
      final c = Theme.of(context).colorScheme;
      final ink = highlight
          ? gold(context)
          : enabled
          ? c.onSurface
          : c.onSurface.withValues(alpha: .32);
      final name = calendar && active ? h.focus(date).exercise : null;
      return Semantics(
        button: true,
        enabled: enabled,
        selected: highlight,
        label:
            '${dayName(date)}${active ? "，训练日" : ""}${best != null ? "，$best" : ""}',
        excludeSemantics: true,
        onTap: enabled ? onTap : null,
        child: Material(
          color: !calendar
              ? Colors.transparent
              : highlight
              ? gold(context).withValues(alpha: .12)
              : active
              ? c.onSurface.withValues(alpha: .14)
              : c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
            side: calendar && highlight
                ? BorderSide(color: gold(context), width: 1.5)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? onTap : null,
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: calendar ? 5 : 3,
                horizontal: 2,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (!calendar)
                    scaled(
                      weekday(date),
                      style: TextStyle(
                        fontFamily: brandFont,
                        fontWeight: FontWeight.w500,
                        fontSize: MediaQuery.sizeOf(context).width < 374
                            ? 12
                            : 14,
                        color: enabled ? c.onSurfaceVariant : ink,
                      ),
                    ),
                  if (calendar)
                    scaled(
                      '${date.day}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: ink,
                      ),
                    )
                  else
                    Container(
                      margin: const EdgeInsets.only(top: 3),
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: highlight
                            ? c.onSurface
                            : active
                            ? c.selectedFill
                            : null,
                        shape: highlight ? BoxShape.circle : BoxShape.rectangle,
                        borderRadius: highlight
                            ? null
                            : BorderRadius.circular(10),
                      ),
                      child: scaled(
                        '${date.day}',
                        style: TextStyle(
                          fontFamily: brandFont,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: highlight
                              ? c.surfaceContainer
                              : active
                              ? c.tertiary
                              : ink,
                        ),
                      ),
                    ),
                  if (calendar)
                    Expanded(
                      child: Center(
                        child: name == null
                            ? null
                            : FittedBox(
                                child: thumbnail(context, name, h.figure),
                              ),
                      ),
                    )
                  else
                    SizedBox(
                      height: 10,
                      child: Center(
                        child: best != null
                            ? Icon(
                                Icons.emoji_events_rounded,
                                color: gold(context),
                                size: 10,
                              )
                            : Icon(
                                Icons.circle,
                                size: 5,
                                color: active ? c.tertiary : Colors.transparent,
                              ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
