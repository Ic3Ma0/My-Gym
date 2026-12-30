import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'home_metrics.dart';
import 'local_directory.dart';
import 'training_log.dart';
import 'training_overview.dart';
import 'workout.dart';
import 'workout_routine.dart';

class TodayArrangement {
  const TodayArrangement(
    this.names, [
    this.order = const [],
    this.removed = const {},
    this.routines = const RoutineState(),
  ]);
  final Set<String> names, removed;
  final List<String> order;
  final RoutineState routines;

  TodayArrangement withLibrary(RoutineState state) =>
      TodayArrangement(names, order, removed, state);

  TodayArrangement use(
    WorkoutRoutine routine, {
    required List<String> visible,
    required Set<String> logged,
    required bool replace,
  }) {
    final retained = visible
        .where((name) => !replace || logged.contains(name))
        .toSet();
    final added = routine.exercises.keys
        .where((name) => !retained.contains(name))
        .toSet();
    final scheduled = {if (!replace) ...names, ...routine.exercises.keys};
    final targets = {
      for (final e
          in (routines.active?.exercises ?? const <String, int>{}).entries)
        if (retained.contains(e.key)) e.key: e.value,
      for (final name in routine.exercises.keys)
        if (replace || !retained.contains(name)) name: routine.exercises[name]!,
    };
    scheduled.addAll(targets.keys);
    final hidden = {...removed, if (replace) ...visible}
      ..removeAll({...retained, ...added});
    return TodayArrangement(
      scheduled,
      [...retained, ...added],
      hidden,
      RoutineState(
        library: routines.recent(routine).library,
        active: targets.isEmpty ? null : WorkoutRoutine(routine.title, targets),
      ),
    );
  }

  bool matches(TodayArrangement other) =>
      listEquals(names.toList(), other.names.toList()) &&
      listEquals(order, other.order) &&
      setEquals(removed, other.removed) &&
      routines.matches(other.routines);

  Map<String, Object> toJson(DateTime day) => {
    'date': trainingDay(day).toIso8601String(),
    'names': names.toList(),
    ...routines.toJson(),
    if (order.isNotEmpty) 'order': order,
    if (removed.isNotEmpty) 'removed': removed.toList(),
  };

  // Previous visits can appear on today's panel without being scheduled again.
  Set<String> sequence(Iterable<String> active) {
    if (order.isEmpty) return names;
    final eligible = {...names, ...active};
    return {...order.where(eligible.contains), ...names};
  }
}

/// The data file is also the commit record. A staged removal carries its
/// pre-image until the corresponding sets disappear from the training log.
class PlanRemoval {
  PlanRemoval(this.before, this.after, this.sets);
  final TodayArrangement before, after;
  final List<TrainingSet> sets;
  String? _staged;
  bool get onDisk => _staged != null;
  // Keep recovery in another process out until the log rename finishes.
  RandomAccessFile? _held;
  Future<void> release() async {
    final lock = _held;
    _held = null;
    await lock?.close();
  }

  static final _key = Object();

  // Preserve the save contract for stores that intercept or fail a write.
  Future<void> write(
    TodayTrainingPlan store,
    DateTime day, {
    bool rollback = false,
  }) async {
    final source = rollback ? after : before;
    final target = rollback ? before : after;
    if (_staged == null && !source.matches(await store.layout(day))) {
      throw const PlanConflict();
    }
    await runZoned(
      () => store.save(
        day,
        target.names,
        order: target.order,
        removed: target.removed,
      ),
      zoneValues: {_key: (change: this, rollback: rollback)},
    );
  }
}

class PlanConflict implements Exception {
  const PlanConflict();
}

/// Only explicit choices belong here. Set history remains the source of truth.
class TodayTrainingPlan {
  static final changes = ValueNotifier(0);
  const TodayTrainingPlan({this.directory});
  final Directory? directory;
  Future<File> get _file async =>
      File('${(directory ?? await localDirectory()).path}/today-plan.json');

  Future<Set<String>> read(DateTime day) async => (await layout(day)).names;

  static TodayArrangement _decode(Map data, DateTime day) {
    final state = RoutineState.fromJson(data);
    if (data['date'] != trainingDay(day).toIso8601String()) {
      return TodayArrangement(
        const {},
        const [],
        const {},
        RoutineState(library: state.library),
      );
    }
    return TodayArrangement(
      (data['names'] as List).cast<String>().toSet(),
      List<String>.from(data['order'] ?? const []),
      Set<String>.from(data['removed'] ?? const []),
      state,
    );
  }

  static String _identity(TrainingSet row) => jsonEncode([
    workoutKey(row),
    row.exercise,
    row.time.toUtc().toIso8601String(),
    row.eventId,
  ]);

  Future<bool> _stillRecorded(Set<String> targets) async {
    if (targets.isEmpty) throw const FormatException('移除记录不完整');
    final rows = await TrainingLog(directory: directory).read();
    return rows.any((r) => targets.contains(_identity(r)));
  }

  // Serialise read/compare/rename with other Dart writers and processes.
  Future<T> _locked<T>(
    File file,
    Future<T> Function() operation, {
    PlanRemoval? hold,
  }) => TrainingLog(directory: directory).withBackupLock(() async {
    final lock = await File('${file.path}.lock').open(mode: FileMode.append);
    try {
      await lock.lock(FileLock.exclusive);
      final result = await operation();
      hold?._held = lock;
      return result;
    } finally {
      if (hold?._held != lock) await lock.close();
    }
  });

