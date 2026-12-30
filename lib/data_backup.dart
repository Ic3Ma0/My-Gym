import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:flutter/foundation.dart' show mergeSort, setEquals;

import 'exercise_catalog.dart';
import 'figure_picker.dart';
import 'training_log.dart';
import 'workout.dart';
import 'workout_routine.dart';

typedef Json = Map<String, dynamic>;

void _check(bool ok) {
  if (!ok) throw const FormatException('备份不完整或版本不兼容');
}

String _digest(List<int> bytes) => sha256.convert(bytes).toString();
String _photoName(List<int> bytes) => 'machine-${_digest(bytes)}.img';

class GymBackup {
  GymBackup(
    this.rows,
    this.options,
    this.excluded,
    this.plan,
    this.mode,
    this.figure,
    this.collapsed,
    this.photos,
  );
  final List<TrainingSet> rows;
  final GymOptions options;
  final List<String> excluded;
  final Json? plan;
  final ThemeMode mode;
  final DemoFigure figure;
  final bool collapsed;
  // Payloads keyed by machine name. Never use an imported filename for I/O.
  final Map<String, String> photos;

  // Local preview metadata only. A native retry can be invisible in rows
  // when its ID has already been saved to the log.
  Set<String> _inbox = const {};

  Json get _payload => {
    'sets': rows.map((s) => s.toJson()).toList(),
    'options': options.toJson(),
    'excluded': excluded,
    'plan': plan,
    'appearance': mode.name,
    'figure': figure.name,
    'collapsed': collapsed,
    'photos': photos,
  };
  String encode() {
    final data = _payload;
    return jsonEncode({
      'format': 'My Gym',
      'version': 1,
      'data': data,
      'sha256': _digest(utf8.encode(jsonEncode(data))),
    });
  }

  factory GymBackup.decode(String source) {
    try {
      final envelope = jsonDecode(source) as Json;
      final data = envelope['data'] as Json;
      _check(
        envelope['format'] == 'My Gym' &&
            envelope['version'] == 1 &&
            envelope['sha256'] == _digest(utf8.encode(jsonEncode(data))),
      );
      final rows = (data['sets'] as List)
          .map((r) => TrainingSet.fromJson(r))
          .toList();
      final events = <String>{};
      for (final s in rows) {
        _check(
          s.exercise.isNotEmpty &&
              s.kg.isFinite &&
              s.kg >= 0 &&
              s.reps > 0 &&
              (s.targetSets ?? 1) > 0 &&
              (s.exerciseRank ?? 0) >= 0 &&
              (s.workout?.isNotEmpty ?? true) &&
              (s.exerciseId?.isNotEmpty ?? true),
        );
        if (s.eventId case final id?) {
          _check(
            RegExp(r'^[a-zA-Z0-9-]{1,128}$').hasMatch(id) && events.add(id),
          );
        }
      }
      final options = GymOptions.fromJson(data['options']);
      _check(
        options.days.every((d) => d >= 1 && d <= 7) &&
            options.rest >= 0 &&
            options.rest <= 86400 &&
            options.steps.values.every((s) => s.isFinite && s > 0),
      );
      final photos = Map<String, String>.from(data['photos']);
      final names = <String>[];
      for (final entry in options.custom.entries) {
        final name = entry.key, machine = entry.value;
        _check(
          name.isNotEmpty &&
              exerciseName(name) == name &&
              name != legacyBench &&
              !originalCatalog.any((e) => sameExerciseName(e.name, name)) &&
              !names.any((n) => sameExerciseName(n, name)) &&
              machine.kg.isFinite &&
              machine.kg >= 0 &&
              machine.region.isNotEmpty,
        );
        names.add(name);
        if (machine.photo.isNotEmpty) {
          final bytes = base64Decode(photos[name]!);
          _check(bytes.isNotEmpty && machine.photo == _photoName(bytes));
        }
      }
      _check(
        photos.keys.every((n) => options.custom[n]?.photo.isNotEmpty == true),
      );
      final plan = data['plan'] as Json?;
      if (plan != null) {
        final date = DateTime.parse(plan['date']);
        RoutineState.fromJson(plan);
        _check(
          plan.keys.every(
                const {
                  'date',
                  'names',
                  'order',
                  'removed',
                  'routines',
                  'activeRoutine',
                }.contains,
              ) &&
              ['order', 'removed'].every(
                (key) =>
                    !plan.containsKey(key) ||
                    (plan[key] is List &&
                        (plan[key] as List).every(
                          (e) => e is String && e.isNotEmpty,
                        )),
              ) &&
              DateTime(date.year, date.month, date.day).toIso8601String() ==
                  plan['date'] &&
              (plan['names'] as List).every((e) => e is String && e.isNotEmpty),
        );
      }
      final result = GymBackup(
        rows,
        options,
        List<String>.from(data['excluded']),
        plan,
        ThemeMode.values.byName(data['appearance']),
        DemoFigure.values.byName(data['figure']),
        data['collapsed'],
        photos,
      );
      // Reject missing, unknown or silently defaulted fields, even with a valid digest.
      _check(jsonEncode(result._payload) == jsonEncode(data));
      // Only after verifying the original bytes and exact schema. Old v1
      // exports placed notes before reading pending lock-screen events.
      _placePendingNotes(rows);
      return result;
    } catch (_) {
      throw const FormatException('备份损坏或版本不兼容');
    }
  }

