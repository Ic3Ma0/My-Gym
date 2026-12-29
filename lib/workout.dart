import 'dart:math' as math;

import 'exercise_catalog.dart';
import 'training_log.dart';

enum TrainingFocus {
  chest('胸'),
  back('背'),
  legs('腿'),
  shoulders('肩'),
  biceps('二头'),
  triceps('三头'),
  glutes('臀'),
  core('核心');

  const TrainingFocus(this.label);
  final String label;

  static TrainingFocus? fromStored(Object? value) {
    if (value == '下肢') return legs;
    return values.where((f) => f.label == value).firstOrNull;
  }
}

enum LiftGoal {
  strength('提升力量', 5, 8),
  muscle('增长肌肉', 8, 12),
  fitness('保持体能', 10, 15);

  const LiftGoal(this.label, this.low, this.high);
  final String label;
  final int low, high;
}

class GymOptions {
  const GymOptions({
    this.goal = LiftGoal.muscle,
    this.experience = '有些经验',
    this.pounds = false,
    this.days = const {1, 4, 6},
    this.dayFocus = const {},
    this.floorSelection = const {},
    this.remind = false,
    this.lockLog = false,
    this.rest = 90,
    this.cardio = const {'跑步机'},
    this.custom = const {},
    this.notes = const {},
    this.steps = const {},
  });
  final String experience;
  final LiftGoal goal;
  final bool pounds, remind, lockLog;
  final int rest;
  final Set<int> days;
  final Set<TrainingFocus> floorSelection;
  final Map<int, TrainingFocus> dayFocus;
  TrainingFocus? focusOn(int weekday) =>
      days.contains(weekday) ? dayFocus[weekday] : null;
  final Set<String> cardio;
  final Map<String, CustomMachine> custom;
  final Map<String, String> notes;
  final Map<String, double> steps;
  String get unit => pounds ? 'lb' : 'kg';
  double display(double kg) => pounds ? kg * 2.20462262185 : kg;
  double toKg(double value) => pounds ? value / 2.20462262185 : value;
  String weight(double kg) =>
      display(kg).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
  Map<String, dynamic> toJson() => {
    'goal': goal.name,
    'experience': experience,
    'pounds': pounds,
    'days': days.toList(),
    'floorSelection': floorSelection.map((f) => f.label).toList(),
    'dayFocus': {
      for (final e in dayFocus.entries) e.key.toString(): e.value.label,
    },
    'remind': remind,
    'lockLog': lockLog,
    'rest': rest,
    'cardio': cardio.toList(),
    'custom': custom.map((k, v) => MapEntry(k, v.toJson())),
    'notes': notes,
    'steps': steps,
  };
  factory GymOptions.fromJson(Map<String, dynamic> m) => GymOptions(
    goal:
        LiftGoal.values.where((g) => g.name == m['goal']).firstOrNull ??
        LiftGoal.muscle,
    experience: m['experience'] ?? '有些经验',
    pounds: m['pounds'] ?? false,
    remind: m['remind'] ?? false,
    lockLog: m['lockLog'] ?? false,
    rest: m['rest'] ?? 90,
    days: (m['days'] as List? ?? [1, 4, 6]).cast<int>().toSet(),
    floorSelection:
        (m['floorSelection'] is List ? m['floorSelection'] as List : const [])
            .map(TrainingFocus.fromStored)
            .whereType<TrainingFocus>()
            .toSet(),
    dayFocus: {
      for (final e in (m['dayFocus'] as Map? ?? {}).entries)
        if (int.tryParse(e.key.toString()) case final int d)
          if (d >= 1 && d <= 7) d: ?TrainingFocus.fromStored(e.value),
    },
    cardio: (m['cardio'] as List? ?? ['跑步机']).cast<String>().toSet(),
    notes: Map<String, String>.from(m['notes'] ?? {}),
    steps: (m['steps'] as Map? ?? {}).map(
      (k, v) => MapEntry(k as String, (v as num).toDouble()),
    ),
    custom: (m['custom'] as Map? ?? {}).map(
      (k, v) => MapEntry(k as String, CustomMachine.fromJson(v)),
    ),
  );
  GymOptions withChanges(Map<String, dynamic> changes) =>
      GymOptions.fromJson({...toJson(), ...changes});
  String? machineName(String input) =>
      custom.keys.where((key) => sameExerciseName(key, input)).firstOrNull;

