import 'package:material_ui/material_ui.dart';

import 'bench_motion/panel.dart';
import 'bench_preferences.dart';
import 'design_system.dart';
import 'exercise_catalog.dart';
import 'exercise_motion.dart';
import 'figure_picker.dart';
import 'floor_controls.dart';
import 'floor_rest_panel.dart';
import 'floor_theme.dart';
import 'lift_progress.dart';
import 'rest_notification.dart';
import 'set_completion_feedback.dart';
import 'set_goal_picker.dart';
import 'training_log.dart';
import 'workout.dart';

class QuickSetPanel extends StatelessWidget {
  const QuickSetPanel({
    super.key,
    required this.name,
    required this.options,
    required this.target,
    required this.step,
    required this.note,
    this.hint,
    this.best,
    required this.detail,
    required this.kg,
    required this.reps,
    required this.completed,
    required this.goal,
    required this.last,
    required this.justSaved,
    required this.onRest,
    required this.onExpired,
    this.restClock,
    required this.showNavigation,
    required this.previousVisit,
    this.comparison,
    required this.writing,
    required this.error,
    required this.onWeight,
    required this.onReps,
    required this.onGoal,
    required this.onSave,
    required this.onUndo,
    this.onNext,
    this.today,
    this.feedback = const AlwaysStoppedAnimation(1.0),
    this.bodyweight = false,
    this.bench,
    this.benchHistory,
    this.figure = DemoFigure.male,
  });
  final BenchPreferences? bench;
  bool get adjustable => bench != null && exerciseMotions[name]?.angle != null;
  final String? benchHistory;
  final DemoFigure figure;
  final GymOptions options;
  final String target;
  final double step;
  final String note;
  final String? hint;
  final LiftBest? best;
  final String name, detail;
  final double kg;
  final int reps, completed, goal;
  final TrainingSet? last, justSaved;
  final ValueChanged<String> onRest;
  final VoidCallback onExpired;
  final RestClock? restClock;
  final String? previousVisit, comparison;
  final bool writing;
  final String? error;
  final ValueChanged<double> onWeight;
  final ValueChanged<int> onReps, onGoal;
  final VoidCallback onSave, onUndo;
  final VoidCallback? onNext;
  final Widget? today;
  final Animation<double> feedback;
  final bool bodyweight, showNavigation;

  String get weightTitle => perDumbbell(name) ? '单只重量' : '重量';