  static void _placePendingNotes(List<TrainingSet> rows) {
    // Log reads are stable, newest first. A displaced session note is
    // unambiguous only if every set ahead of it could be an inbox event.
    final latest = <String, int>{};
    final persisted = <String>{};
    for (final (i, row) in rows.indexed) {
      _check(i == 0 || !row.time.isAfter(rows[i - 1].time));
      final id = row.workout;
      if (id == null) continue;
      final last = latest.putIfAbsent(id, () => i);
      if (row.note.isNotEmpty && last != i) {
        _check(
          rows[last].note.isEmpty &&
              !persisted.contains(id) &&
              rows[last].time.isAfter(row.time),
        );
        rows[last] = rows[last].noted(row.note);
        rows[i] = row.noted('');
      }
      if (row.eventId == null) persisted.add(id);
    }
  }

  String csv() {
    String quote(Object value) {
      var s = value.toString();
      if (RegExp(r'^[\s\u0000-\u001f\uFEFF]*[=+@\-＝＋＠－]|^[\t\r\n]')
          .hasMatch(s)) {
        s = "'$s";
      }
      return '"${s.replaceAll('"', '""')}"';
    }

    final measurements = rows.any((r) => r.measured);
    final out = StringBuffer(
      '\ufeff时间（UTC）,场次,动作,动作标识,重量,单位,${measurements ? "数值,记录单位" : "次数"},训练备注,动作备注,原始重量（kg）\r\n',
    );
    for (final row in rows.reversed) {
      out.write(
        [
          row.time.toUtc().toIso8601String(),
          workoutKey(row),
          row.exercise,
          row.exerciseId ?? row.exercise,
          options.pounds ? options.weight(row.kg) : row.weight,
          options.unit,
          row.reps,
          if (measurements) row.unit,
          row.note,
          options.notes[row.exercise] ?? '',
          row.weight,
        ].map(quote).join(','),
      );
      out.write('\r\n');
    }
    return out.toString();
  }
}