  List<Exercise> choices(Iterable<String> history) => exerciseChoices(
    history,
    machines: [
      for (final entry in custom.entries)
        Exercise(entry.key, entry.value.region, '自定义'),
    ],
  );
  Exercise? entry(String name) => custom.containsKey(name)
      ? Exercise(name, custom[name]!.region, '自定义')
      : catalogEntry(name);
  // Only an explicit saved ID can override an existing personal name.
  Exercise recordedEntry(TrainingSet row) =>
      (row.exerciseId == null ? null : exerciseById(row.exerciseId!)) ??
      entry(row.exercise) ??
      (row.exercise == legacyBench
          ? const Exercise(legacyBench, '胸部', '未分类')
          : Exercise(row.exercise, '未分类', '未分类'));
  String unitFor(String name) => entry(name)?.unit ?? '次';
  double stepFor(String name) => steps[name] ?? 5;
}

class CustomMachine {
  const CustomMachine(this.region, this.kg, this.photo);
  final String region, photo;
  final double kg;
  Map<String, dynamic> toJson() => {'region': region, 'kg': kg, 'photo': photo};
  factory CustomMachine.fromJson(Map m) =>
      CustomMachine(m['region'], (m['kg'] as num).toDouble(), m['photo'] ?? '');
}

String workoutKey(TrainingSet row) =>
    row.workout ??
    'old-${row.time.toLocal().toIso8601String().split('T').first}';

/// Keep each visit in place and preserve chronological order within each lift.
Set<String> displayExercises(List<TrainingSet> sets) {
  final names = sets.map((s) => s.exercise).toSet();
  if (!sets.any((s) => s.exerciseRank != null)) return names;
  final ordered = <String>{};
  for (final visit in Workout.group(sets).reversed) {
    final ranks = <String, int>{
      for (final row in visit.sets)
        if (row.exerciseRank != null) row.exercise: row.exerciseRank!,
    };
    final ranked = ranks.keys.toList()
      ..sort((a, b) => ranks[a]!.compareTo(ranks[b]!));
    ordered.addAll(ranked);
    ordered.addAll(visit.sets.map((s) => s.exercise));
  }
  return ordered;
}

class Workout {
  Workout(this.id, this.sets);
  final String id;
  final List<TrainingSet> sets; // chronological
  DateTime get start => DateTime.tryParse(id)?.toLocal() ?? sets.first.time;
  DateTime get end => sets.last.finished ?? sets.last.time;
  bool get finished =>
      sets.first.workout == null || sets.any((s) => s.finished != null);
  Map<String, int> get counts => {
    for (final name in displayExercises(sets))
      name: sets.where((s) => s.exercise == name).length,
  };
  static List<Workout> group(Iterable<TrainingSet> rows) {
    final buckets = <String, List<TrainingSet>>{};
    for (final s in rows) {
      (buckets[workoutKey(s)] ??= []).add(s);
    }
    final result = [
      for (final e in buckets.entries)
        Workout(e.key, e.value..sort((a, b) => a.time.compareTo(b.time))),
    ];
    return result..sort((a, b) => b.sets.last.time.compareTo(a.sets.last.time));
  }

  // Resume by the last actual set, never by the date embedded in the id.
  // A continuous visit can have sets on both sides of local midnight.
  static const timeout = Duration(hours: 12);
  static bool resumableAt(DateTime time, DateTime now) {
    final local = time.toLocal(), today = now.toLocal();
    return !time.isAfter(now) &&
        now.difference(time) < timeout &&
        local.year == today.year &&
        local.month == today.month &&
        local.day == today.day;
  }

