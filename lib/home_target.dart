import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'training_log.dart';
import 'workout.dart';

class HomeTarget extends StatelessWidget {
  const HomeTarget({
    super.key,
    required this.rows,
    required this.options,
    required this.now,
    this.compact = false,
  });

  final List<TrainingSet> rows;
  final GymOptions options;
  final DateTime now;
  final bool compact;

  _Target? _select(List<Workout> workouts) {
    final today = now.toLocal();
    final start = DateTime(today.year, today.month, today.day - 6);
    final byName = <String, List<TrainingSet>>{};
    // Completion belongs to the whole workout, even when logged on another lift.
    for (final visit in workouts) {
      if (!visit.finished || visit.end.isAfter(now)) continue;
      for (final set in visit.sets) {
        (byName[set.exercise] ??= []).add(set);
      }
    }
    _Target? best;
    for (final entry in byName.entries) {
      final visits = Workout.group(entry.value);
      final last = visits.first.sets.last;
      if (last.measured ||
          last.bodyweightPullUp ||
          last.time.isBefore(start) ||
          last.kg <= 0) {
        continue;
      }
      final advice = adviceForVisits(entry.key, visits, options);
      final candidate = _Target(last, advice, [
        for (final s in visits.first.sets)
          if (s.kg == last.kg) s.reps,
      ]);
      if (best == null ||
          candidate.rank > best.rank ||
          (candidate.rank == best.rank && last.time.isAfter(best.last.time))) {
        best = candidate;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final workouts = Workout.group(rows.where((s) => !s.time.isAfter(now)));
    final active = Workout.active(workouts.firstOrNull?.sets ?? const [], now);
    final target = _select(workouts);
    if (compact) {
      return InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: target == null
            ? null
            : () => showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (context) => SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    child: _details(context, target, active),
                  ),
                ),
              ),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.adjust_rounded,
                    color: Theme.of(context).colorScheme.tertiary,
                    size: 19,
                  ),
                  SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      '下次目标',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              if (target == null)
                Text(
                  active != null
                      ? '训练结束后更新'
                      : workouts.isEmpty
                      ? '还没有训练记录'
                      : '完成负重训练后更新',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                )
              else
                ...target.details(context, options, active, compact: true),
            ],
          ),
        ),
      );
    }
    return _details(context, target, active);
  }

  Widget _details(BuildContext context, _Target? target, Workout? active) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              Icons.adjust_rounded,
              color: Theme.of(context).colorScheme.tertiary,
              size: 21,
            ),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                '下次目标',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            CloseButton(),
          ],
        ),
        const SizedBox(height: 8),
        if (target == null)
          Text(
            active == null ? '近 7 天暂无已完成的负重训练。' : '训练中，结束后更新目标。',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          )
        else
          ...target.details(context, options, active),
      ],
    );
  }
}

class _Target {
  const _Target(this.last, this.advice, this.reps);
  final TrainingSet last;
  final LoadAdvice advice;
  final List<int> reps;

  int get rank => advice.near
      ? 3
      : switch (advice.status) {
          '可加重' || '可减少辅助' || '可尝试自重' => 2,
          '回调' || '可增加辅助' => 0,
          _ => 1,
        };