class BackupPreview {
  BackupPreview(this.local, this.incoming) {
    // A correction changes weight/reps but keeps the original timestamp.
    String key(TrainingSet s) => s.eventId == null
        ? jsonEncode([s.workout, s.time.toUtc().toIso8601String()])
        : 'event:${s.eventId}';
    final byKey = <String, List<String>>{};
    for (final row in local.rows) {
      (byKey[key(row)] ??= []).add(jsonEncode(row.toJson()));
    }
    final custom = {...local.options.custom};
    final photos = {...local.photos};
    final blocked = <String>{};
    final reserved = {
      ...?local.plan?['names'] as List?,
      for (final p in RoutineState.fromJson(local.plan ?? const {}).library)
        ...p.exercises.keys,
    };
    for (final e in incoming.options.custom.entries) {
      // Merging a personal machine into an existing built-in history would
      // retroactively change the meaning of those sets and plans.
      if (local.options.machineName(e.key) == null &&
          catalogEntry(e.key)?.expanded == true &&
          (local.rows.any((row) => row.exercise == e.key) ||
              reserved.contains(e.key))) {
        blocked.add(e.key);
        continue;
      }
      final old = local.options.machineName(e.key);
      if (old != null) {
        if (old != e.key || jsonEncode(custom[old]) != jsonEncode(e.value)) {
          blocked.add(e.key);
        }
        continue;
      }
      custom[e.key] = e.value;
      if (incoming.photos[e.key] case final photo?) photos[e.key] = photo;
    }
    machineConflicts = blocked.length;
    final rows = [...local.rows];
    for (final row in incoming.rows) {
      final bucket = byKey[key(row)];
      if (blocked.contains(row.exercise) ||
          local.options.machineName(row.exercise) != null &&
              incoming.options.machineName(row.exercise) == null &&
              catalogEntry(row.exercise)?.expanded == true) {
        conflicts++;
        continue;
      }
      if (bucket == null) {
        rows.add(row);
        added++;
      } else if (bucket.remove(jsonEncode(row.toJson()))) {
        duplicates++;
      } else {
        conflicts++;
      }
    }
    mergeSort(rows, compare: (a, b) => b.time.compareTo(a.time));
    merged = GymBackup(
      rows,
      local.options.withChanges({
        'custom': custom.map((k, v) => MapEntry(k, v.toJson())),
      }),
      local.excluded,
      local.plan,
      local.mode,
      local.figure,
      local.collapsed,
      photos,
    );
  }
  final GymBackup local, incoming;
  late final GymBackup merged;
  int added = 0, duplicates = 0, conflicts = 0, machineConflicts = 0;
}

class RestoredEventConflict extends StateError {
  RestoredEventConflict() : super('锁屏记录冲突，已恢复原记录并另存重试内容。');
}

class BackupStore {
  BackupStore(this.log, this.root);
  final TrainingLog log;
  final Directory root;
  File _file(String name) => File('${root.path}/$name');
  static const _history = 'training-sets-v1.json',
      _options = 'gym-options-v1.json',
      _plan = 'today-plan.json',
      _excluded = 'gym-equipment.json',
      _mode = 'appearance.txt',
      _figure = 'demo-figure.txt',
      _bench = 'bench-collapsed.txt';
  static const _files = [
    _history,
    _options,
    _plan,
    _excluded,
    _mode,
    _figure,
    _bench,
  ];
  static const _journal = 'restore.pending', _previous = 'before-import.json';
  Future<GymBackup> snapshot() async {
    Future<String> read(String name, String fallback) async {
      final f = _file(name);
      return await f.exists() ? await f.readAsString() : fallback;
    }

    final raw = jsonDecode(await read(_options, '{}')) as Json;
    final options = GymOptions.fromJson(raw);
    _check(options.toJson().keys.toSet().containsAll(raw.keys));
    final photos = <String, String>{};
    final machines = <String, Json>{};
    for (final e in options.custom.entries) {
      final machine = e.value;
      machines[e.key] = machine.toJson();
      if (machine.photo.isEmpty) continue;
      _check(
        RegExp(r'^machine-(?:[0-9]+|[a-f0-9]{64})\.img$')
            .hasMatch(machine.photo),
      );
      final bytes = await _file(machine.photo).readAsBytes();
      photos[e.key] = base64Encode(bytes);
      machines[e.key]!['photo'] = _photoName(bytes);
    }
    // Resolve any interrupted removal before exporting the public plan schema.
    await log.todayPlan.layout(DateTime.now());
    final inbox = await _inboxFiles();
    final rows = await log.read();
    // Do not silently discard fields written by a newer app.
    final stored = jsonDecode(await read(_history, '[]')) as List;
    for (final row in stored) {
      _check(
        (row as Json).keys.every(
          const {
            'exercise',
            'exerciseId',
            'kg',
            'reps',
            'measure',
            'quantity',
            'time',
            'workout',
            'finished',
            'targetSets',
            'exerciseRank',
            'eventId',
            'supplemental',
            'note',
          }.contains,
        ),
      );
    }
    final backup = GymBackup(
      rows,
      options.withChanges({'custom': machines}),
      List<String>.from(jsonDecode(await read(_excluded, '[]'))),
      jsonDecode(await read(_plan, 'null')),
      ThemeMode.values.byName((await read(_mode, 'light')).trim()),
      DemoFigure.values.byName((await read(_figure, 'male')).trim()),
      await read(_bench, '0') == '1',
      photos,
    );
    return GymBackup.decode(backup.encode()).._inbox = inbox;
  }