  static Workout? active(Iterable<TrainingSet> rows, DateTime now) {
    final last = group(rows).firstOrNull;
    if (last == null ||
        last.finished ||
        !resumableAt(last.sets.last.time, now)) {
      return null;
    }
    return last;
  }

  Set<String> bests(Iterable<TrainingSet> all) {
    final result = <String>{};
    for (final name in counts.keys) {
      final best = bestLoad(
        all.where(
          (s) =>
              s.exercise == name &&
              workoutKey(s) != id &&
              s.time.isBefore(sets.first.time),
        ),
      );
      if (best != null &&
          sets.any((s) => s.exercise == name && s.improvesLoad(best))) {
        result.add(name);
      }
    }
    return result;
  }
}

/// Best recorded load for a single exercise, or null without a valid baseline.
double? bestLoad(Iterable<TrainingSet> sets) {
  double? best;
  for (final s in sets) {
    if (s.hasComparableLoad && (best == null || s.improvesLoad(best))) {
      best = s.kg;
    }
  }
  return best;
}

class LoadAdvice {
  const LoadAdvice(this.kg, this.status, this.near);
  final double kg;
  final String status;
  final bool near;
}

LoadAdvice loadAdvice(
  String name,
  List<TrainingSet> rows,
  GymOptions options, {
  String? current,
  int goalSets = 3,
}) {
  final visits = Workout.group(
    rows.where((s) => s.exercise == name && workoutKey(s) != current),
  );
  return adviceForVisits(name, visits, options, goalSets: goalSets);
}

/// Visits for one exercise, most recent first, excluding the active session.
LoadAdvice adviceForVisits(
  String name,
  List<Workout> visits,
  GymOptions options, {
  int goalSets = 3,
}) {
  final entry = options.entry(name);
  if (entry?.stableId != null && isBodyweightPullUp(name)) {
    return const LoadAdvice(0, '自重', false);
  }
  if (options.unitFor(name) != '次') {
    return LoadAdvice(visits.firstOrNull?.sets.last.kg ?? 0, '沿用上次', false);
  }
  final needsWeight = entry?.requiresPositiveLoad ?? false;
  if (visits.isEmpty || (needsWeight && visits.first.sets.last.kg <= 0)) {
    final initial = options.custom[name]?.kg ?? entry?.presetKg ?? 0;
    return LoadAdvice(
      !needsWeight &&
              options.experience == '刚开始' &&
              !options.custom.containsKey(name)
          ? 0
          : initial,
      '首次校准',
      false,
    );
  }
  final last = visits.first.sets;
  final assisted = last.last.assisted;
  final weight = last.last.kg;
  final working = last.where((s) => s.kg == weight).toList();
  final goal = options.goal;
  if (weight <= 0) return const LoadAdvice(0, '保持', false);
  final step = options.stepFor(name);
  final target = last.last.targetSets ?? goalSets;
  if (working.length >= target && working.every((s) => s.reps >= goal.high)) {
    if (assisted) {
      return weight <= step
          ? LoadAdvice(weight, '可尝试自重', false)
          : LoadAdvice(weight - step, '可减少辅助', false);
    }
    return LoadAdvice(weight + step, '可加重', false);
  }
  bool rough(Workout w) {
    if (w.sets.last.kg != weight) return false;
    final working = w.sets.where((s) => s.kg == weight).toList();
    return working.isNotEmpty && working.every((s) => s.reps < goal.low);
  }

  if (visits.length >= 2 && rough(visits[0]) && rough(visits[1])) {
    if (assisted) return LoadAdvice(weight + step, '可增加辅助', false);
    if (last.last.weightedPullUp && weight <= step) {
      return LoadAdvice(weight, '可尝试自重', false);
    }
    return LoadAdvice(math.max(0, weight - step), '回调', false);
  }
  return LoadAdvice(
    weight,
    '保持',
    working.length >= target && working.every((s) => s.reps >= goal.high - 1),
  );
}
