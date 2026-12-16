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
      paused = data['paused'];
  final String workout, source, exercise;
  final DateTime end;
  final int? paused;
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
  static bool get enabled => debugEnabled ?? Platform.isAndroid;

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

  static Future<RestClock?> request(
    String method, [
    Map<String, Object?>? args,
  ]) async {
    if (!enabled) return null;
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