  Future<GymBackup> previous() async =>
      GymBackup.decode(await _file(_previous).readAsString());
  Future<bool> hasPrevious() => _file(_previous).exists();

  Future<void> _atomic(String name, List<int> bytes) async {
    final temp = _file('$name.importing');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(_file(name).path);
  }

  // Keep exact pre-images until the commit marker disappears. Recovery can
  // itself be interrupted and retried without consuming the originals.
  Future<void> recover() async {
    final journal = _file(_journal);
    if (!await journal.exists()) return;
    final present = List<String>.from(
      jsonDecode(await _file('restore.manifest').readAsString()),
    );
    for (final name in _files) {
      if (present.contains(name)) {
        final copy = _file('$name.rollback');
        if (await copy.exists()) await copy.rename(_file(name).path);
      } else if (await _file(name).exists()) {
        await _file(name).rename(_file('$name.uncommitted').path);
      }
    }
    final conflicts = <String>{};
    for (final entry in present.where((s) => s.startsWith('lock-sets/'))) {
      final match = RegExp(r'^lock-sets/([a-zA-Z0-9-]+)\.json$')
          .firstMatch(entry);
      _check(match != null);
      final archived = _file('$entry.archived'), active = _file(entry);
      if (!await archived.exists()) {
        // Interrupted before archiving or after an earlier rollback.
        _check(await active.exists());
        continue;
      }
      // Reserve the native filename without replacing a concurrent retry.
      // Native writers publish complete, nonempty JSON via atomic rename.
      try {
        await active.create(exclusive: true);
      } on PathExistsException {
        // A retry or an empty reservation left by interrupted recovery.
      }
      if (await active.length() == 0) {
        await archived.rename(active.path);
        continue;
      }
      final retry = await active.readAsBytes();
      final hash = _digest(retry);
      if (hash == _digest(await archived.readAsBytes())) continue;
      // Keep both exact payloads outside the set of live .json files. A
      // normal log save may remove the native retry once its ID is durable.
      final name = '$entry.retry-$hash';
      if (!await _file(name).exists()) await _atomic(name, retry);
      _check(_digest(await _file(name).readAsBytes()) == hash);
      conflicts.add(match!.group(1)!);
    }
    if (conflicts.isNotEmpty) {
      // The pre-image is authoritative even for an old manifest interrupted
      // before rename, where .archived may belong to an earlier transaction.
      // Persist only missing originals. TrainingLog already gives durable
      // IDs precedence over inbox retries, including on the next cold start.
      final before = GymBackup.decode(await journal.readAsString());
      final history = _file(_history);
      final rows = await history.exists()
          ? jsonDecode(await history.readAsString()) as List
          : [];
      final missing = conflicts.difference({
        for (final row in rows)
          if (row['eventId'] case final String id) id,
      });
      if (missing.isNotEmpty) {
        // Export may have moved a session note from the durable log to
        // the pending row. Let TrainingLog place it once on the next read.
        final noted = {
          for (final raw in rows)
            if ((raw['note'] ?? '') != '')
              workoutKey(TrainingSet.fromJson(raw)),
        };
        for (final row in before.rows) {
          if (!missing.remove(row.eventId)) continue;
          rows.add(
            (noted.contains(workoutKey(row)) ? row.noted('') : row).toJson(),
          );
        }
        _check(missing.isEmpty);
        await _atomic(_history, utf8.encode(jsonEncode(rows)));
      }
    }
    await journal.delete();
    if (conflicts.isNotEmpty) throw RestoredEventConflict();
  }

