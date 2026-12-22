import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

import 'training_log.dart';
import 'next_exercise.dart';

String restHint(
  List<TrainingSet> rows,
  String workout,
  String name,
  Map<String, int> goals,
  Iterable<String> plan,
  DateTime now, {
  bool afterGoal = false,
}) {
  final next = nextExercise(
    rows.where((r) => !r.time.isAfter(now)),
    workout,
    name,
    goals,
    plan,
    afterGoal: afterGoal,
  );
  return next == null
      ? '$name · 已达目标'
      : '接下来 · ${next.name} · 第${next.number}组';
}

String restSource(TrainingSet row) =>
    row.eventId ?? row.time.toUtc().toIso8601String();

class RestClock {
  RestClock(Map<String, dynamic> data)
    : workout = data['workout'],
      source = data['source'],
      exercise = data['exercise'],
      end = DateTime.fromMillisecondsSinceEpoch(data['end']),
      expires = data['expires'],
      paused = data['paused'];
  final String workout, source, exercise;
  final DateTime end;
  final int? paused, expires;

  bool expired(DateTime now) =>
      (expires != null && now.millisecondsSinceEpoch >= expires!) ||
      seconds(now) == 0;
  int seconds(DateTime now) =>
      ((paused ?? end.difference(now).inMilliseconds) / 1000).ceil().clamp(
        0,
        43200,
      );
}

class RestNotification {
  static const channel = MethodChannel('45lb/rest');
  static final changes = ValueNotifier(0);
  static bool Function()? returnToPage;
  @visibleForTesting
  static bool? debugEnabled;
  static bool get enabled =>
      debugEnabled ?? (Platform.isAndroid || Platform.isIOS);

  static void listen(VoidCallback? open) {
    if (!enabled) return;
    channel.setMethodCallHandler(
      open == null
          ? null
          : (call) async {
              if (call.method == 'open') open();
              if (call.method == 'changed') changes.value++;
            },
    );
  }

  // Without a native notification service keep only the active interval.
  // Inferring it from history would restart skipped or undone rests.
  static Map<String, dynamic>? _local;
  static RestClock? _localRequest(String method, Map<String, Object?> args) {
    final now = DateTime.now();
    final ms = now.millisecondsSinceEpoch;
    if (method == 'start') {
      final start = args['start'] as int;
      _local = {
        ...args,
        'end': start + (args['seconds'] as int) * 1000,
        'expires': start + const Duration(hours: 12).inMilliseconds,
      };
    }
    final state = _local;
    if (state == null) return null;
    final clock = RestClock(state);
    final same =
        args['workout'] == clock.workout && args['source'] == clock.source;
    if (clock.expired(now) ||
        (args['finished'] == true && args['workout'] == clock.workout) ||
        (same && (args['removed'] == true || args['action'] == 'skip'))) {
      _local = null;
      return null;
    }
    if (!same || method != 'control') return clock;
    final left = clock.paused ?? clock.end.millisecondsSinceEpoch - ms;
    switch (args['action']) {
      case 'pause':
        state['paused'] = left;
      case 'resume':
        state.remove('paused');
        state['end'] = ms + left;
      case 'add':
      case 'subtract':
        final adjusted = left + (args['action'] == 'add' ? 15000 : -15000);
        if (adjusted <= 0) {
          _local = null;
          return null;
        }
        if (clock.paused == null) {
          state['end'] = ms + adjusted;
        } else {
          state['paused'] = adjusted;
        }
    }
    return RestClock(state);
  }

  static Future<RestClock?> request(
    String method, [
    Map<String, Object?>? args,
  ]) async {
    if (!enabled) return _localRequest(method, args ?? const {});
    try {
      final json = await channel.invokeMethod<String>(method, args);
      return json == null ? null : RestClock(jsonDecode(json));
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
