import 'package:material_ui/material_ui.dart';

import '../figure_picker.dart';
import '../muscle_map.dart';
import '../training_overview.dart';
import 'report.dart';
import 'style.dart';

class MuscleCard extends StatelessWidget {
  const MuscleCard({
    super.key,
    required this.rowHeight,
    required this.history,
    required this.stats,
    required this.onTrain,
  });
  final double rowHeight;
  final ReportHistory history;
  final WeekMuscles stats;
  final ValueChanged<Muscle> onTrain;

  Future<void> details(BuildContext context, RegionStats group) async {
    final muscles = Muscle.values.where((m) => m.floorFocus == group.focus);
    final options = history.options;
    final picked = await reportSheet<Muscle>(
      context,
      '${group.focus.label} · ${setCount(group.total)} 组',
      [
        Text(
          '练了 ${group.days.length} 天  ·  主练 ${group.primary} 组，协同折算 ${setCount(group.secondary)} 组',
        ),
        const SizedBox(height: 12),
        if (group.exercises.isNotEmpty)
          reportCard(
            context,
            padding: EdgeInsets.zero,
            Column(
              children: [
                for (final entry in group.exercises.entries)
                  ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                    leading: thumbnail(context, entry.key, history.figure),
                    title: Text(
                      entry.key,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      '${entry.value.first.primary ? "主练" : "协同"} · ${entry.value.map((v) => shortDate(trainingDay(v.set.time))).toSet().join("、")}',
                    ),
                    trailing: Text('${entry.value.length} 组  ›'),
                    children: [
                      for (final v in entry.value)
                        Padding(
                          padding: const EdgeInsets.all(6),
                          child: Text(
                            '${shortDate(trainingDay(v.set.time))}   ${v.set.result(options.weight(v.set.kg), options.unit)}',
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        const Text('协同肌群每组计 0.5 组。', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 16),
        for (final m in muscles)
          FilledButton(
            onPressed: () => Navigator.pop(context, m),
            child: Text(muscles.length == 1 ? '去训练' : m.label),
          ),
      ],
    );
    if (context.mounted && picked != null) onTrain(picked);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final groups = stats.sorted;
    final secondary = c.onSurface.withValues(alpha: .36);
    return reportCard(
      context,
      overview: true,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      Column(
        children: [
          Row(
            children: [
              Expanded(
                child: scaled(
                  '肌群分布',
                  alignment: Alignment.centerLeft,
                  style: heading,
                ),
              ),
              for (final label in ['主练', '协同']) ...[
                const SizedBox(width: 7),
                Icon(
                  Icons.circle,
                  size: 8,
                  color: label == '主练' ? c.onSurface : secondary,
                ),
                const SizedBox(width: 3),
                Text(label, style: const TextStyle(fontSize: 11)),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                flex: 11,
                child: LayoutBuilder(
                  builder: (ctx, box) => Center(
                    child: BodyMap(
                      figure: history.figure,
                      counts: stats.counts,
                      height: ((box.maxWidth - 8) / .824).clamp(
                        0.0,
                        rowHeight * groups.length,
                      ),
                      figureView: (back) {
                        final painter = _Highlight(
                          _contours(history.figure, back),
                          stats.counts,
                          c.brightness == Brightness.dark
                              ? const Color(0xffffbc40)
                              : const Color(0xffd38d00),
                        );
                        return LayoutBuilder(
                          builder: (_, bounds) => GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapUp: (d) {
                              final x = d.localPosition.dx / bounds.maxWidth;
                              final point = Offset(
                                (x > .5 ? 1 - x : x) * 552,
                                d.localPosition.dy / bounds.maxHeight * 1320,
                              );
                              for (final e in painter.paths.entries) {
                                if (e.value.contains(point)) {
                                  details(
                                    context,
                                    stats.groups[e.key.floorFocus]!,
                                  );
                                  break;
                                }
                              }
                            },
                            child: Image.asset(
                              'assets/demo-figures/motion-${history.figure.name}-${back ? "back" : "front"}.webp',
                              fit: BoxFit.fill,
                              frameBuilder: (_, image, frame, _) => CustomPaint(
                                foregroundPainter: frame == null
                                    ? null
                                    : painter,
                                child: image,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 10,
                child: Column(
                  children: [
                    for (final g in groups)
                      Semantics(
                        button: true,
                        label: '${g.focus.label} ${setCount(g.total)} 组',
                        child: InkWell(
                          onTap: () => details(context, g),
                          child: SizedBox(
                            height: MediaQuery.textScalerOf(context)
                                .scale(18)
                                .clamp(rowHeight, double.infinity),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: scaled(
                                    g.focus.label,
                                    alignment: Alignment.centerLeft,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 6,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: SizedBox(
                                      height: 6,
                                      child: ColoredBox(
                                        color: c.onSurface.withValues(
                                          alpha: .1,
                                        ),
                                        child: Row(
                                          children: [
                                            if (g.primary > 0)
                                              spacerBar(
                                                g.primary * 2,
                                                c.onSurface,
                                              ),
                                            if (g.secondary > 0)
                                              spacerBar(
                                                (g.secondary * 2).round(),
                                                secondary,
                                              ),
                                            if (groups.first.total > g.total)
                                              Spacer(
                                                flex:
                                                    ((groups.first.total -
                                                                g.total) *
                                                            2)
                                                        .round(),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: scaled(
                                    g.total == 0 ? '–' : setCount(g.total),
                                    alignment: Alignment.centerRight,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Widget spacerBar(int value, Color color) => Expanded(
  flex: value,
  child: ColoredBox(color: color, child: const SizedBox.expand()),
);

class _Highlight extends CustomPainter {
  _Highlight(this.paths, this.counts, this.color);
  final Map<Muscle, Path> paths;
  final Map<Muscle, double> counts;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 552, size.height / 1320);
    for (int i = 0; i < 2; i++) {
      for (final e in paths.entries) {
        final n = counts[e.key] ?? 0;
        if (n > 0) {
          canvas.drawPath(
            e.value,
            Paint()
              ..color = color.withValues(
                alpha: .52 + .32 * (n / e.key.target).clamp(0, 1),
              ),
          );
        }
      }
      canvas.translate(552, 0);
      canvas.scale(-1, 1);
    }
  }

  @override
  bool shouldRepaint(_Highlight old) => old != this;
}

// Orthographic views of the motion-b bodyweight squat at frame zero.
// Trace one side in the 552 × 1320 asset. Paint and taps mirror the same paths.
Map<Muscle, Path> _contours(DemoFigure figure, bool back) {
  final female = figure == DemoFigure.female;
  if (back) {
    return {
      Muscle.shoulders: female
          ? (Path()
              ..moveTo(192, 253)
              ..quadraticBezierTo(133, 214, 118, 280)
              ..quadraticBezierTo(112, 301, 124, 328)
              ..quadraticBezierTo(159, 301, 192, 253)
              ..close())
          : (Path()
              ..moveTo(183, 253)
              ..cubicTo(116, 225, 64, 280, 81, 345)
              ..quadraticBezierTo(146, 301, 183, 253)
              ..close()),
      Muscle.triceps: female
          ? (Path()
              ..moveTo(154, 308)
              ..quadraticBezierTo(101, 355, 119, 409)
              ..quadraticBezierTo(130, 383, 134, 383)
              ..lineTo(145, 454)
              ..quadraticBezierTo(194, 384, 154, 308)
              ..close())
          : (Path()
              ..moveTo(127, 317)
              ..quadraticBezierTo(54, 357, 65, 446)
              ..lineTo(86, 401)
              ..lineTo(103, 484)
              ..quadraticBezierTo(161, 430, 127, 317)
              ..close()),
      Muscle.back: female
          ? (Path()
              ..moveTo(271, 168)
              ..quadraticBezierTo(237, 216, 174, 235)
              ..quadraticBezierTo(202, 244, 201, 253)
              ..quadraticBezierTo(184, 283, 161, 306)
              ..cubicTo(181, 432, 240, 456, 270, 536)
              ..close())
          : (Path()
              ..moveTo(271, 166)
              ..quadraticBezierTo(233, 209, 157, 241)
              ..quadraticBezierTo(182, 240, 190, 254)
              ..quadraticBezierTo(137, 308, 134, 335)
              ..cubicTo(153, 451, 192, 464, 271, 557)
              ..close()),
      Muscle.glutes: Path()
        ..moveTo(271, 620)
        ..cubicTo(256, 515, 154, 505, 162, 630)
        ..quadraticBezierTo(165, 682, 185, 700)
        ..quadraticBezierTo(269, 716, 271, 666)
        ..close(),
      Muscle.hamstrings: Path()
        ..moveTo(187, 710)
        ..quadraticBezierTo(229, 716, 257, 697)
        ..quadraticBezierTo(251, 819, 210, 926)
        ..quadraticBezierTo(188, 892, 151, 918)
        ..quadraticBezierTo(124, 782, 187, 710)
        ..close(),
      Muscle.calves: Path()
        ..moveTo(152, 932)
        ..quadraticBezierTo(187, 907, 204, 931)
        ..quadraticBezierTo(250, 1020, 193, 1093)
        ..lineTo(178, 1062)
        ..cubicTo(114, 1120, 91, 1015, 152, 932)
        ..close(),
    };
  }
  return {
    Muscle.shoulders: female
        ? (Path()
            ..moveTo(196, 251)
            ..cubicTo(131, 213, 97, 281, 128, 347)
            ..quadraticBezierTo(157, 333, 196, 251)
            ..close())
        : (Path()
            ..moveTo(180, 258)
            ..cubicTo(115, 219, 47, 296, 94, 382)
            ..quadraticBezierTo(129, 357, 180, 258)
            ..close()),
    Muscle.chest: female
        ? (Path()
            ..moveTo(271, 272)
            ..lineTo(201, 255)
            ..quadraticBezierTo(182, 278, 171, 310)
            ..quadraticBezierTo(199, 313, 182, 347)
            ..cubicTo(169, 424, 263, 410, 271, 347)
            ..close())
        : (Path()
            ..moveTo(271, 271)
            ..lineTo(187, 258)
            ..quadraticBezierTo(164, 286, 145, 334)
            ..cubicTo(173, 424, 266, 398, 271, 365)
            ..close()),
    Muscle.biceps: female
        ? (Path()
            ..moveTo(170, 317)
            ..quadraticBezierTo(111, 375, 135, 459)
            ..quadraticBezierTo(183, 418, 170, 317)
            ..close())
        : (Path()
            ..moveTo(143, 343)
            ..quadraticBezierTo(61, 415, 110, 497)
            ..quadraticBezierTo(174, 454, 143, 343)
            ..close()),
    Muscle.abs: Path()
      ..moveTo(271, 386)
      ..quadraticBezierTo(235, 396, 207, 412)
      ..quadraticBezierTo(224, 494, 232, 526)
      ..lineTo(268, 610)
      ..close(),
    Muscle.quads: Path()
      ..moveTo(179, 595)
      ..cubicTo(117, 686, 111, 787, 152, 862)
      ..quadraticBezierTo(178, 868, 195, 893)
      ..quadraticBezierTo(232, 857, 225, 801)
      ..quadraticBezierTo(205, 714, 179, 595)
      ..close(),
  };
}
