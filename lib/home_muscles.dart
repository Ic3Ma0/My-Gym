import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:material_ui/material_ui.dart';

import 'figure_picker.dart';
import 'muscle_map.dart';
import 'muscle_orbit.dart';
import 'training_log.dart';
import 'training_overview.dart';

typedef _Group = ({
  DateTime day,
  String? workout,
  String exercise,
  bool primary,
});

class HomeMuscles extends StatelessWidget {
  const HomeMuscles({
    super.key,
    required this.rows,
    required this.data,
    required this.figure,
    required this.height,
  });

  final List<TrainingSet> rows;
  final TrainingOverview data;
  final DemoFigure figure;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: height * .47,
    height: height,
    child: Center(
      child: Transform.scale(
        scale: 1.075,
        child: _map(context, height, expand: true),
      ),
    ),
  );

  Widget _map(BuildContext context, double height, {required bool expand}) =>
      BodyMap(
        figure: figure,
        counts: data.coverage,
        summary: true,
        frontOnly: expand,
        brightBase: true,
        height: height,
        muscleOverlay: (back) {
          void select(Muscle muscle) {
            showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              isScrollControlled: true,
              useSafeArea: true,
              builder: (context) => _details(context, muscle),
            );
          }

          final overlay = _Coverage(figure, back, data.coverage, select);
          void open() {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                fullscreenDialog: true,
                builder: (context) => MuscleOrbit(
                  counts: data.coverage,
                  hasModel: figure == DemoFigure.male,
                  onSelect: select,
                  flat: LayoutBuilder(
                    builder: (context, box) => _map(
                      context,
                      (box.maxWidth - 12) / .824 > box.maxHeight
                          ? box.maxHeight
                          : (box.maxWidth - 12) / .824,
                      expand: false,
                    ),
                  ),
                ),
              ),
            );
          }

          return Semantics(
            label: expand ? '展开全身肌群图' : null,
            button: expand ? true : null,
            onTap: expand ? open : null,
            excludeSemantics: expand,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: expand ? open : null,
              excludeFromSemantics: true,
              onTapUp: expand
                  ? null
                  : (details) => overlay.select(details.localPosition),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  for (final layer in overlay.layers.entries)
                    IgnorePointer(
                      child: ClipPath(
                        clipper: _TierClip(layer.value),
                        child: figure == DemoFigure.male
                            ? standingTint(back, layer.key)
                            : ColorFiltered(
                                colorFilter: _tint(layer.key),
                                child: Image.asset(
                                  back ? figure.back : figure.front,
                                  fit: BoxFit.fill,
                                ),
                              ),
                      ),
                    ),
                  CustomPaint(painter: overlay),
                ],
              ),
            ),
          );
        },
      );

  Widget _details(BuildContext context, Muscle muscle) {
    // Use the overview's exact cutoff for today, including in-progress sets.
    final recent = [
      ...data.todayExercises.values.expand((sets) => sets),
      for (final row in rows)
        if (trainingDay(row.time) != data.today &&
            data.setsPerDay.containsKey(trainingDay(row.time)))
          row,
    ]..sort((a, b) => b.time.compareTo(a.time));
    final options = data.options;
    final groups = <_Group, List<TrainingSet>>{};
    for (final entry in muscleContributions(recent, options)) {
      if (entry.muscle != muscle) continue;
      final row = entry.set;
      final key = (
        day: trainingDay(row.time),
        workout: row.workout,
        exercise: row.exercise,
        primary: entry.primary,
      );
      (groups[key] ??= []).add(row);
    }
    final count = setCount(data.coverage[muscle] ?? 0);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${muscle.label} · 近 7 天',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
                const CloseButton(),
              ],
            ),
            if (groups.isEmpty)
              Text(
                '近 7 天还没有练到这里',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              )
            else ...[
              Text(
                '覆盖 $count 组 · 目标 ${muscle.target} 组',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              Text(
                '主练每组计 1 组，协同每组计 0.5 组',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 13,
                ),
              ),
              for (final group in groups.entries) ...[
                const Divider(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        group.key.exercise,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    Text(
                      group.key.primary ? '主练' : '协同',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${group.key.day.month} 月 ${group.key.day.day} 日 · ${group.value.length} 组',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 16,
                  runSpacing: 6,
                  children: [
                    for (final row in group.value.reversed)
                      Text(
                        options.pounds
                            ? '${options.weight(row.kg)} lb × ${row.reps} 次'
                            : row.summary,
                      ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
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

// Retain the light and shadows of the dark clay render inside each coverage tier.
ColorFilter _tint(Color tone) => ColorFilter.matrix([
  for (final channel in [tone.r, tone.g, tone.b]) ...[
    channel * 5.2,
    0,
    0,
    0,
    channel * 42,
  ],
  0,
  0,
  0,
  .94,
  0,
]);

class _TierClip extends CustomClipper<Path> {
  const _TierClip(this.path);
  final Path path;

  @override
  Path getClip(Size size) => path.transform(
    Matrix4.diagonal3Values(size.width / 552, size.height / 1320, 1).storage,
  );

  @override
  bool shouldReclip(_TierClip oldClipper) => path != oldClipper.path;
}

class _Coverage extends CustomPainter {
  _Coverage(DemoFigure figure, bool back, this.counts, this.onSelect)
    : paths = _contours(figure, back);

  final Map<Muscle, Path> paths;
  final Map<Muscle, double> counts;
  final ValueChanged<Muscle> onSelect;
  Size size = Size.zero;

  // One clipped image per active tier, shared across both sides of the body.
  late final layers = _layers();

  Map<Color, Path> _layers() {
    final result = <Color, Path>{};
    final mirror = Matrix4.identity()
      ..translateByDouble(552, 0, 0, 1)
      ..scaleByDouble(-1, 1, 1, 1);
    for (final entry in paths.entries) {
      final muscle = entry.key;
      final n = counts[muscle] ?? 0;
      if (n == 0) continue;
      final color = n >= muscle.target
          ? const Color(0xffffe8c1)
          : n >= muscle.target / 2
          ? const Color(0xffd6bb87)
          : const Color(0xffac875a);
      final path = entry.value;
      (result[color] ??= Path())
        ..addPath(path, Offset.zero)
        ..addPath(path, Offset.zero, matrix4: mirror.storage);
    }
    return result;
  }

  Muscle? _at(Offset position) {
    if (size.isEmpty) return null;
    final x = position.dx / size.width;
    final point = Offset(
      (x > .5 ? 1 - x : x) * 552,
      position.dy / size.height * 1320,
    );
    for (final entry in paths.entries) {
      if (entry.value.contains(point)) return entry.key;
    }
    return null;
  }

  // Exact hits win. Bridge small seams and give narrow arms a little latitude.
  Muscle? _hit(Offset position) {
    final exact = _at(position);
    if (exact != null) return exact;
    for (final r in [1.0, 2.0, 3.0, 4.0]) {
      for (final offset in [
        Offset(r, 0),
        Offset(-r, 0),
        Offset(0, r),
        Offset(0, -r),
      ]) {
        final hit = _at(position + offset);
        if (hit != null) return hit;
      }
    }
    return null;
  }

  @override
  bool hitTest(Offset position) => _hit(position) != null;

  void select(Offset position) {
    final muscle = _hit(position);
    if (muscle != null) onSelect(muscle);
  }

  @override
  void paint(Canvas canvas, Size size) {
    this.size = size;
    canvas.save();
    canvas.scale(size.width / 552, size.height / 1320);
    for (final layer in layers.entries) {
      canvas.drawPath(
        layer.value,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 2.2
          ..color = layer.key.withValues(alpha: .54),
      );
    }
    canvas.restore();
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (size) => [
        for (final entry in paths.entries)
          CustomPainterSemantics(
            rect: MatrixUtils.transformRect(
              Matrix4.diagonal3Values(size.width / 552, size.height / 1320, 1),
              entry.value.getBounds(),
            ),
            properties: SemanticsProperties(
              label:
                  '${entry.key.label}，近 7 天覆盖 ${setCount(counts[entry.key] ?? 0)} 组',
              textDirection: TextDirection.ltr,
              button: true,
              onTap: () => onSelect(entry.key),
            ),
          ),
      ];

  @override
  bool shouldRepaint(_Coverage oldDelegate) => true;
}
