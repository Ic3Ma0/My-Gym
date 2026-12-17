import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show mergeSort, mapEquals;

import 'local_directory.dart';
import 'rest_notification.dart';
import 'exercise_catalog.dart';

class TrainingSet {
  TrainingSet(
    String name,
    this.kg,
    this.reps,
    this.time, {
    this.workout,
    this.finished,
    this.targetSets,
    this.eventId,
    this.supplemental = false,
  }) : exercise = exerciseName(name);
  final bool supplemental;
  final String exercise;
  final double kg;
  final int reps;
  final DateTime time;
  final String? workout, eventId;
  final DateTime? finished;
  final int? targetSets;
  TrainingSet finish(DateTime at) => _copy(kg, reps, at);
  TrainingSet withoutFinish() => _copy(kg, reps, null);
  TrainingSet corrected(double weight, int count) =>
      _copy(weight, count, finished);

  TrainingSet _copy(double kg, int reps, DateTime? at) => TrainingSet(
    exercise,
    kg,
    reps,
    time,
    workout: workout,
    finished: at,
    targetSets: targetSets,
    eventId: eventId,
    supplemental: supplemental,
  );

  String get weight =>
      kg == kg.truncateToDouble() ? kg.toInt().toString() : kg.toString();
  String get summary => '$weight kg × $reps 次';

  Map<String, Object> toJson() => {
    'exercise': exercise,
    'kg': kg,
    'reps': reps,
    'time': time.toUtc().toIso8601String(),
    'workout': ?workout,
    if (finished != null) 'finished': finished!.toUtc().toIso8601String(),
    'targetSets': ?targetSets,
    'eventId': ?eventId,
    if (supplemental) 'supplemental': true,
  };
  factory TrainingSet.fromJson(Map<String, dynamic> data) => TrainingSet(
    data['exercise'] as String,
    (data['kg'] as num).toDouble(),
    data['reps'] as int,
    DateTime.parse(data['time'] as String).toLocal(),
    workout: data['workout'],
    finished: DateTime.tryParse(data['finished'] ?? '')?.toLocal(),
    targetSets: data['targetSets'],
    eventId: data['eventId'],
    supplemental: data['supplemental'] == true,
  );
}

class TrainingLog {
  const TrainingLog({this.directory});
  final Directory? directory;
  Future<File> _file() async {
    final dir = directory ?? await localDirectory();
    return File('${dir.path}/training-sets-v1.json');
  }

  Future<List<TrainingSet>> read() async {
    final file = await _file();
    final raw = await file.exists()
        ? jsonDecode(await file.readAsString()) as List
        : [];
    final rows = raw
        .map((r) => TrainingSet.fromJson(r as Map<String, dynamic>))
        .toList();
    final seen = rows.map((s) => s.eventId).whereType<String>().toSet();
    final inbox = Directory('${file.parent.path}/lock-sets');
    if (await inbox.exists()) {
      await for (final entry in inbox.list()) {
        if (entry is! File || !entry.path.endsWith('.json')) continue;
        final row = TrainingSet.fromJson(
          jsonDecode(await entry.readAsString()),
        );
        final id = row.eventId!;
        if (seen.add(id) && !await _removed(inbox, id).exists()) rows.add(row);
      }
    }
    mergeSort(rows, compare: (a, b) => b.time.compareTo(a.time));
    return rows;
  }

  File _removed(Directory inbox, String id) =>
      File('${inbox.path}/${base64Url.encode(utf8.encode(id))}.removed');

  // A correction must keep ownership from read through both atomic writes.
  // Its own save calls may re-enter, but another screen must reload and retry.
  static final _writerKey = Object();
  static final _writers = <String, Object>{};

  Future<T> _exclusive<T>(Future<T> Function() write) async {
    final path = directory?.absolute.path ?? '';
    final owner = _writers[path];
    if (owner != null) {
      if (Zone.current[_writerKey] == owner) return write();
      throw StateError('正在保存，请重试');
    }
    final token = Object();
    _writers[path] = token;
    try {
      return await runZoned(write, zoneValues: {_writerKey: token});
    } finally {
      _writers.remove(path);
    }
  }

  // Native actions can arrive while an editor is open. Only retire the exact
  // event the user deleted, never the whole inbox.
  Future<List<TrainingSet>> saveCorrection(
    List<TrainingSet> original,
    List<TrainingSet> next,
  ) => _exclusive(() => _correct(original, next));

  Future<List<TrainingSet>> _correct(
    List<TrainingSet> original,
    List<TrainingSet> next,
  ) async {
    final latest = await read();
    final known = original.map((s) => s.eventId).whereType<String>().toSet();
    final incoming = latest
        .where((s) => s.eventId != null && !known.contains(s.eventId))
        .toList();
    if (incoming.isNotEmpty) {
      // Only inbox events may be left out of the replacement file. A native
      // event already saved by another screen invalidates this snapshot.
      final file = await _file();
      if (await file.exists()) {
        final ids = incoming.map((s) => s.eventId).toSet();
        final stored = jsonDecode(await file.readAsString()) as List;
        if (stored.any((s) => ids.contains(s['eventId']))) {
          throw StateError('记录已更新，请重新打开');
        }
      }
    }
    final existing = latest.where((s) => !incoming.contains(s)).toList();
    if (existing.length != original.length ||
        !original.asMap().entries.every(
          (e) =>
              identical(e.value, existing[e.key]) ||
              mapEquals(e.value.toJson(), existing[e.key].toJson()),
        )) {
      throw StateError('记录已更新，请重新打开');
    }
    final removed = known.difference(
      next.map((s) => s.eventId).whereType<String>().toSet(),
    );
    if (removed.isNotEmpty) {
      // Stage inbox-only rows in the durable log first. If the final rename
      // fails, the original row still wins over its inbox suppression marker.
      await save(original);
      final inbox = Directory('${(await _file()).parent.path}/lock-sets');
      for (final id in removed) {
        await _removed(inbox, id).create(recursive: true);
      }
    }
    final merged = [...next];
    for (final row in incoming) {
      final index = merged.indexWhere((s) => s.time.isBefore(row.time));
      merged.insert(index < 0 ? merged.length : index, row);
    }
    // Leave unseen native events in the inbox until the next normal save.
    await save(next);
    return merged;
  }

  Future<void> save(List<TrainingSet> sets) => _exclusive(() => _save(sets));

  Future<void> _save(List<TrainingSet> sets) async {
    final file = await _file();
    final pending = File('${file.path}.tmp');
    await pending.writeAsString(
      jsonEncode(sets.map((s) => s.toJson()).toList()),
      flush: true,
    );
    await pending.rename(file.path);
    if (RestNotification.enabled && directory == null && sets.isNotEmpty) {
      final latest = sets.first.workout;
      if (latest != null &&
          sets.any((r) => r.workout == latest && r.finished != null)) {
        await RestNotification.request('sync', {
          'workout': latest,
          'finished': true,
        });
      }
    }
    // Notification actions are independent files until their exact event is in the log.
    for (final id in sets.map((s) => s.eventId).whereType<String>().toSet()) {
      if (!RegExp(r'^[a-zA-Z0-9-]+$').hasMatch(id)) continue;
      final event = File('${file.parent.path}/lock-sets/$id.json');
      try {
        if (await event.exists()) await event.delete();
      } on FileSystemException {
        /* Already committed; read() deduplicates by ID. */
      }
    }
  }
}
