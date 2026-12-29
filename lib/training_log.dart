import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show mergeSort, mapEquals, protected;

import 'local_directory.dart';
import 'training_log_recovery.dart';
import 'today_training_plan.dart' show TodayTrainingPlan;
import 'rest_notification.dart';
import 'exercise_catalog.dart';
import 'workout.dart' show Workout, workoutKey;

class TrainingSet {
  TrainingSet(
    String name,
    this.kg,
    this.reps,
    this.time, {
    this.workout,
    this.finished,
    this.targetSets,
    this.exerciseRank,
    this.eventId,
    this.exerciseId,
    this.supplemental = false,
    this.note = '',
  }) : exercise = exerciseName(name);
  final bool supplemental;
  final String exercise;
  final double kg;
  final int reps;
  final DateTime time;
  final String? workout, eventId, exerciseId;

  /// A user note for the workout session, stored on its final set.
  final String note;
  final DateTime? finished;
  final int? targetSets;
  final int? exerciseRank;
  TrainingSet ranked(int rank) => _copy(kg, reps, finished, rank: rank);
  TrainingSet finish(DateTime at, {String? note}) =>
      _copy(kg, reps, at, note: note);
  TrainingSet withoutFinish() => _copy(kg, reps, null);
  TrainingSet corrected(double weight, int count) =>
      _copy(weight, count, finished);
  TrainingSet noted(String value) => _copy(kg, reps, finished, note: value);

  TrainingSet _copy(
    double kg,
    int reps,
    DateTime? at, {
    String? note,
    int? rank,
  }) => TrainingSet(
    exercise,
    kg,
    reps,
    time,
    workout: workout,
    finished: at,
    targetSets: targetSets,
    exerciseRank: rank ?? exerciseRank,
    eventId: eventId,
    exerciseId: exerciseId,
    supplemental: supplemental,
    note: note ?? this.note,
  );

  String get weight =>
      kg == kg.truncateToDouble() ? kg.toInt().toString() : kg.toString();
  // Only explicit IDs carry measurement semantics. Old personal names stay reps.
  String get unit =>
      exerciseId == null ? '次' : exerciseById(exerciseId!)?.unit ?? '次';
  // Expanded names without an ID may be personal exercises from an old backup.
  bool get _builtin => exerciseId != null || originalNames.contains(exercise);
  bool get assisted => _builtin && isAssistedPullUp(exercise);
  bool get bodyweightPullUp => _builtin && isBodyweightPullUp(exercise);
  bool get weightedPullUp => _builtin && isWeightedPullUp(exercise);
  bool get requiresPositiveLoad =>
      _builtin && (catalogEntry(exercise)?.requiresPositiveLoad ?? false);
  // Keep old weighted sets editable without adding weight to new bodyweight sets.
  bool get supportsLoad => bodyweightPullUp
      ? kg != 0
      : exerciseId == null || (exerciseById(exerciseId!)?.supportsLoad ?? true);
  // Older versions allowed a blank (zero) assistance. Keep the set, but
  // don't give it an unbeatable record or use it as a comparison baseline.
  bool get hasComparableLoad => kg > 0 || !requiresPositiveLoad;
  bool improvesLoad(double previous) =>
      hasComparableLoad && (assisted ? kg < previous : kg > previous);
  String get recordLabel => assisted ? '辅助重量新低' : '个人重量新高';
  String get loadTitle => assisted
      ? '辅助重量'
      : weightedPullUp
      ? '额外负重'
      : '重量';
  String get loadPrefix => assisted
      ? '辅助 '
      : weightedPullUp
      ? '负重 '
      : '';
  String loadLabel(String weight, String weightUnit) {
    if (bodyweightPullUp && kg == 0) return '自重';
    return '$loadPrefix$weight $weightUnit';
  }

  bool get measured => unit != '次';
  String get summary => result(weight, 'kg');
  String result(String weight, String weightUnit) => measured && kg == 0
      ? '$reps $unit'
      : '${loadLabel(weight, weightUnit)} × $reps $unit';

