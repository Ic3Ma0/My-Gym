import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'bench_motion/panel.dart';
import 'bench_preferences.dart';
import 'design_system.dart';
import 'figure_picker.dart';
import 'floor_controls.dart';
import 'floor_rest_panel.dart';
import 'floor_theme.dart';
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
    required this.step,
    required this.note,
    required this.kg,
    required this.reps,
    required this.completed,
    required this.goal,
    required this.justSaved,
    this.previous,
    required this.onRest,
    required this.onExpired,
    this.restClock,
    required this.writing,
    required this.error,
    required this.onWeight,
    required this.onReps,
    required this.onGoal,
    required this.onSave,
    required this.onExtra,
    this.onNext,
    this.today,
    this.feedback = const AlwaysStoppedAnimation(1.0),
    this.bodyweight = false,
    this.bench,
    this.figure = DemoFigure.male,
  });
  final BenchPreferences? bench;
  final DemoFigure figure;
  final GymOptions options;
  final double step;
  final String note;
  final String name;
  final double kg;
  final int reps, completed, goal;
  final TrainingSet? justSaved, previous;
  final ValueChanged<String> onRest;
  final VoidCallback onExpired;
  final RestClock? restClock;
  final bool writing;
  final String? error;
  final ValueChanged<double> onWeight;
  final ValueChanged<int> onReps, onGoal;
  final VoidCallback onSave, onExtra;
  final VoidCallback? onNext;
  final Widget? today;
  final Animation<double> feedback;
  final bool bodyweight;

  String get weightTitle => options.entry(name)?.loadLabel ?? '重量';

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

  Widget get progress => SetGoalPicker(
    key: ValueKey(name),
    goal: goal,
    completed: completed,
    resting: restClock != null,
    onChanged: writing ? null : onGoal,
    summary: (goal) =>
        SetProgress(completed: completed, goal: goal, feedback: feedback),
  );

  Widget values(BuildContext context) => FloorControls(
    kg: kg,
    reps: reps,
    unit: options.unitFor(name),
    supportsLoad: options.entry(name)?.supportsLoad ?? true,
    step: step,
    options: options,
    bodyweight: bodyweight,
    weightTitle: weightTitle,
    onWeight: writing ? null : onWeight,
    onReps: writing ? null : onReps,
    onWeightTap: () => chooseWeight(context),
  );
  Widget get readyControls => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      progress,
      if (note.isNotEmpty) Text(note, textAlign: TextAlign.center),
    ],
  );

  Widget get restBody => LayoutBuilder(
    builder: (context, bounds) {
      final height = bounds.maxHeight;
      final timer = FloorRestPanel(
        clock: restClock!,
        compact: height < 228,
        onAction: writing ? null : onRest,
        onExpired: onExpired,
      );
      // With a short viewport keep the timer and skip action in view first.
      if (height < 156) {
        return SingleChildScrollView(
          child: Column(
            children: [
              SizedBox(height: 100, child: timer),
              progress,
            ],
          ),
        );
      }
      return Column(
        children: [
          SizedBox(height: ((height - 200) * .22).clamp(0.0, 32.0)),
          progress,
          Expanded(child: timer),
        ],
      );
    },
  );

  // Reflow at a narrower logical width, so a single uniform scale enlarges
  // controls and their hit targets without cropping the sides. Keep the same
  // widget tree between sets so the offstage demo retains its playback state.
  Widget fitControls(Widget child) => LayoutBuilder(
    builder: (context, bounds) {
      // Preserve the usable width of the 320 dp layout and room for the timer.
      final available = math.min(
        bounds.maxWidth / (320 - 2 * GymDesign.gutter),
        bounds.maxHeight / 520,
      );
      final scale = restClock == null ? 1.0 : available.clamp(1.0, 1.25);
      return FittedBox(
        child: SizedBox(
          width: bounds.maxWidth / scale,
          height: bounds.maxHeight / scale,
          child: Center(child: child),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final compact = bench == null && restClock == null;
    final prior = previous;
    final saved = justSaved;
    final gain =
        prior != null &&
            saved != null &&
            saved.assisted &&
            saved.reps == prior.reps &&
            saved.kg < prior.kg
        ? '同样 ${saved.reps} 次，少用 ${options.weight(prior.kg - saved.kg)} ${options.unit} 辅助'
        : null;
    return Center(
      child: SizedBox(
        width: 560,
        height: double.infinity,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: GymDesign.gutter),
          child: fitControls(
            Column(
              mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  fit: compact ? FlexFit.loose : FlexFit.tight,
                  child: BenchPanel(
                    key: ValueKey((name, bench != null)),
                    preferences: bench,
                    name: name,
                    figure: figure,
                    controls: readyControls,
                    rest: restClock == null ? null : restBody,
                  ),
                ),
                if (restClock == null &&
                    options.entry(name)?.stableId == 'builtin.016')
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      '填写机器配重。同样次数下，辅助越少越好。',
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: values(context),
                ),
                if (gain != null && error == null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      gain,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.tertiary, fontSize: 13),
                    ),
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
                  next: setResult(
                    kg,
                    reps,
                    options,
                    bodyweight,
                    options.unitFor(name),
                    name,
                  ),
                  onExtra: writing ? null : onExtra,
                  onSave: writing ? null : onSave,
                ),
                if (today != null) today! else const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
