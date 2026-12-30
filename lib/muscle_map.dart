import 'package:material_ui/material_ui.dart';

import 'body_map_assets.dart';
import 'exercise_catalog.dart';
import 'figure_picker.dart';
import 'training_log.dart';
import 'workout.dart';

enum Muscle {
  chest('胸', 6),
  back('背', 6),
  shoulders('肩', 4),
  biceps('肱二头肌', 4),
  triceps('肱三头肌', 4),
  abs('核心', 4),
  quads('股四头肌', 4),
  hamstrings('腘绳肌', 4),
  glutes('臀', 4),
  calves('小腿', 4);

  const Muscle(this.label, this.target);
  final String label;
  final int target;

  TrainingFocus get floorFocus => switch (this) {
    Muscle.chest => TrainingFocus.chest,
    Muscle.back => TrainingFocus.back,
    Muscle.quads || Muscle.hamstrings || Muscle.calves => TrainingFocus.legs,
    Muscle.glutes => TrainingFocus.glutes,
    Muscle.shoulders => TrainingFocus.shoulders,
    Muscle.biceps => TrainingFocus.biceps,
    Muscle.triceps => TrainingFocus.triceps,
    Muscle.abs => TrainingFocus.core,
  };
}

// Floor groups the legs together. The body map has no separate adductor
// or hip flexor zone, so those sets must not inflate the quadriceps.
TrainingFocus? exerciseFocus(Exercise e) =>
    primaryMuscle(e)?.floorFocus ??
    (e.region == '腿臀' ? TrainingFocus.legs : null);

Muscle? primaryMuscle(Exercise e) {
  if (e.expanded) {
    if (e.region == '有氧' || e.region == '颈部' || e.region == '前臂') return null;
    switch (e.details?.primaryMuscle) {
      case '腘绳肌':
        return Muscle.hamstrings;
      case '小腿三头肌':
      case '胫骨前肌':
        return Muscle.calves;
      case '内收肌群':
      case '髋屈肌群':
        return null;
    }
  }
  if (!e.expanded && (e.name.contains('腿弯举') || e.name.contains('罗马尼亚'))) {
    return Muscle.hamstrings;
  }
  if (!e.expanded && e.name.contains('提踵')) return Muscle.calves;
  return switch (guideCategory(e)) {
    GuideCategory.chest => Muscle.chest,
    GuideCategory.back => Muscle.back,
    GuideCategory.shoulders => Muscle.shoulders,
    GuideCategory.abs => Muscle.abs,
    GuideCategory.legs => Muscle.quads,
    GuideCategory.glutes => Muscle.glutes,
    GuideCategory.biceps => Muscle.biceps,
    GuideCategory.triceps => Muscle.triceps,
    GuideCategory.forearms ||
    GuideCategory.neck ||
    GuideCategory.cardio => null,
    null => switch (e.region) {
      '手臂' => Muscle.biceps,
      '小腿' => Muscle.calves,
      '臀部' => Muscle.glutes,
      '大腿后侧' => Muscle.hamstrings,
      _ => null,
    },
  };
}

// A compound set contributes one set to its primary muscle and half to its assistants.
const _assistants = <String, List<Muscle>>{
  '平板杠铃卧推': [Muscle.triceps, Muscle.shoulders],
  '上斜杠铃卧推': [Muscle.triceps, Muscle.shoulders],
  '平板哑铃卧推': [Muscle.triceps, Muscle.shoulders],
  '上斜哑铃卧推': [Muscle.triceps, Muscle.shoulders],
  '坐姿器械推胸': [Muscle.triceps, Muscle.shoulders],
  '上斜器械推胸': [Muscle.triceps, Muscle.shoulders],
  '俯卧撑': [Muscle.triceps, Muscle.shoulders],
  '杠铃俯身划船': [Muscle.biceps],
  '单臂哑铃划船': [Muscle.biceps],
  '坐姿绳索划船': [Muscle.biceps],
  '器械高位划船': [Muscle.biceps],
  '胸托 T 杠划船': [Muscle.biceps],
  '高位下拉': [Muscle.biceps],
  '引体向上': [Muscle.biceps],
  '辅助引体向上': [Muscle.biceps],
  '站姿杠铃推举': [Muscle.triceps],
  '坐姿哑铃推举': [Muscle.triceps],
  '器械推肩': [Muscle.triceps],
  '杠铃深蹲': [Muscle.glutes],
  '史密斯深蹲': [Muscle.glutes],
  '器械腿举': [Muscle.glutes],
  '哈克深蹲': [Muscle.glutes],
  '钟摆深蹲': [Muscle.glutes],
  '徒手深蹲': [Muscle.glutes],
  '壶铃高脚杯深蹲': [Muscle.glutes],
  '哑铃弓步蹲': [Muscle.glutes],
  '杠铃罗马尼亚硬拉': [Muscle.glutes],
};

