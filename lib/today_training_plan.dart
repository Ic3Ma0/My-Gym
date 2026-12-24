import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'home_metrics.dart';
import 'local_directory.dart';
import 'training_log.dart';
import 'training_overview.dart';
import 'workout.dart';

class TodayArrangement {
  const TodayArrangement(
    this.names, [
    this.order = const [],
    this.removed = const {},
  ]);
  final Set<String> names, removed;
  final List<String> order;

  // Previous visits can appear on today's panel without being scheduled again.
  Set<String> sequence(Iterable<String> active) {
    if (order.isEmpty) return names;
    final eligible = {...names, ...active};
    return {...order.where(eligible.contains), ...names};
  }
}

/// Only explicit choices belong here. Set history remains the source of truth.
class TodayTrainingPlan {
  static final changes = ValueNotifier(0);
  const TodayTrainingPlan({this.directory});
  final Directory? directory;
  Future<File> get _file async =>
      File('${(directory ?? await localDirectory()).path}/today-plan.json');

  Future<Set<String>> read(DateTime day) async => (await layout(day)).names;

  Future<TodayArrangement> layout(DateTime day) async {
    final file = await _file;
    if (!await file.exists()) return const TodayArrangement({});
    final data = jsonDecode(await file.readAsString()) as Map;
    if (data['date'] != trainingDay(day).toIso8601String()) {
      return const TodayArrangement({});
    }
    return TodayArrangement(
      (data['names'] as List).cast<String>().toSet(),
      List<String>.from(data['order'] ?? const []),
      Set<String>.from(data['removed'] ?? const []),
    );
  }

  Future<void> save(
    DateTime day,
    Set<String> names, {
    List<String> order = const [],
    Set<String> removed = const {},
  }) async {
    final file = await _file;
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(
      jsonEncode({
        'date': trainingDay(day).toIso8601String(),
        'names': names.toList(),
        if (order.isNotEmpty) 'order': order,
        if (removed.isNotEmpty) 'removed': removed.toList(),
      }),
      flush: true,
    );
    await temp.rename(file.path);
    changes.value++;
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