  Future<void> chooseWeight(BuildContext context) async {
    final weights = <double>{
      kg,
      for (var n = -10; n <= 10; n++)
        if (kg + n * step >= 0) kg + n * step,
    }.toList()..sort();
    final value = await showModalBottomSheet<double>(
      context: context,
      backgroundColor: Colors.transparent,
      showDragHandle: false,
      isScrollControlled: true,
      builder: floorSheet(
        (ctx) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              24 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '选择实际$weightTitle（${options.unit}）',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                Text('每档 ${options.weight(step)} ${options.unit}'),
                const SizedBox(height: 12),
                TextFormField(
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: '输入实际$weightTitle（${options.unit}）',
                    helperText: '输入后按完成，也可以直接选下面的档位。',
                  ),
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  validator: (raw) {
                    if (raw == null || raw.trim().isEmpty) return null;
                    final value = double.tryParse(raw.trim());
                    return value == null || !value.isFinite || value < 0
                        ? '请输入有效的非负重量'
                        : null;
                  },
                  onFieldSubmitted: (raw) {
                    final value = double.tryParse(raw.trim());
                    if (value != null && value.isFinite && value >= 0) {
                      Navigator.pop(ctx, options.toKg(value));
                    }
                  },
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final w in weights)
                      ChoiceChip(
                        label: Text(options.weight(w)),
                        selected: w == kg,
                        onSelected: (_) => Navigator.pop(ctx, w),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (context.mounted && value != null) onWeight(value);
  }

  Widget get goalPicker =>
      SetGoalPicker(goal: goal, onChanged: writing ? null : onGoal);

  Widget statusLine(BuildContext context) => completed < goal
      ? Text(
          '第 ${completed + 1} 组，共 $goal 组',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
        )
      : Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  color: context.floorColors.tertiary,
                  size: 19,
                ),
                Text(
                  '目标已完成',
                  style: TextStyle(
                    color: context.floorColors.tertiary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            Text(
              setProgressLabel(completed, goal),
              style: TextStyle(
                color: context.floorColors.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
          ],
        );

  Widget values(BuildContext context) => FloorControls(
    kg: kg,
    reps: reps,
    step: step,
    options: options,
    bodyweight: bodyweight,
    weightTitle: weightTitle,
    onWeight: writing ? null : onWeight,
    onReps: writing ? null : onReps,
    onWeightTap: () => chooseWeight(context),
  );
  Widget readyControls(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Divider(height: 16),
      if (adjustable)
        SetGoalPicker(
          goal: goal,
          onChanged: writing ? null : onGoal,
          summary: Row(
            children: [
              Expanded(flex: 6, child: statusLine(context)),
              Expanded(
                flex: 5,
                child: SetProgress(
                  completed: completed,
                  goal: goal,
                  feedback: feedback,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.expand_more, size: 18),
            ],
          ),
        )
      else
        Row(
          children: [
            Expanded(flex: 6, child: statusLine(context)),
            Expanded(
              flex: 4,
              child: SetProgress(
                completed: completed,
                goal: goal,
                feedback: feedback,
              ),
            ),
            goalPicker,
          ],
        ),
      const SizedBox(height: 14),
      values(context),
      const SizedBox(height: 14),
      Text(
        benchHistory != null ? '上次  $benchHistory' : previousVisit ?? '暂无上次成绩',
        textAlign: TextAlign.center,
        style: TextStyle(color: context.floorColors.onSurfaceVariant),
      ),
      if (!adjustable || completed >= goal)
        Text(
          '目标  $target',
          textAlign: TextAlign.center,
          style: TextStyle(color: context.floorColors.onSurfaceVariant),
        ),
      if (hint != null) Text(hint!, textAlign: TextAlign.center),
      if (note.isNotEmpty) Text(note, textAlign: TextAlign.center),
      const SizedBox(height: 12),
    ],
  );

  Widget restBody(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.7, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 140),
      builder: (_, value, child) => Opacity(opacity: value, child: child),
      child: LayoutBuilder(
        builder: (context, bounds) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: bounds.maxHeight),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            style: const TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        goalPicker,
                      ],
                    ),
                    Wrap(
                      spacing: 12,
                      children: [
                        statusLine(context),
                        if (adjustable) Text('本场已记 $completed 组'),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SetProgress(
                      completed: completed,
                      goal: goal,
                      feedback: feedback,
                    ),
                  ],
                ),
                FloorRestPanel(
                  clock: restClock!,
                  compact: bounds.maxHeight < 480,
                  onAction: writing ? null : onRest,
                  onExpired: onExpired,
                ),
                const SizedBox(height: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      completed >= goal ? '加练 · 可提前记组' : '下一组 · 可提前记组',
                      style: TextStyle(
                        color: context.floorColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    values(context),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: GymDesign.gutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (restClock != null && feedback.value == 1)
                Expanded(child: restBody(context))
              else
                Expanded(
                  child: BenchPanel(
                    key: ValueKey(name),
                    preferences: bench,
                    name: name,
                    detail: adjustable ? '胸部  ·  肩部  ·  肱三头肌' : detail,
                    figure: figure,
                    controls: readyControls(context),
                  ),
                ),
              if (justSaved != null)
                Row(
                  children: [
                    Expanded(
                      child: best == null
                          ? Row(
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 21,
                                  color: context.floorColors.tertiary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    comparison ??
                                        (completed >= goal
                                            ? (completed == goal
                                                  ? '动作目标达成'
                                                  : '加练第 ${completed - goal} 组已完成')
                                            : '第 $completed 组已完成 · $completed / $goal 组'),
                                    style: TextStyle(
                                      color: completed >= goal
                                          ? context.floorColors.tertiary
                                          : context.floorColors.onSurface,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : _BestNotice(best!, justSaved!, options),
                    ),
                    TextButton(
                      onPressed: writing ? null : onUndo,
                      child: const Text('撤销'),
                    ),
                  ],
                ),
              if (error != null)
                Text(error!, style: TextStyle(color: colors.error)),
              SetCompletionButton(
                compactLabel: showNavigation && adjustable && restClock == null,
                onNext: completed >= goal ? onNext : null,
                feedback: feedback,
                saved: justSaved,
                completed: completed,
                options: options,
                bodyweight: bodyweight,
                next: setResult(kg, reps, options, bodyweight),
                onSave: writing ? null : onSave,
              ),
              if (today != null) today! else const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class _BestNotice extends StatelessWidget {
  const _BestNotice(this.best, this.saved, this.options);
  final LiftBest best;
  final TrainingSet saved;
  final GymOptions options;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('第 ${best.visit} 次练这个动作，创下个人重量新高！'),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '${options.weight(best.previous)} → ${options.weight(saved.kg)} ${options.unit}',
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}
