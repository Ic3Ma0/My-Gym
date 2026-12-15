import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'lift_progress.dart';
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
    required this.restSince,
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
  });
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
  final DateTime? restSince;
  final String? previousVisit, comparison;
  final bool writing;
  final String? error;
  final ValueChanged<double> onWeight;
  final ValueChanged<int> onReps, onGoal;
  final VoidCallback onSave, onUndo;
  final VoidCallback? onNext;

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
                '选择实际重量（${options.unit}）',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              TextFormField(
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: '输入实际重量（${options.unit}）',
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

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final weight = options.weight(kg);
    const repShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(10)),
    );
    final firstRep = math.max(1, reps - 2);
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
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                                '$detail每档 ${options.weight(step)} ${options.unit}${note.isEmpty ? '' : ' · $note'}',
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      completed < goal
                                          ? '第 ${completed + 1} 组，共 $goal 组'
                                          : '今日已记 $completed 组',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  adjust(
                                    '减少目标组数',
                                    Icons.remove,
                                    goal > 1 ? () => onGoal(goal - 1) : null,
                                  ),
                                  Text('$goal 组'),
                                  adjust(
                                    '增加目标组数',
                                    Icons.add,
                                    goal < 12 ? () => onGoal(goal + 1) : null,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  for (int i = 0; i < goal; i++)
                                    Expanded(
                                      child: Container(
                                        height: 5,
                                        margin: EdgeInsets.only(
                                          right: i + 1 < goal ? 4 : 0,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            9,
                                          ),
                                          color: i < completed
                                              ? colors.primary
                                              : colors.surfaceContainerHighest,
                                        ),
                                      ),
                                    ),
                                ],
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
                                last == null ? '预设重量 · 点数字选档' : '本组重量 · 点数字选档',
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
                                        ? () => onWeight(math.max(0, kg - step))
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
                                  for (var n = firstRep; n < firstRep + 5; n++)
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 2,
                                        ),
                                        child: Semantics(
                                          selected: n == reps,
                                          child: FilledButton(
                                            style: FilledButton.styleFrom(
                                              padding: EdgeInsets.zero,
                                              minimumSize: const Size(0, 48),
                                              shape: repShape,
                                              backgroundColor: n == reps
                                                  ? colors.primary
                                                  : colors.surfaceContainerHigh,
                                              foregroundColor: n == reps
                                                  ? colors.onPrimary
                                                  : colors.onSurface,
                                            ),
                                            onPressed: writing
                                                ? null
                                                : () => onReps(n),
                                            child: FittedBox(child: Text('$n')),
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
                          ? Text(comparison ?? '已记下这一组')
                          : _BestNotice(best!, justSaved!, options),
                    ),
                    TextButton(
                      onPressed: writing ? null : onUndo,
                      child: const Text('撤销'),
                    ),
                  ],
                ),
              if (completed >= goal && onNext != null)
                OutlinedButton.icon(
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: writing ? null : onNext,
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('目标组已完成 · 选下一台'),
                  ),
                ),
              if (error != null)
                Text(error!, style: TextStyle(color: colors.error)),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
                onPressed: writing ? null : onSave,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '记下 $weight ${options.unit} × $reps 次',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (restSince case final time?)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _RestSince(
                          key: ValueKey(time),
                          time: time,
                          rest: options.rest,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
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

class _RestSince extends StatefulWidget {
  const _RestSince({super.key, required this.time, required this.rest});
  final int rest;
  final DateTime time;
  @override
  State<_RestSince> createState() => _RestSinceState();
}

class _RestSinceState extends State<_RestSince> {
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (DateTime.now().difference(widget.time).inSeconds >= widget.rest) {
        t.cancel();
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seconds = math.max(
      0,
      widget.rest - DateTime.now().difference(widget.time).inSeconds,
    );
    return Text(
      seconds == 0
          ? '休息结束'
          : '休息 ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')} · 可提前记组',
    );
  }
}