const _extraMuscles = {
  '股四头肌': Muscle.quads,
  '胸大肌': Muscle.chest,
  '臀大肌': Muscle.glutes,
  '髋外展肌群': Muscle.glutes,
  '三角肌前束': Muscle.shoulders,
  '三角肌中束': Muscle.shoulders,
  '三角肌后束': Muscle.shoulders,
  '腹直肌': Muscle.abs,
  '腹斜肌': Muscle.abs,
  '腘绳肌': Muscle.hamstrings,
  '肱三头肌': Muscle.triceps,
  '肱二头肌': Muscle.biceps,
  '背阔肌': Muscle.back,
  '斜方肌': Muscle.back,
  '竖脊肌': Muscle.back,
  '上背肌群': Muscle.back,
  '小腿三头肌': Muscle.calves,
  '胫骨前肌': Muscle.calves,
};

String setCount(num n) =>
    n == n.truncate() ? n.toInt().toString() : n.toString();

Map<Muscle, double> muscleCounts(
  Iterable<TrainingSet> rows,
  GymOptions options,
) {
  final result = <Muscle, double>{};
  for (final (set: _, :muscle, :primary) in muscleContributions(
    rows,
    options,
  )) {
    result[muscle] = (result[muscle] ?? 0) + (primary ? 1 : .5);
  }
  return result;
}

Iterable<({TrainingSet set, Muscle muscle, bool primary})> muscleContributions(
  Iterable<TrainingSet> rows,
  GymOptions options,
) sync* {
  for (final s in rows) {
    final entry = options.recordedEntry(s);
    final muscle = primaryMuscle(entry);
    if (muscle != null) yield (set: s, muscle: muscle, primary: true);
    final assistants = entry.equipment == '自定义'
        ? const <Muscle>[]
        : entry.expanded
        ? entry.details!.secondaryMuscles
              .map((name) => _extraMuscles[name])
              .whereType<Muscle>()
              .toSet()
        : _assistants[s.exercise] ?? const <Muscle>[];
    for (final other in assistants) {
      if (other != muscle) yield (set: s, muscle: other, primary: false);
    }
  }
}

const onTarget = Color(0xff75bd86),
    nearly = Color(0xffe9aa56),
    due = Color(0xffcd7573);
Color balanceColor(Muscle m, num n) => n >= m.target
    ? onTarget
    : n >= m.target / 2
    ? nearly
    : due;

// Paths come from the left half of the shader's orthographic ID pass.
// The fallback hit test, Home highlights and Week use the same boundaries.
Map<Muscle, Path> standingPaths(bool back) => {
  for (final entry in standingContours[back ? 1 : 0].entries)
    Muscle.values[entry.key]: Path()
      ..addPolygon([
        for (int i = 0; i < entry.value.length; i += 2)
          Offset(entry.value[i].toDouble(), entry.value[i + 1].toDouble()),
      ], true),
};

String standingImage(String mode, bool back) =>
    'assets/demo-figures/standing-$mode-${back ? 'back' : 'front'}.webp';

Widget standingTint(bool back, Color color) => ColorFiltered(
  colorFilter: ColorFilter.matrix([
    color.r,
    0,
    0,
    0,
    0,
    0,
    color.g,
    0,
    0,
    0,
    0,
    0,
    color.b,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ]),
  child: Image.asset(standingImage('relief', back), fit: BoxFit.fill),
);