  List<Widget> details(
    BuildContext context,
    GymOptions options,
    Workout? active, {
    bool compact = false,
  }) {
    String weight(double kg) =>
        last.loadLabel(options.weight(kg), options.unit);
    final name = last.exercise;
    final current = weight(last.kg);
    final emphasis = TextStyle(
      color: Theme.of(context).colorScheme.onSurface,
      fontWeight: FontWeight.bold,
    );
    final hint = TextStyle(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      fontSize: 13,
    );
    Widget headline(String load, Widget progress) => OverflowBar(
      alignment: MainAxisAlignment.spaceBetween,
      spacing: 8,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * .43,
                ),
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: emphasis.copyWith(fontSize: 20),
                ),
              ),
            ),
            const SizedBox(width: 7),
            Text(load, style: emphasis.copyWith(fontSize: 17)),
          ],
        ),
        progress,
      ],
    );
    if (advice.status == '可尝试自重') {
      return [headline(current, Text('可尝试自重', style: hint))];
    }
    if (advice.status == '回调' || advice.status == '可增加辅助') {
      final suggestion = last.assisted ? '可增加辅助' : '建议回调';
      if (compact) {
        return [headline(weight(advice.kg), Text(suggestion, style: hint))];
      }
      return [
        Text('$name  $current → ${weight(advice.kg)}', style: emphasis),
        const SizedBox(height: 6),
        Text('连续两场各组都低于 ${options.goal.low} 次，下次$suggestion。', style: hint),
      ];
    }

    final high = options.goal.high;
    final goal = last.targetSets ?? 3;
    // Advice requires extra working sets to reach the upper bound too.
    final total = math.max(goal, reps.length) * high;
    final done = reps.fold<int>(0, (sum, r) => sum + r.clamp(0, high));
    final gaps = <String>[];
    final short = reps.where((r) => r < high).length;
    if (short == 1) {
      final i = reps.indexWhere((r) => r < high);
      final label = i == reps.length - 1 && reps.length > 1
          ? '末组'
          : '第 ${i + 1} 组';
      gaps.add('$label差 ${high - reps[i]} 次');
    } else if (short > 1) {
      gaps.add('$short 组未达标，共差 ${reps.length * high - done} 次');
    }
    final previous = reps.length > 5 ? '${reps.length} 组' : reps.join('/');
    if (goal > reps.length) gaps.add('还差 ${goal - reps.length} 组 × $high 次');
    final ready = advice.status == '可加重' || advice.status == '可减少辅助';
    final step = options.stepFor(name);
    final threshold = last.assisted ? last.kg - step : last.kg + step;
    final attempt = active?.sets
        .where((s) => s.exercise == name && s.hasComparableLoad)
        .map((s) => s.kg);
    final peak = attempt == null || attempt.isEmpty
        ? null
        : attempt.reduce(last.assisted ? math.min : math.max);
    final reached =
        peak != null &&
        threshold > 0 &&
        (last.assisted ? peak <= threshold : peak >= threshold);
    final progressLabel = last.assisted ? '减少辅助进度' : '加重进度';
    final status = reached
        ? '本场已达 ${weight(peak)} · 结束后更新'
        : threshold <= 0
        ? '$current → 达标后可尝试自重'
        : '$current → ${ready ? "可尝试" : "达标后"} ${weight(threshold)}';
    if (compact) {
      return [
        headline(
          reached
              ? weight(peak)
              : ready
              ? weight(threshold)
              : current,
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$done',
                  style: emphasis.copyWith(
                    fontFamily: trainingNumberFont,
                    fontSize: 20,
                  ),
                ),
                TextSpan(
                  text: ' / $total 次',
                  style: hint.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 11),
        LinearProgressIndicator(
          value: done / total,
          minHeight: 5,
          borderRadius: BorderRadius.circular(3),
          color: Theme.of(context).colorScheme.tertiary,
          backgroundColor: Theme.of(context).colorScheme.outlineVariant,
          semanticsLabel: '$name $progressLabel',
        ),
        if (reached || ready) const SizedBox(height: 6),
        if (reached)
          Text('本场已达 · 结束后更新', style: hint)
        else if (ready)
          Text(last.assisted ? '已达标 · 可减少辅助' : '已达标 · 可尝试加重', style: hint),
      ];
    }
    return [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 8,
        children: [
          Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(status, style: emphasis),
        ],
      ),
      const SizedBox(height: 8),
      LinearProgressIndicator(
        value: done / total,
        minHeight: 6,
        borderRadius: BorderRadius.circular(3),
        color: Theme.of(context).colorScheme.onSurface,
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
        semanticsLabel: '$name $progressLabel',
      ),
      const SizedBox(height: 6),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 8,
        children: [
          Text(
            '上次 $previous · 目标 $goal × $high${reps.length > goal ? "（含加练组）" : ""}',
            style: hint,
          ),
          Text('$done/$total 次', style: emphasis),
        ],
      ),
      if (!ready && !reached) Text(gaps.join('，'), style: hint),
    ];
  }
}
