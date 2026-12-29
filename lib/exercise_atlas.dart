import 'package:material_ui/material_ui.dart';

import 'exercise_catalog.dart';
import 'figure_picker.dart';
import 'muscle_map.dart';

/// The drawing and the tap regions scale together in the standing render's
/// coordinates. The parent owns selection, including clearing a repeated tap.
class ExerciseAtlas extends StatelessWidget {
  const ExerciseAtlas({
    super.key,
    required this.figure,
    required this.selected,
    required this.onSelected,
  });

  final DemoFigure figure;
  final GuideCategory? selected;
  final ValueChanged<GuideCategory> onSelected;

  @override
  Widget build(BuildContext context) => FittedBox(
    child: SizedBox(
      width: 1380,
      height: 1320,
      child: Stack(
        children: [
          for (final back in [false, true])
            Positioned(
              left: back ? 794 : 34,
              top: 0,
              width: 552,
              height: 1320,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ExcludeSemantics(child: _drawing(context, back)),
                  ..._targets(back),
                ],
              ),
            ),
        ],
      ),
    ),
  );

  Widget _drawing(BuildContext context, bool back) {
    final mode = Theme.of(context).brightness;
    final dark = mode == Brightness.dark;
    final gold = dark ? const Color(0xffffcd69) : const Color(0xffffbf4a);
    Widget clay(Color color, double offset) => ColorFiltered(
      colorFilter: clayTint(color, offset: offset),
      child: Image.asset(back ? figure.back : figure.front, fit: BoxFit.fill),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        if (figure == DemoFigure.male)
          Image.asset(standingImage(mode.name, back), fit: BoxFit.fill)
        else
          clay(const Color(0xfff9fafd), dark ? 15 : 80),
        for (final clip in _highlights(back))
          ClipPath(
            clipper: clip,
            child: figure == DemoFigure.male
                ? standingTint(back, gold)
                : clay(gold, 135),
          ),
      ],
    );
  }

  Iterable<CustomClipper<Path>> _highlights(bool back) sync* {
    final muscles = switch (selected) {
      GuideCategory.chest when !back => [Muscle.chest],
      GuideCategory.back when back => [Muscle.back],
      GuideCategory.abs when !back => [Muscle.abs],
      GuideCategory.glutes when back => [Muscle.glutes],
      GuideCategory.legs when back => [Muscle.hamstrings, Muscle.calves],
      GuideCategory.legs => [Muscle.quads],
      GuideCategory.shoulders => [Muscle.shoulders],
      GuideCategory.biceps when !back => [Muscle.biceps],
      GuideCategory.triceps when back => [Muscle.triceps],
      _ => const <Muscle>[],
    };
    if (muscles.isNotEmpty) {
      if (figure == DemoFigure.male) {
        final paths = standingPaths(back);
        for (final muscle in muscles) {
          yield StandingClip(paths[muscle]!);
        }
      } else {
        for (final muscle in muscles) {
          yield MuscleClip(muscle, back, figure);
        }
      }
    }
    // These two search regions do not contribute to the Week muscle totals.
    if (selected == GuideCategory.forearms) {
      final half = Path()
        ..moveTo(61, 468)
        ..quadraticBezierTo(81, 481, 112, 473)
        ..lineTo(102, 517)
        ..quadraticBezierTo(98, 547, 85, 570)
        ..lineTo(72, 620)
        ..quadraticBezierTo(55, 627, 37, 624)
        ..lineTo(31, 567)
        ..quadraticBezierTo(28, 540, 40, 512)
        ..close();
      yield StandingClip(
        figure == DemoFigure.female ? half.shift(const Offset(28, 0)) : half,
      );
    }
    if (selected == GuideCategory.neck) {
      yield StandingClip(
        Path()
          ..moveTo(240, 174)
          ..quadraticBezierTo(257, 187, 276, 188)
          ..lineTo(276, 227)
          ..lineTo(213, 244)
          ..quadraticBezierTo(241, 222, 240, 174)
          ..close(),
      );
    }
  }

  Iterable<Widget> _targets(bool back) sync* {
    // Enlarge each touch target beyond its lit contour. Mirror arm controls
    // physically, but expose just one accessibility action per category.
    Widget hit(GuideCategory part, String name, Rect rect, {bool read = true}) {
      void select() => onSelected(part);
      final area = GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: select,
      );
      return Positioned.fromRect(
        rect: rect,
        child: read
            ? Semantics(
                container: true,
                label: '选择$name',
                button: true,
                selected: selected == part,
                onTap: select,
                child: area,
              )
            : area,
      );
    }

    final arm = figure == DemoFigure.female ? 172.0 : 155.0;
    Rect torso(double top, double bottom) =>
        Rect.fromLTRB(arm, top, 552 - arm, bottom);
    yield hit(GuideCategory.neck, '颈部', torso(165, 240), read: !back);
    if (back) {
      yield hit(GuideCategory.back, '背部', torso(240, 572));
      yield hit(
        GuideCategory.glutes,
        '臀部',
        const Rect.fromLTRB(133, 572, 419, 696),
      );
    } else {
      yield hit(GuideCategory.chest, '胸部', torso(240, 386));
      yield hit(GuideCategory.abs, '核心', torso(386, 631));
    }
    yield hit(
      GuideCategory.legs,
      '腿部',
      Rect.fromLTRB(103, back ? 696 : 631, 449, 1320),
      read: !back,
    );
    for (final left in [true, false]) {
      Rect side(double top, double bottom, double width) =>
          Rect.fromLTWH(left ? 0 : 552 - width, top, width, bottom - top);
      yield hit(
        GuideCategory.shoulders,
        '肩部',
        side(210, 345, arm),
        read: !back && left,
      );
      yield hit(
        back ? GuideCategory.triceps : GuideCategory.biceps,
        back ? '肱三头肌' : '肱二头肌',
        side(345, 469, arm),
        read: left,
      );
      yield hit(
        GuideCategory.forearms,
        '前臂',
        side(469, 628, 133),
        read: !back && left,
      );
      yield hit(GuideCategory.forearms, '前臂', side(628, 777, 103), read: false);
    }
  }
}
