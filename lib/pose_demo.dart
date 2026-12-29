import 'package:material_ui/material_ui.dart';

import 'bench_motion/controls.dart';
import 'figure_picker.dart';
import 'floor_theme.dart';
import 'exercise_catalog.dart';
import 'expanded_motion.dart';

const poseDemos = {
  '平板杠铃卧推': 'flat-bench-press',
  '上斜杠铃卧推': 'incline-barbell-press',
  '平板哑铃卧推': 'flat-dumbbell-press',
  '上斜哑铃卧推': 'incline-dumbbell-press',
  '坐姿器械推胸': 'chest-press',
  '上斜器械推胸': 'incline-machine-press',
  '蝴蝶机夹胸': 'pec-fly',
  '绳索夹胸': 'cable-fly',
  '俯卧撑': 'push-up',
  '杠铃俯身划船': 'bent-over-barbell-row',
  '单臂哑铃划船': 'one-arm-dumbbell-row',
  '坐姿绳索划船': 'seated-row',
  '器械高位划船': 'high-row',
  '高位下拉': 'lat-pulldown',
  '引体向上': 'pull-up',
  '辅助引体向上': 'assisted-pull-up',
  '杠铃深蹲': 'barbell-squat',
  '杠铃罗马尼亚硬拉': 'romanian-deadlift',
  '杠铃臀推': 'barbell-hip-thrust',
  '哑铃弓步蹲': 'dumbbell-lunge',
  '哈克深蹲': 'hack-squat',
  '器械腿举': 'leg-press',
  '坐姿腿屈伸': 'leg-extension',
  '俯卧腿弯举': 'lying-leg-curl',
  '徒手深蹲': 'bodyweight-squat',
  '站姿杠铃推举': 'standing-barbell-press',
  '坐姿哑铃推举': 'seated-dumbbell-press',
  '哑铃侧平举': 'lateral-raise',
  '绳索面拉': 'face-pull',
  '器械推肩': 'shoulder-press',
  '杠铃弯举': 'barbell-curl',
  '哑铃弯举': 'dumbbell-curl',
  '绳索下压': 'triceps-pushdown',
  '哑铃过顶臂屈伸': 'overhead-dumbbell-extension',
  '卷腹': 'crunch',
  '悬垂举腿': 'hanging-leg-raise',
  '跪姿绳索卷腹': 'kneeling-cable-crunch',
  '器械卷腹': 'ab-crunch',
  '壶铃高脚杯深蹲': 'goblet-squat',
  '六角杠硬拉': 'trap-bar-deadlift',
  '地雷架推举': 'landmine-press',
  '曲杆弯举': 'ez-bar-curl',
  '器械臀推': 'machine-hip-thrust',
  '坐姿提踵': 'seated-calf-raise',
  '牧师凳弯举': 'preacher-curl',
  '史密斯深蹲': 'smith-squat',
  '坐姿髋外展': 'hip-abduction',
  '坐姿腿弯举': 'seated-leg-curl',
  '器械反向飞鸟': 'rear-delt-fly',
  '器械后踢腿': 'glute-kickback',
  '坐姿背伸': 'back-extension',
  '钟摆深蹲': 'pendulum-squat',
  '坐姿器械臂屈伸': 'seated-dip',
  '胸托 T 杠划船': 't-bar-row',
  '站姿提踵': 'standing-calf-raise',
};

// Static poses do not imply that the full movement is approved for playback.
// classic-* and still-* use the bundled player and cihataykas/talktofit-3d-exercises
// at f28f0b3bc43bdb826dd366a48aceba1b00261d20. See assets/motion-b/{LICENSE,
// PROVENANCE.md,gym3d-LICENSE.txt}. The EZ curl uses the bent bar, and the
// kneeling and seated crunch scenes use adjusted equipment and body positions.
String? exerciseThumbnail(String name, DemoFigure figure) {
  const root = 'assets/exercise-thumbnails';
  final source = sourceName(name);
  final original = poseDemos[source];
  if (original != null) {
    return '$root/classic-$original-${figure.name}.webp';
  }
  final entry = catalogEntry(source);
  if (entry == null || !entry.expanded) return null;
  final clip = expandedMotion[source];
  final playable =
      clip != null && (figure == DemoFigure.male ? clip.$2 : clip.$3);
  final prefix = playable ? 'extra' : 'still';
  return '$root/$prefix-${entry.aliases.first}-${figure.name}.webp';
}

/// Keep the row visible through transparent pixels, including selected rows.
/// Lift dark plates and handles without tinting the space around them.
Image exerciseThumbnailImage(
  BuildContext context,
  String asset, {
  double? width,
  double? height,
  int? cacheWidth,
  Widget fallback = const Icon(Icons.fitness_center),
}) => Image.asset(
  asset,
  width: width,
  height: height,
  cacheWidth: cacheWidth,
  fit: BoxFit.contain,
  color: context.trainingImageTint,
  colorBlendMode: BlendMode.srcATop,
  excludeFromSemantics: true,
  errorBuilder: (_, _, _) => fallback,
);

String motionAsset(String demo, DemoFigure figure) =>
    'assets/exercise-motion/$demo-${figure.name}.gif';

class PoseDemo extends StatefulWidget {
  const PoseDemo({
    super.key,
    required this.demo,
    required this.figure,
    this.compact = false,
    this.expand,
    this.fullscreen = false,
  });
  final bool compact, fullscreen;
  final VoidCallback? expand;
  final String demo;
  final DemoFigure figure;

  @override
  State<PoseDemo> createState() => _PoseDemoState();
}

class _PoseDemoState extends State<PoseDemo> {
  bool? playOverride;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final playing = playOverride ?? !media.disableAnimations;
    final motion = TickerMode(
      enabled: playing,
      child: MediaQuery(
        data: media.copyWith(disableAnimations: !playing),
        child: Image.asset(
          motionAsset(widget.demo, widget.figure),
          fit: BoxFit.contain,
          semanticLabel: '${widget.figure.label}动作循环演示',
        ),
      ),
    );
    void toggle() => setState(() => playOverride = !playing);
    final icon = Icon(playing ? Icons.pause : Icons.play_arrow);
    final label = playing ? '暂停演示' : '播放演示';
    if (widget.compact) {
      final colors = Theme.of(context).colorScheme;
      return SizedBox(
        height: widget.fullscreen ? double.infinity : 148,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (widget.fullscreen)
              InteractiveViewer(child: motion)
            else
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.expand,
                child: motion,
              ),
            // A fitted or zoomed GIF can end halfway across either icon.
            IconButtonTheme(
              data: IconButtonThemeData(
                style: IconButton.styleFrom(
                  backgroundColor: colors.surfaceContainerHigh,
                  foregroundColor: colors.onSurface,
                ),
              ),
              child: MotionControls(
                playing: playing,
                toggle: toggle,
                expand: widget.expand,
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('动作演示', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(aspectRatio: 4 / 3, child: motion),
        ),
        const SizedBox(height: 12),
        Center(
          child: FilledButton.icon(
            onPressed: toggle,
            icon: icon,
            label: Text(label),
          ),
        ),
      ],
    );
  }
}
