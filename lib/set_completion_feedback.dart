import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'design_system.dart';
import 'floor_theme.dart';
import 'training_log.dart';
import 'workout.dart';

String setResult(double kg, int reps, GymOptions options, bool bodyweight) {
  final load = kg == 0 && bodyweight
      ? '自重'
      : '${options.weight(kg)} ${options.unit}';
  return '$load × $reps 次';
}

/// Both the segmented progress and the button follow the same successful save.
class SetProgress extends StatelessWidget {
  const SetProgress({
    super.key,
    required this.completed,
    required this.goal,
    required this.feedback,
  });
  final int completed, goal;
  final Animation<double> feedback;
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: '本场已完成 $completed 组，目标 $goal 组',
      child: Row(
        children: [
          for (int i = 0; i < goal; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i + 1 < goal ? 4 : 0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: ColoredBox(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                    child: SizedBox(
                      height: 6,
                      child: i >= completed
                          ? null
                          : Align(
                              alignment: Alignment.centerLeft,
                              child: AnimatedBuilder(
                                animation: feedback,
                                builder: (context, child) {
                                  final fraction = reduced || i + 1 != completed
                                      ? 1.0
                                      : Curves.easeOutCubic.transform(
                                          (feedback.value * 1.5).clamp(
                                            0.0,
                                            1.0,
                                          ),
                                        );
                                  return FractionallySizedBox(
                                    widthFactor: fraction,
                                    heightFactor: 1,
                                    child: child,
                                  );
                                },
                                child: ColoredBox(color: context.accentGold),
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class SetCompletionButton extends StatelessWidget {
  const SetCompletionButton({
    super.key,
    required this.feedback,
    required this.saved,
    required this.completed,
    required this.next,
    required this.options,
    required this.bodyweight,
    required this.onSave,
    required this.onNext,
    this.paired = false,
  });
  final Animation<double> feedback;
  final TrainingSet? saved;
  final int completed;
  final String next;
  final GymOptions options;
  final bool bodyweight, paired;
  final VoidCallback? onSave, onNext;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final set = saved;
    final reached = set != null && completed == set.targetSets;
    final result = set == null
        ? ''
        : setResult(set.kg, set.reps, options, bodyweight);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: feedback,
          builder: (context, _) {
            final t = feedback.value;
            final showing = set != null && t < 1;
            if (!showing && onNext != null) {
              return Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onSave,
                      style: OutlinedButton.styleFrom(
                        enableFeedback: false,
                        minimumSize: const Size(0, 56),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('＋ 加练一组', style: GymDesign.action),
                            Text(next, style: const TextStyle(fontSize: 13)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: onSave == null ? null : onNext,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 56),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('下一个动作', style: GymDesign.action),
                      ),
                    ),
                  ),
                ],
              );
            }
            final fade = reduced || !showing
                ? 1.0
                : ((1 - t) * 8).clamp(0.0, 1.0);
            final success = '第 $completed 组完成 · $result';
            return FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 56),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                enableFeedback: false,
                disabledBackgroundColor: showing
                    ? context.floorColors.surfaceContainerHigh
                    : null,
                disabledForegroundColor: showing
                    ? context.floorColors.onSurface
                    : null,
                side: showing
                    ? BorderSide(
                        color: context.floorColors.tertiary.withValues(
                          alpha: fade,
                        ),
                        width: reached ? 2 : 1,
                      )
                    : null,
              ),
              onPressed: showing ? null : onSave,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Semantics(
                      liveRegion: showing,
                      excludeSemantics: true,
                      label: showing
                          ? success
                          : '记下第 ${completed + 1} 组 · $next',
                      child: DefaultTextStyle.merge(
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                        child: showing
                            ? Opacity(
                                opacity: fade,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Transform.scale(
                                      scale: reduced
                                          ? 1
                                          : .78 +
                                                .22 *
                                                    Curves.easeOut.transform(
                                                      math.min(t * 9, 1.0),
                                                    ),
                                      child: Icon(
                                        Icons.check_circle_rounded,
                                        color: context.floorColors.tertiary,
                                        size: 26,
                                      ),
                                    ),
                                    const SizedBox(width: 7),
                                    Text(
                                      success,
                                      style: TextStyle(
                                        color: reached
                                            ? context.floorColors.tertiary
                                            : context.floorColors.onSurface,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (paired)
                                    const Text('完成这一组')
                                  else
                                    Text('第 ${completed + 1} 组 · '),
                                  if (paired) const SizedBox(width: 10),
                                  Text(
                                    '记下 $next',
                                    style: paired
                                        ? const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w400,
                                          )
                                        : null,
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
