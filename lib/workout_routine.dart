import 'dart:convert';

/// The order of the entries is the order in the gym. No set history is copied.
class WorkoutRoutine {
  WorkoutRoutine(this.title, Map<String, int> exercises)
    : exercises = Map.unmodifiable(exercises) {
    if (title.isEmpty ||
        title.trim() != title ||
        exercises.isEmpty ||
        exercises.entries.any(
          (e) => e.key.trim().isEmpty || e.value < 1 || e.value > 12,
        )) {
      throw const FormatException('动作计划无效');
    }
  }

  final String title;
  final Map<String, int> exercises;

  Map<String, Object> toJson() => {'title': title, 'exercises': exercises};
  factory WorkoutRoutine.fromJson(Map json) => WorkoutRoutine(
    json['title'] as String,
    Map<String, int>.from(json['exercises'] as Map),
  );
  String get summary =>
      '${exercises.length} 个动作 · ${exercises.values.reduce((a, b) => a + b)} 组';
}

/// A saved library outlives the date. The active targets are a snapshot,
/// so editing or deleting a template cannot change a workout in progress.
class RoutineState {
  const RoutineState({this.library = const [], this.active});
  final List<WorkoutRoutine> library;
  final WorkoutRoutine? active;

  RoutineState recent(WorkoutRoutine item, {String? replaces}) => RoutineState(
    library: [
      item,
      ...library.where((p) => p.title != replaces && p.title != item.title),
    ],
    active: active,
  );
  RoutineState without(String title) => RoutineState(
    library: library.where((p) => p.title != title).toList(),
    active: active,
  );
  RoutineState retain(Set<String> names) {
    final current = active;
    if (current == null) return this;
    final kept = {
      for (final e in current.exercises.entries)
        if (names.contains(e.key)) e.key: e.value,
    };
    return RoutineState(
      library: library,
      active: kept.isEmpty ? null : WorkoutRoutine(current.title, kept),
    );
  }

  bool matches(RoutineState other) =>
      jsonEncode(toJson()) == jsonEncode(other.toJson());

  Map<String, Object> toJson() => {
    if (library.isNotEmpty) 'routines': library.map((r) => r.toJson()).toList(),
    if (active != null) 'activeRoutine': active!.toJson(),
  };
  factory RoutineState.fromJson(Map data) {
    final library = [
      for (final row in (data['routines'] as List? ?? const []))
        WorkoutRoutine.fromJson(row as Map),
    ];
    final active = data['activeRoutine'] == null
        ? null
        : WorkoutRoutine.fromJson(data['activeRoutine'] as Map);
    if (library.map((r) => r.title).toSet().length != library.length ||
        active != null &&
            !active.exercises.keys.every((data['names'] as List).contains)) {
      throw const FormatException('计划列表无效');
    }
    return RoutineState(library: library, active: active);
  }
}