  Map<String, Object> toJson() => {
    'exercise': exercise,
    'kg': kg,
    if (measured) ...{'quantity': reps, 'measure': unit} else 'reps': reps,
    'time': time.toUtc().toIso8601String(),
    'workout': ?workout,
    if (finished != null) 'finished': finished!.toUtc().toIso8601String(),
    'targetSets': ?targetSets,
    'exerciseRank': ?exerciseRank,
    'eventId': ?eventId,
    'exerciseId': ?exerciseId,
    if (supplemental) 'supplemental': true,
    if (note.isNotEmpty) 'note': note,
  };
  factory TrainingSet.fromJson(Map<String, dynamic> data) {
    final id = data['exerciseId'] as String?;
    final expected = id == null ? null : exerciseById(id);
    if (data.containsKey('measure') || data.containsKey('quantity')) {
      if (expected == null ||
          expected.unit == '次' ||
          expected.unit != data['measure'] ||
          expected.name != sourceName(data['exercise'] as String) ||
          data.containsKey('reps')) {
        throw const FormatException('动作与记录单位不匹配');
      }
    } else if (expected != null && expected.unit != '次') {
      throw const FormatException('缺少记录单位');
    }
    return TrainingSet(
      data['exercise'] as String,
      (data['kg'] as num).toDouble(),
      (data['quantity'] ?? data['reps']) as int,
      DateTime.parse(data['time'] as String).toLocal(),
      workout: data['workout'],
      finished: DateTime.tryParse(data['finished'] ?? '')?.toLocal(),
      targetSets: data['targetSets'],
      exerciseRank: data['exerciseRank'],
      eventId: data['eventId'],
      exerciseId: data['exerciseId'],
      supplemental: data['supplemental'] == true,
      note: data['note'] as String? ?? '',
    );
  }
}

class TrainingLog {
  const TrainingLog({this.directory});
  final Directory? directory;
  TodayTrainingPlan get todayPlan => TodayTrainingPlan(directory: directory);
  Future<File> _file() async {
    final dir = directory ?? await localDirectory();
    return File('${dir.path}/training-sets-v1.json');
  }

