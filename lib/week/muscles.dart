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
                            '${shortDate(trainingDay(v.set.time))}   ${options.weight(v.set.kg)} ${options.unit} × ${v.set.reps} 次',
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
                      brightBase: true,
                      muscleOverlay: (back) {
                        final painter = _Highlight(
                          _contours(history.figure, back),
                          stats.counts,
                          gold(context),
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
                            child: CustomPaint(painter: painter),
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
                alpha: .33 + .4 * (n / e.key.target).clamp(0, 1),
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

// Coordinates are in the original 552 × 1320 front/back renders.
// Each path describes the left half. Keep the midline free for definition.
Map<Muscle, Path> _contours(DemoFigure figure, bool back) {
  if (figure == DemoFigure.male) return standingPaths(back);
  const arm = 19.0;
  return {
    Muscle.shoulders: Path()
      ..moveTo(171 + arm, 259)
      ..cubicTo(128 + arm, 267, 107 + arm, 294, 108 + arm, 342)
      ..quadraticBezierTo(133 + arm, 321, 151 + arm, 327)
      ..quadraticBezierTo(158 + arm, 288, 186 + arm, 270)
      ..close(),
    if (!back) ...{
      Muscle.chest: Path()
        ..moveTo(271, 278)
        ..quadraticBezierTo(235, 266, 191, 275)
        ..quadraticBezierTo(165, 297, 161 + arm, 332)
        ..cubicTo(173 + arm, 383, 219, 415, 270, 361)
        ..close(),
      Muscle.biceps: Path()
        ..moveTo(149 + arm, 333)
        ..cubicTo(106 + arm, 337, 95 + arm, 393, 94 + arm, 450)
        ..cubicTo(125 + arm, 445, 162 + arm, 387, 149 + arm, 333)
        ..close(),
      Muscle.abs: Path()
        ..moveTo(270, 374)
        ..quadraticBezierTo(226, 399, 178 + arm, 378)
        ..quadraticBezierTo(199 + arm, 443, 193 + arm, 512)
        ..quadraticBezierTo(211, 548, 269, 585)
        ..close(),
      Muscle.quads: Path()
        ..moveTo(166, 614)
        ..cubicTo(145, 704, 166, 823, 192, 855)
        ..quadraticBezierTo(208, 835, 228, 846)
        ..quadraticBezierTo(252, 806, 260, 706)
        ..quadraticBezierTo(219, 680, 166, 614)
        ..close(),
    } else ...{
      Muscle.back: Path()
        ..moveTo(271, 218)
        ..quadraticBezierTo(242, 245, 184 + arm, 264)
        ..quadraticBezierTo(161 + arm, 316, 172 + arm, 379)
        ..quadraticBezierTo(189 + arm, 447, 265, 508)
        ..close(),
      Muscle.triceps: Path()
        ..moveTo(151 + arm, 332)
        ..quadraticBezierTo(112 + arm, 325, 98 + arm, 414)
        ..lineTo(111 + arm, 451)
        ..cubicTo(145 + arm, 430, 164 + arm, 381, 151 + arm, 332)
        ..close(),
      Muscle.glutes: Path()
        ..moveTo(267, 556)
        ..quadraticBezierTo(212, 553, 180, 584)
        ..cubicTo(139, 672, 178, 711, 263, 677)
        ..quadraticBezierTo(280, 624, 267, 556)
        ..close(),
      Muscle.hamstrings: Path()
        ..moveTo(165, 673)
        ..quadraticBezierTo(204, 709, 262, 683)
        ..quadraticBezierTo(251, 788, 220, 858)
        ..quadraticBezierTo(215, 814, 180, 866)
        ..quadraticBezierTo(158, 785, 165, 673)
        ..close(),
      Muscle.calves: Path()
        ..moveTo(181, 911)
        ..cubicTo(141, 967, 157, 1042, 178, 1092)
        ..quadraticBezierTo(189, 1048, 215, 1032)
        ..quadraticBezierTo(234, 991, 219, 916)
        ..quadraticBezierTo(202, 941, 181, 911)
        ..close(),
    },
  };
}
