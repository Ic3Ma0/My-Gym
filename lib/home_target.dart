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
  });

  final List<TrainingSet> rows;
  final GymOptions options;
  final DateTime now;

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
      if (last.time.isBefore(start) || last.kg <= 0) continue;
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          children: [
            Icon(Icons.track_changes, color: bodyWhite, size: 21),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                '下一个目标',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (target == null)
          Text(
            active == null ? '近 7 天暂无已完成的负重训练。' : '训练中，结束后更新目标。',
            style: const TextStyle(color: mutedText),
          )
        else
          ...target.details(options, active),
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
          '可加重' => 2,
          '回调' => 0,
          _ => 1,
        };

  List<Widget> details(GymOptions options, Workout? active) {
    String weight(double kg) => '${options.weight(kg)} ${options.unit}';
    final name = last.exercise;
    final current = weight(last.kg);
    const emphasis = TextStyle(color: bodyWhite, fontWeight: FontWeight.bold);
    const hint = TextStyle(color: mutedText, fontSize: 13);
    if (advice.status == '回调') {
      return [
        Text('$name  $current → ${weight(advice.kg)}', style: emphasis),
        const SizedBox(height: 6),
        Text('连续两场各组都低于 ${options.goal.low} 次，下次建议回调。', style: hint),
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
    final ready = advice.status == '可加重';
    final threshold = ready ? advice.kg : last.kg + options.stepFor(name);
    final peak =
        active?.sets
            .where((s) => s.exercise == name)
            .fold<double>(0, (kg, s) => math.max(kg, s.kg)) ??
        0;
    final reached = peak >= threshold;
    final status = reached
        ? '本场已达 ${weight(peak)} · 结束后更新'
        : '$current → ${ready ? "可尝试" : "达标后"} ${weight(threshold)}';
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
        color: bodyWhite,
        backgroundColor: raisedPanel,
        semanticsLabel: '$name 加重进度',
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