  Future<List<TrainingSet>> read() async {
    final file = await _file();
    final writer = _writer;
    if (writer != null) {
      await writer.open(file);
    } else {
      while (await LogWrite.interrupted(file)) {
        // A failed edit may trigger both a refresh and a new page read.
        // Let the active writer finish recovery before reading the log.
        final owner = _writers[_writerPath];
        if (owner == null) {
          await _exclusive(() => _writer!.open(file));
          break;
        }
        await owner.released.future;
      }
    }
    final raw = await file.exists()
        ? jsonDecode(await file.readAsString()) as List
        : [];
    final rows = raw
        .map((r) => TrainingSet.fromJson(r as Map<String, dynamic>))
        .toList();
    // Keep pending inbox events out of the persisted snapshot comparison.
    _placeNotes(rows);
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

  // Quick logging may append sets after a note. Move it before the editor
  // captures row identities, so a batch deleting oldest first never replaces
  // a later deletion target while passing the note on.
  static void _placeNotes(List<TrainingSet> rows) {
    if (!rows.any((s) => s.note.isNotEmpty)) return;
    final latest = <String, int>{};
    for (final (i, row) in rows.indexed) {
      final id = workoutKey(row);
      final previous = latest[id];
      if (previous == null || row.time.isAfter(rows[previous].time)) {
        latest[id] = i;
      }
    }
    for (final (i, row) in rows.indexed) {
      if (row.note.isEmpty) continue;
      final last = latest[workoutKey(row)]!;
      if (rows[last].note.isEmpty) {
        rows[last] = rows[last].noted(row.note);
        rows[i] = row.noted('');
      }
    }
  }

  File _removed(Directory inbox, String id) =>
      File('${inbox.path}/${base64Url.encode(utf8.encode(id))}.removed');

  // A correction must keep ownership from read through both atomic writes.
  // Its own save calls may re-enter, but another screen must reload and retry.
  static final _writerKey = Object();
  static final _writers = <String, LogWrite>{};
  String get _writerPath => directory?.absolute.path ?? '';
  LogWrite? get _writer {
    final owner = _writers[_writerPath];
    return Zone.current[_writerKey] == owner ? owner : null;
  }

  Future<T> withBackupLock<T>(Future<T> Function() operation) =>
      _exclusive(operation);

  Future<T> _exclusive<T>(Future<T> Function() write) async {
    final path = _writerPath;
    final owner = _writers[path];
    if (owner != null) {
      if (Zone.current[_writerKey] == owner) return write();
      throw StateError('正在保存，请重试');
    }
    final token = LogWrite();
    _writers[path] = token;
    try {
      return await runZoned(write, zoneValues: {_writerKey: token});
    } finally {
      try {
        await token.close();
      } finally {
        _writers.remove(path);
        token.released.complete();
      }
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
    final known = original.map((s) => s.eventId).whereType<String>().toSet();
    final proposed = next.map((s) => s.eventId).whereType<String>().toSet();
    var incoming = await _checkedIncoming(original, known, proposed);
    final removed = known.difference(proposed);
    if (removed.isNotEmpty) {
      await stageEventRemoval(original, removed);
      // The native inbox does not take the Dart writer lock. Revalidate the
      // staged snapshot and include events that arrived during staging.
      incoming = await _checkedIncoming(original, known, proposed);
    }
    final merged = [...next];
    final seen = {...known, for (final row in next) ?row.eventId};
    final pending = <TrainingSet>{};
    final surviving = next.map(workoutKey).toSet();
    // Each removed visit can pass its metadata to the first (newest)
    // surviving event, even if that event appears during the final write.
    final metadata = <String, List<TrainingSet>>{};
    for (final old in original) {
      if (old.note.isEmpty && old.finished == null) continue;
      final id = workoutKey(old);
      if (!surviving.contains(id)) (metadata[id] ??= []).add(old);
    }

    final writer = _writer!..correcting = true;
    var written = false;
    try {
      while (true) {
        final carriers = <TrainingSet>[];
        for (final event in incoming) {
          if (!seen.add(event.eventId!)) continue;
          var row = event;
          for (final old
              in metadata.remove(workoutKey(event)) ?? const <TrainingSet>[]) {
            if (old.note.isNotEmpty && row.note.isEmpty) {
              row = row.noted(old.note);
            }
            if (old.finished case final end?) row = row.finish(end);
          }
          if (identical(row, event)) {
            pending.add(event);
          } else {
            carriers.add(event);
          }
          final index = merged.indexWhere((s) => s.time.isBefore(row.time));
          merged.insert(index < 0 ? merged.length : index, row);
        }
        // Leave unrelated native events in the inbox. Only a new metadata
        // carrier needs another write, at most once per removed visit.
        if (!written || carriers.isNotEmpty) {
          await save(merged.where((row) => !pending.contains(row)).toList());
          written = true;
        }
        // A native writer may have appended events during any await above.
        // Keep the caller's unchanged row identities for subsequent edits.
        incoming = (await read())
            .where((row) => row.eventId != null && !seen.contains(row.eventId))
            .toList();
        if (incoming.isEmpty) {
          await writer.commit();
          return merged;
        }
      }
    } catch (error) {
      if (writer.active &&
          await writer.recover() &&
          error is FileSystemException) {
        throw RestoredCorrection(error);
      }
      rethrow;
    } finally {
      writer.correcting = false;
    }
  }

  Future<List<TrainingSet>> _checkedIncoming(
    List<TrainingSet> original,
    Set<String> known,
    Set<String> proposed,
  ) async {
    final latest = await read();
    final incoming = latest
        .where((s) => s.eventId != null && !known.contains(s.eventId))
        .toList();
    if (incoming.isNotEmpty) {
      // An undo must not replace a concurrent version of the same event.
      if (incoming.any((row) => proposed.contains(row.eventId))) {
        throw StateError('记录已更新，请重新打开');
      }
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
    // The active page may still hold the snapshot from its own quick save.
    final expected = [...original];
    _placeNotes(expected);
    _placeNotes(existing);
    if (existing.length != expected.length ||
        !expected.asMap().entries.every(
          (e) =>
              identical(e.value, existing[e.key]) ||
              mapEquals(e.value.toJson(), existing[e.key].toJson()),
        )) {
      throw StateError('记录已更新，请重新打开');
    }
    return incoming;
  }

  @protected
  Future<void> stageEventRemoval(
    List<TrainingSet> original,
    Set<String> removed,
  ) async {
    // Stage inbox-only rows in the durable log first. If the final rename
    // fails, the original row still wins over its inbox suppression marker.
    await save(original);
    final inbox = Directory('${(await _file()).parent.path}/lock-sets');
    for (final id in removed) {
      await _removed(inbox, id).create(recursive: true);
    }
  }

  Future<void> save(List<TrainingSet> sets) => _exclusive(() => _save(sets));

  /// Save the note for one workout session and return the resulting records.
  /// Empty or whitespace-only input clears the note.
  Future<List<TrainingSet>> saveNote(String id, String value) =>
      _exclusive(() async {
        final rows = await read();
        final next = [...rows];
        final note = value.trim();
        var found = false;
        // read() is newest first. Use the same ordering for tied timestamps as
        // deletion and backfill, and clear any previous copy on an earlier set.
        for (final (i, row) in rows.indexed) {
          if (workoutKey(row) != id) continue;
          final text = found ? '' : note;
          if (row.note != text) next[i] = row.noted(text);
          found = true;
        }
        if (!found) throw StateError('训练场次不存在');
        await save(next);
        return next;
      });

  Future<List<TrainingSet>> saveWorkoutNote(Workout workout, String value) =>
      saveNote(workout.id, value);

  Future<void> _save(List<TrainingSet> sets) async {
    final file = await _file();
    final writer = _writer!;
    await writer.open(file);
    final payload = jsonEncode(sets.map((s) => s.toJson()).toList());
    if (writer.correcting) await writer.prepare(payload);
    final pending = File('${file.path}.tmp');
    await pending.writeAsString(payload, flush: true);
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
    // Until commit these files are the only independent copy of events
    // arriving during the correction. read() deduplicates them by ID.
    if (writer.correcting) {
      writer.afterCommit = () => _clearEvents(file, sets);
    } else {
      await _clearEvents(file, sets);
    }
  }

  Future<void> _clearEvents(File file, List<TrainingSet> sets) async {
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
