import 'floor_rest_panel.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'design_system.dart';
import 'exercise_catalog.dart';
import 'set_completion_feedback.dart';
import 'set_goal_picker.dart';
import 'bench_preferences.dart';
import 'bench_motion/wheel.dart';
import 'bench_motion/panel.dart';
import 'figure_picker.dart';
import 'lift_progress.dart';
import 'training_log.dart';
import 'rest_notification.dart';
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
  final bool bodyweight;

  String get weightTitle => perDumbbell(name) ? '单只重量' : '重量';

  Future<void> chooseWeight(BuildContext context) async {
    final weights = <double>{
      kg,
      for (var n = -10; n <= 10; n++)
        if (kg + n * step >= 0) kg + n * step,
    }.toList()..sort();
    final value = await showModalBottomSheet<double>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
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
    );
    if (context.mounted && value != null) onWeight(value);
  }

  Widget get goalPicker =>
      SetGoalPicker(goal: goal, onChanged: writing ? null : onGoal);

  Widget get status => completed < goal
      ? Text(
          '第 ${completed + 1} 组，共 $goal 组',
          style: const TextStyle(fontWeight: FontWeight.bold),
        )
      : Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            const Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                Icon(Icons.check_circle_rounded, color: gold, size: 19),
                Text(
                  '目标已完成',
                  style: TextStyle(color: gold, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            Text(
              setProgressLabel(completed, goal),
              style: const TextStyle(color: mutedText, fontSize: 13),
            ),
          ],
        );

  Widget benchControls(BuildContext context, {bool resting = false}) {
    const muted = TextStyle(color: mutedText, fontSize: 13);
    String count(double value) => value.round().toString();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!resting) ...[
          const Text('主练 胸大肌  ·  协同 前三角肌、肱三头肌', style: muted),
          const SizedBox(height: 5),
          Text(
            benchHistory == null ? '暂无上次成绩' : '上次  $benchHistory',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (note.isNotEmpty) Text(note, style: muted),
          if (hint != null) Text(hint!, style: muted),
          const SizedBox(height: 12),
        ],
        Text(
          '$weightTitle · ${options.unit}    每档 ${options.weight(step)} ${options.unit}',
          style: muted,
        ),
        Tooltip(
          message: '选择重量档位',
          child: BenchWheel(
            key: const ValueKey('weight'),
            label: weightTitle,
            min: 0,
            value: kg,
            step: step,
            format: options.weight,
            onChanged: writing ? null : onWeight,
            onCenter: () => chooseWeight(context),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('次数', style: muted),
                  BenchWheel(
                    key: const ValueKey('reps'),
                    label: '次数',
                    min: 1,
                    value: reps.toDouble(),
                    format: count,
                    onChanged: writing ? null : (v) => onReps(v.round()),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            if (!resting)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 22),
                  child: goalPicker,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (!resting) ...[
          if (completed >= goal)
            status
          else
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              children: [
                Text(
                  '本场已记 $completed 组',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                status,
              ],
            ),
          if (completed > 0)
            SetProgress(completed: completed, goal: goal, feedback: feedback),
          if (completed > 0 && previousVisit != null)
            Text(previousVisit!, style: muted),
          Text('目标  $target', style: muted),
        ],
        const SizedBox(height: 8),
      ],
    );
  }

  Widget adjust(String label, IconData icon, VoidCallback? fn) =>
      IconButton.filledTonal(
        style: IconButton.styleFrom(
          backgroundColor: raisedPanel,
          foregroundColor: bodyWhite,
        ),
        tooltip: label,
        onPressed: writing ? null : fn,
        icon: Icon(icon),
      );
  Widget restBody(BuildContext context) {
    final weight = options.weight(kg);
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
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (bench != null) Text('本场已记 $completed 组'),
                    Row(
                      children: [
                        Expanded(child: status),
                        Flexible(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: goalPicker,
                          ),
                        ),
                      ],
                    ),
                    SetProgress(
                      completed: completed,
                      goal: goal,
                      feedback: feedback,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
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
                      style: const TextStyle(color: mutedText),
                    ),
                    const SizedBox(height: 6),
                    if (bench != null)
                      benchControls(context, resting: true)
                    else ...[
                      Row(
                        children: [
                          adjust(
                            '减少重量',
                            Icons.remove,
                            kg > 0
                                ? () => onWeight(math.max(0, kg - step))
                                : null,
                          ),
                          Expanded(
                            child: Tooltip(
                              message: '选择重量档位',
                              child: TextButton(
                                onPressed: writing
                                    ? null
                                    : () => chooseWeight(context),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    bodyweight && kg == 0
                                        ? '自重'
                                        : '${perDumbbell(name) ? "单只 " : ""}$weight ${options.unit}',
                                    style: const TextStyle(
                                      fontSize: 26,
                                      color: bodyWhite,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          adjust('增加重量', Icons.add, () => onWeight(kg + step)),
                        ],
                      ),
                      Row(
                        children: [
                          adjust(
                            '减少次数',
                            Icons.remove,
                            reps > 1 ? () => onReps(reps - 1) : null,
                          ),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '$reps 次',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          adjust('增加次数', Icons.add, () => onReps(reps + 1)),
                        ],
                      ),
                    ],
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
    final weight = options.weight(kg);
    final firstRep = math.max(1, reps - 2);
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
              else if (bench case final prefs?)
                Expanded(
                  child: BenchPanel(
                    key: ValueKey(name),
                    preferences: prefs,
                    name: name,
                    figure: figure,
                    controls: benchControls(context),
                  ),
                )
              else
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: const TextStyle(
                                    fontSize: 30,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '$detail${perDumbbell(name) ? '单只重量 · ' : ''}每档 ${options.weight(step)} ${options.unit}${note.isEmpty ? '' : ' · $note'}',
                                  style: TextStyle(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(child: status),
                                    const SizedBox(width: 8),
                                    ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxWidth:
                                            MediaQuery.sizeOf(context).width *
                                            .44,
                                      ),
                                      child: goalPicker,
                                    ),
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
                            Column(
                              children: [
                                const SizedBox(height: 16),
                                if (hint != null)
                                  Text(
                                    hint!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: colors.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                Text(
                                  last == null
                                      ? '预设重量 · 点数字选档'
                                      : '本组重量 · 点数字选档',
                                  style: TextStyle(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                Tooltip(
                                  message: '选择重量档位',
                                  child: TextButton(
                                    onPressed: writing
                                        ? null
                                        : () => chooseWeight(context),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        weight,
                                        style: const TextStyle(
                                          fontFamily: trainingNumberFont,
                                          fontSize: 104,
                                          height: 1.02,
                                          fontWeight: FontWeight.w800,
                                          color: bodyWhite,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    adjust(
                                      '减少重量',
                                      Icons.remove,
                                      kg > 0
                                          ? () =>
                                                onWeight(math.max(0, kg - step))
                                          : null,
                                    ),
                                    Text(
                                      options.unit,
                                      style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    adjust(
                                      '增加重量',
                                      Icons.add,
                                      () => onWeight(kg + step),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Column(
                              children: [
                                const SizedBox(height: 12),
                                Text(
                                  '次数 · ${options.goal.low}–${options.goal.high}',
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    IconButton(
                                      tooltip: '减少次数',
                                      onPressed: !writing && reps > 1
                                          ? () => onReps(reps - 1)
                                          : null,
                                      icon: const Icon(Icons.chevron_left),
                                    ),
                                    for (
                                      var n = firstRep;
                                      n < firstRep + 5;
                                      n++
                                    )
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 2,
                                          ),
                                          child: Semantics(
                                            selected: n == reps,
                                            child: FilledButton(
                                              style: GymDesign.choice(
                                                n == reps,
                                              ),
                                              onPressed: writing
                                                  ? null
                                                  : () => onReps(n),
                                              child: FittedBox(
                                                child: Text('$n'),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    IconButton(
                                      tooltip: '增加次数',
                                      onPressed: writing
                                          ? null
                                          : () => onReps(reps + 1),
                                      icon: const Icon(Icons.chevron_right),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  last == null
                                      ? '首次记录，请按实际负重调整'
                                      : previousVisit ??
                                            '上一组  ${options.weight(last!.kg)} ${options.unit} × ${last!.reps} 次',
                                  style: TextStyle(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  '目标  $target',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: colors.primary),
                                ),
                                const SizedBox(height: 12),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              if (justSaved != null)
                Row(
                  children: [
                    Expanded(
                      child: best == null
                          ? Row(
                              children: [
                                const Icon(
                                  Icons.check_circle_rounded,
                                  size: 21,
                                  color: gold,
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
                                          ? gold
                                          : bodyWhite,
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