class StandingClip extends CustomClipper<Path> {
  const StandingClip(this.half);
  final Path half;
  @override
  Path getClip(Size size) {
    final left = half.transform(
      Matrix4.diagonal3Values(size.width / 552, size.height / 1320, 1).storage,
    );
    final mirror = Matrix4.identity()
      ..translateByDouble(size.width, 0, 0, 1)
      ..scaleByDouble(-1, 1, 1, 1);
    return Path()
      ..addPath(left, Offset.zero)
      ..addPath(left.transform(mirror.storage), Offset.zero);
  }

  @override
  bool shouldReclip(StandingClip old) => old.half != half;
}

// Coordinates follow the transparent silhouette of the packaged front/back renders.
class BodyMap extends StatelessWidget {
  const BodyMap({
    super.key,
    required this.figure,
    required this.counts,
    this.summary = false,
    this.height = 160,
    this.brightBase = false,
    this.muscleOverlay,
    this.figureView,
    this.frontOnly = false,
    this.onSelect,
  }) : assert(figureView == null || muscleOverlay == null);
  final DemoFigure figure;
  final Map<Muscle, double> counts;
  final ValueChanged<Muscle>? onSelect;
  final bool summary, brightBase, frontOnly;
  final Widget Function(bool back)? muscleOverlay;
  // Custom views own both their overlay and the matching hit regions.
  final Widget Function(bool back)? figureView;
  final double height;

  // The exported summary keeps its original assets and precache contract.
  Widget _standing(BuildContext context, bool back) => Stack(
    fit: StackFit.expand,
    children: [
      Image.asset(
        standingImage(Theme.of(context).brightness.name, back),
        fit: BoxFit.fill,
        gaplessPlayback: true,
      ),
      if (muscleOverlay != null)
        muscleOverlay!(back)
      else
        for (final entry in standingPaths(back).entries)
          ClipPath(
            clipper: StandingClip(entry.value),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: onSelect == null ? null : () => onSelect!(entry.key),
              child: standingTint(
                back,
                balanceColor(entry.key, counts[entry.key] ?? 0),
              ),
            ),
          ),
    ],
  );

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final back in [false, if (!frontOnly) true])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: AspectRatio(
              aspectRatio: .412,
              child:
                  figureView?.call(back) ??
                  (figure == DemoFigure.male &&
                          (!summary || muscleOverlay != null)
                      ? _standing(context, back)
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            if (brightBase)
                              ColorFiltered(
                                colorFilter: const ColorFilter.matrix([
                                  2.1, 0, 0, 0, 0, // red
                                  0, 2.1, 0, 0, 0, // green
                                  0, 0, 2.1, 0, 0, // blue
                                  0, 0, 0, 1, 0, // alpha
                                ]),
                                child: Image.asset(
                                  back ? figure.back : figure.front,
                                  fit: BoxFit.fill,
                                ),
                              )
                            else
                              Image.asset(
                                back ? figure.back : figure.front,
                                fit: BoxFit.fill,
                              ),
                            if (muscleOverlay != null)
                              muscleOverlay!(back)
                            else
                              for (final m in Muscle.values)
                                if (!summary || (counts[m] ?? 0) > 0)
                                  ClipPath(
                                    clipper: MuscleClip(m, back, figure),
                                    child: ColorFiltered(
                                      colorFilter: clayTint(
                                        summary
                                            ? Theme.of(context)
                                                  .colorScheme
                                                  .primary
                                            : balanceColor(m, counts[m] ?? 0),
                                      ),
                                      child: Image.asset(
                                        back ? figure.back : figure.front,
                                        fit: BoxFit.fill,
                                      ),
                                    ),
                                  ),
                          ],
                        )),
            ),
          ),
      ],
    ),
  );
}

// Tint the luminance of the original clay, retaining the lighting and texture.
ColorFilter clayTint(Color c, {double offset = 56}) => ColorFilter.matrix([
  for (final channel in [c.r, c.g, c.b]) ...[
    channel * 3.0,
    0.0,
    0.0,
    0.0,
    channel * offset,
  ],
  0,
  0,
  0,
  0.94,
  0,
]);