  static Future<void> _atomic(File file, String contents) async {
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(contents, flush: true);
    await temp.rename(file.path);
  }

  Future<TodayArrangement> layout(DateTime day) async {
    final file = await _file;
    if (!await file.exists()) return const TodayArrangement({});
    final raw = await file.readAsString();
    final data = jsonDecode(raw) as Map;
    if (data['pendingRemoval'] == null) return _decode(data, day);
    return _locked(file, () async {
      // A newer explicit save supersedes this removal, including its ordering.
      final latest = jsonDecode(await file.readAsString()) as Map;
      if (latest['pendingRemoval'] == null) return _decode(latest, day);
      final removal = latest.remove('pendingRemoval') as Map;
      final targets = Set<String>.from(removal['targets'] as List);
      final alive = await _stillRecorded(targets);
      final decided = alive ? removal['before'] as Map : latest;
      final result = _decode(decided, day);
      await _atomic(file, jsonEncode(decided));
      return result;
    });
  }

  /// Compare and commit the library and its daily application in one rename.
  Future<void> replace(
    DateTime day,
    TodayArrangement before,
    TodayArrangement after,
  ) async {
    final file = await _file;
    await _locked(file, () async {
      final raw = await file.exists()
          ? jsonDecode(await file.readAsString()) as Map
          : const {};
      if (raw.containsKey('pendingRemoval') ||
          !before.matches(_decode(raw, day))) {
        throw const PlanConflict();
      }
      await _atomic(file, jsonEncode(after.toJson(day)));
    });
    changes.value++;
  }

  Future<void> save(
    DateTime day,
    Set<String> names, {
    List<String> order = const [],
    Set<String> removed = const {},
  }) async {
    final file = await _file;
    final scoped =
        Zone.current[PlanRemoval._key]
            as ({PlanRemoval change, bool rollback})?;
    await _locked(file, () async {
      final raw = await file.exists() ? await file.readAsString() : null;
      final previous = raw == null ? const {} : jsonDecode(raw) as Map;
      final state = scoped == null
          ? _decode(previous, day).routines.retain(names)
          : (scoped.rollback ? scoped.change.before : scoped.change.after)
                .routines;
      final data = TodayArrangement(names, order, removed, state).toJson(day);
      if (scoped != null) {
        final change = scoped.change;
        if (scoped.rollback) {
          // A later log correction can also supersede the requested rollback.
          if (raw != change._staged ||
              !await _stillRecorded(change.sets.map(_identity).toSet())) {
            throw const PlanConflict();
          }
        } else {
          if (previous.containsKey('pendingRemoval') ||
              !change.before.matches(_decode(previous, day))) {
            throw const PlanConflict();
          }
          data['pendingRemoval'] = {
            'before': change.before.toJson(day),
            'targets': change.sets.map(_identity).toList(),
          };
        }
      }
      final contents = jsonEncode(data);
      await _atomic(file, contents);
      if (scoped != null && !scoped.rollback) scoped.change._staged = contents;
    }, hold: scoped != null && !scoped.rollback ? scoped.change : null);
    if (scoped == null || scoped.rollback) changes.value++;
  }
}

class TodayTraining {
  TodayTraining(List<TrainingSet> records, DateTime now)
    : day = trainingDay(now) {
    // TrainingLog returns newest first; show sets in performance order.
    final rows = records
        .where((s) => !s.time.isBefore(day) && !s.time.isAfter(now))
        .toList();
    for (final row in rows.reversed) {
      (actual[row.exercise] ??= []).add(row);
    }
    count = rows.length;
    metrics = HomeMetrics(Workout.group(rows), day, now);
  }

  final DateTime day;
  final actual = <String, List<TrainingSet>>{};
  late final int count;
  late final HomeMetrics metrics;
  String get summary =>
      '已练 ${actual.length} 项 · $count 组 · ${metrics.estimated && count > 1 && metrics.duration > Duration.zero ? "约" : ""}${metrics.timeText}';
}

/// Live targets are scoped to a log and visit. A pending extra set never
/// changes the saved target or creates an actual set.
class SessionTargets {
  SessionTargets._(this.id);
  final String id;
  final goals = <String, int>{}, extras = <String, int>{};
  // Reopening the same visit must not reset a goal adjusted during training.
  Map<String, int> _applied = const {};
  final _before = <String, int?>{};
  void syncRoutine(TodayArrangement layout, Iterable<TrainingSet> rows) {
    final next = layout.routines.active?.exercises ?? const <String, int>{};
    final done = {
      for (final row in rows)
        if (workoutKey(row) == id) row.exercise,
    };
    for (final key in {..._applied.keys, ...next.keys}) {
      if (done.contains(key) || _applied[key] == next[key]) continue;
      if (next.containsKey(key)) {
        _before.putIfAbsent(key, () => goals[key]);
        goals[key] = next[key]!;
      } else {
        final previous = _before.remove(key);
        if (previous == null) {
          goals.remove(key);
        } else {
          goals[key] = previous;
        }
      }
    }
    _applied = next;
  }

  static int goalFor(SessionTargets? targets, String name, TrainingSet? last) =>
      targets?.extras[name] ?? targets?.goals[name] ?? last?.targetSets ?? 3;

  static final _live = Expando<SessionTargets>();
  static SessionTargets forVisit(TrainingLog log, String id) {
    final previous = _live[log];
    if (previous != null && previous.id == id) return previous;
    return _live[log] = SessionTargets._(id);
  }

  static SessionTargets? lookup(TrainingLog log, String? id) {
    final value = _live[log];
    return value?.id == id ? value : null;
  }
}