  Future<Set<String>> _inboxFiles() async {
    final inbox = Directory('${root.path}/lock-sets');
    if (!await inbox.exists()) return {};
    return {
      await for (final item in inbox.list(followLinks: false))
        if (item is File && item.path.endsWith('.json'))
          'lock-sets/${item.uri.pathSegments.last}',
    };
  }

  Future<void> apply(BackupPreview preview, {required bool restore}) =>
      log.withBackupLock(() async {
        if (await _file(_journal).exists()) throw StateError('请重启以恢复上次操作');
        final next = GymBackup.decode(
          (restore ? preview.incoming : preview.merged).encode(),
        );
        final current = await snapshot();
        final inbox = current._inbox;
        if (Workout.active(current.rows, DateTime.now()) != null) {
          throw StateError('请先结束当前训练');
        }
        final before = current.encode();
        if (before != preview.local.encode() ||
            !setEquals(inbox, preview.local._inbox)) {
          throw StateError('本机数据已变化，请重新预览');
        }
        if (before == next.encode()) return;
        final present = <String>[];
        for (final name in _files) {
          if (await _file(name).exists()) {
            await _atomic('$name.rollback', await _file(name).readAsBytes());
            present.add(name);
          }
        }
        for (final value in next.photos.values) {
          final bytes = base64Decode(value);
          final name = _photoName(bytes);
          if (!await _file(name).exists()) {
            await _atomic(name, bytes);
          } else {
            _check(_digest(await _file(name).readAsBytes()) == _digest(bytes));
          }
        }
        if ((await snapshot()).encode() != before) {
          throw StateError('数据已变化，请重新预览');
        }
        // Retire only events that were visible in the confirmed snapshot.
        // Native writers may append unrelated events throughout this operation.
        final events = {
          for (final row in current.rows)
            if (row.eventId case final id?) 'lock-sets/$id.json',
        }.intersection(inbox);
        // Never overwrite a previous archive or let an interrupted rename
        // mistake it for the current transaction's original.
        for (final name in events) {
          final old = _file('$name.archived');
          if (await old.exists()) {
            final saved = await old.parent.createTemp('previous-');
            await old.rename('${saved.path}/${old.uri.pathSegments.last}');
          }
        }
        await _atomic(
          'restore.manifest',
          utf8.encode(jsonEncode([...present, ...events])),
        );
        await _atomic(_journal, utf8.encode(before));
        try {
          for (final name in events) {
            await _file(name).rename(_file('$name.archived').path);
          }
          final data = {
            _history: jsonEncode(next.rows),
            _options: jsonEncode(next.options),
            _excluded: jsonEncode(next.excluded),
            _mode: next.mode.name,
            _figure: next.figure.name,
            _bench: next.collapsed ? '1' : '0',
            _plan: jsonEncode(next.plan ?? {'date': '', 'names': []}),
          };
          for (final e in data.entries) {
            if (e.key == _plan && next.plan == null) {
              if (await _file(_plan).exists()) {
                await _file(_plan).rename(_file('$_plan.uncommitted').path);
              }
            } else {
              await _atomic(e.key, utf8.encode(e.value));
            }
          }
          // A new event sharing an incoming ID is hidden by log deduplication.
          // Check filenames too, without retiring anything that arrived later.
          if ((await snapshot()).encode() != next.encode() ||
              !setEquals(await _inboxFiles(), inbox.difference(events))) {
            throw StateError('锁屏记录发生变化，请重新预览');
          }
          await _file(_journal).rename(_file(_previous).path);
        } catch (_) {
          await recover();
          rethrow;
        }
      });
}