class MuscleClip extends CustomClipper<Path> {
  const MuscleClip(this.m, this.back, this.figure);
  final Muscle m;
  final bool back;
  final DemoFigure figure;
  @override
  Path getClip(Size s) {
    final l = Path();
    final arm = figure == DemoFigure.female ? .022 : 0.0;
    switch (m) {
      case Muscle.chest:
        if (back) break;
        l.moveTo(.485, .215);
        l.quadraticBezierTo(.41, .209, .32, .231);
        l.quadraticBezierTo(.28, .26, .343, .287);
        l.quadraticBezierTo(.412, .30, .483, .273);
        l.close();
      case Muscle.back:
        if (!back) break;
        l.moveTo(.485, .174);
        l.quadraticBezierTo(.42, .195, .264, .213);
        l.quadraticBezierTo(.325, .26, .282, .285);
        l.quadraticBezierTo(.32, .358, .466, .407);
        l.quadraticBezierTo(.494, .314, .486, .224);
        l.close();
      case Muscle.shoulders:
        l.moveTo(.287 + arm, .192);
        l.quadraticBezierTo(.194 + arm, .189, .181 + arm, .252);
        l.quadraticBezierTo(.206 + arm, .274, .274 + arm, .252);
        l.quadraticBezierTo(.302 + arm, .227, .321 + arm, .211);
        l.close();
      case Muscle.biceps:
      case Muscle.triceps:
        if ((m == Muscle.biceps) == back) break;
        l.moveTo(.191 + arm, .261);
        l.quadraticBezierTo(.166 + arm, .279, .14 + arm, .346);
        l.quadraticBezierTo(.174 + arm, .378, .211 + arm, .332);
        l.quadraticBezierTo(.25 + arm, .28, .238 + arm, .255);
        l.close();
      case Muscle.abs:
        if (back) break;
        l.moveTo(.488, .302);
        l.quadraticBezierTo(.424, .31, .337, .283);
        l.quadraticBezierTo(.359, .34, .352, .392);
        l.quadraticBezierTo(.4, .416, .482, .456);
        l.quadraticBezierTo(.503, .391, .489, .315);
        l.close();
      case Muscle.quads:
        if (back) break;
        l.moveTo(.292, .467);
        l.quadraticBezierTo(.245, .513, .284, .603);
        l.quadraticBezierTo(.304, .674, .348, .678);
        l.quadraticBezierTo(.371, .657, .397, .663);
        l.quadraticBezierTo(.447, .61, .46, .542);
        l.quadraticBezierTo(.395, .526, .292, .467);
        l.close();
      case Muscle.hamstrings:
        if (!back) break;
        l.moveTo(.296, .537);
        l.quadraticBezierTo(.281, .605, .303, .675);
        l.quadraticBezierTo(.32, .696, .351, .654);
        l.quadraticBezierTo(.377, .655, .38, .68);
        l.quadraticBezierTo(.433, .612, .453, .54);
        l.quadraticBezierTo(.36, .56, .296, .537);
        l.close();
      case Muscle.glutes:
        if (!back) break;
        l.moveTo(.48, .436);
        l.quadraticBezierTo(.406, .441, .302, .463);
        l.quadraticBezierTo(.257, .502, .293, .533);
        l.quadraticBezierTo(.38, .552, .472, .526);
        l.quadraticBezierTo(.5, .483, .48, .436);
        l.close();
      case Muscle.calves:
        if (!back) break;
        l.moveTo(.323, .699);
        l.quadraticBezierTo(.259, .72, .267, .778);
        l.quadraticBezierTo(.277, .808, .316, .836);
        l.quadraticBezierTo(.32, .812, .359, .791);
        l.quadraticBezierTo(.402, .757, .37, .706);
        l.quadraticBezierTo(.345, .725, .323, .699);
        l.close();
    }
    final base = Matrix4.diagonal3Values(s.width, s.height, 1);
    final mirror = Matrix4.identity()
      ..translateByDouble(s.width, 0, 0, 1)
      ..scaleByDouble(-s.width, s.height, 1, 1);
    return l.transform(base.storage)
      ..addPath(l.transform(mirror.storage), Offset.zero);
  }

  @override
  bool shouldReclip(MuscleClip old) =>
      m != old.m || back != old.back || figure != old.figure;
}
