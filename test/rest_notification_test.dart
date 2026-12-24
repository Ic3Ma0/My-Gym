import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/rest_notification.dart';
import 'package:forty_five_lb/set_completion_feedback.dart';
import 'package:forty_five_lb/today_training_plan.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';
import 'floor_e_motion_test.dart' show deleteLatestSetAndClose;

class _Plan extends TodayTrainingPlan {
  @override
  Future<TodayArrangement> layout(DateTime day) async =>
      TodayArrangement({'俯卧撑'});
}

void main() {
  final now = DateTime(2026, 12, 15, 16);
  TrainingSet row(String n, {String id = 'current', int goal = 3}) =>
      TrainingSet(n, 0, 8, now, workout: id, targetSets: goal);
  test('同日多场按本场计数，完成后按今日安排跳过已完成，不虚构动作', () {
    final sets = [
      row('引体向上'),
      row('引体向上', id: 'old'),
      row('卷腹', id: 'old', goal: 1),
      row('深蹲', id: 'old'),
    ];
    String label(Map<String, int> goals, List<String> plan) =>
        restHint(sets, 'current', '引体向上', goals, plan, now);
    expect(label({}, ['深蹲']), '接下来 · 引体向上 · 第2组');
    // Yesterday's or this morning's completion cannot satisfy the current visit.
    expect(label({'引体向上': 1}, ['卷腹', '深蹲']), '接下来 · 卷腹 · 第1组');
    sets.insert(0, row('卷腹', goal: 1));
    expect(label({'引体向上': 1}, ['卷腹', '深蹲']), '接下来 · 深蹲 · 第1组');
    expect(label({'引体向上': 1}, []), '引体向上 · 已达目标');
    expect(restSource(sets.first.corrected(1, 6)), restSource(sets.first));
  });
  test('倒计时向上取整，暂停固定，冷启动后不使用旧的组间时长', () {
    RestClock read({int? paused}) => RestClock({
      'workout': 'id',
      'exercise': '引体向上',
      'source': 'event',
      'end': now.millisecondsSinceEpoch + 15001,
      'paused': paused,
    });
    expect(read().seconds(now), 16);
    expect(read().seconds(now.add(const Duration(minutes: 1))), 0);
    expect(
      read(paused: 30000).seconds(now.add(const Duration(minutes: 1))),
      30,
    );
  });
  testWidgets('速记关闭也可启动；通知暂停、加时、跳过，提前记组与删除末组同步', (t) async {
    final log = MemoryLog();
    final calls = <MethodCall>[];
    Map<String, dynamic>? active;
    final messenger = t.binding.defaultBinaryMessenger;
    RestNotification.debugEnabled = true;
    addTearDown(() {
      RestNotification.debugEnabled = null;
      messenger.setMockMethodCallHandler(RestNotification.channel, null);
    });
    messenger.setMockMethodCallHandler(RestNotification.channel, (c) async {
      calls.add(c);
      if (c.method == 'start') {
        final data = Map<String, dynamic>.from(c.arguments);
        active = {...data, 'end': data['start'] + data['seconds'] * 1000};
      } else if (c.method == 'control') {
        expect(c.arguments['workout'], active!['workout']);
        expect(c.arguments['source'], active!['source']);
        if (c.arguments['action'] == 'skip') {
          expect(active!['paused'], 35000);
          active = null;
        } else {
          expect(c.arguments['action'], 'subtract');
          active!['paused'] -= 15000;
        }
      } else if (c.method == 'sync' && c.arguments['removed'] == true) {
        expect(c.arguments['source'], active!['source']);
        active = null;
      }
      return active == null ? null : jsonEncode(active);
    });
    await t.pumpWidget(
      MaterialApp(
        home: TrainingPage(
          log: log,
          plan: _Plan(),
          options: const GymOptions(rest: 60),
          figure: DemoFigure.male,
          initialExercise: '引体向上',
        ),
      ),
    );
    await t.pumpAndSettle();
    final button = find.descendant(
      of: find.byType(SetCompletionButton),
      matching: find.byType(FilledButton),
    );
    await t.tap(button);
    await t.pumpAndSettle();
    expect(log.rows, hasLength(1));
    expect(active!['seconds'], 60);
    expect(active!['next'], '接下来 · 引体向上 · 第2组');
    for (final s in [35, 50]) {
      active!['paused'] = s * 1000;
      RestNotification.changes.value++;
      await t.pumpAndSettle();
      expect(find.text('继续'), findsNothing);
      expect(find.text('跳过休息'), findsOneWidget);
      expect(find.text('00:$s'), findsOneWidget);
    }
    await t.tap(find.text('−15 秒'));
    await t.pumpAndSettle();
    expect(find.text('00:35'), findsOneWidget);
    expect(log.rows, hasLength(1));
    final stale = {...active!};
    await t.tap(find.text('跳过休息'));
    await t.pumpAndSettle();
    expect(active, isNull);
    expect(log.rows, hasLength(1));
    expect(find.text('第 2 组'), findsOneWidget);
    active = {...stale}..remove('paused');
    RestNotification.changes.value++;
    await t.pumpAndSettle();
    expect(find.text('跳过休息'), findsOneWidget);
    active = null;
    RestNotification.changes.value++;
    await t.pumpAndSettle();
    expect(find.byTooltip('跳过休息'), findsNothing);
    await t.tap(button);
    await t.pumpAndSettle();
    await t.tap(button);
    await t.pumpAndSettle();
    expect(active!['next'], '接下来 · 俯卧撑 · 第1组');
    expect(calls.where((c) => c.method == 'start'), hasLength(3));
    await t.tap(find.text('今日训练'));
    await t.pumpAndSettle();
    await deleteLatestSetAndClose(t);
    expect(active, isNull);
    expect(log.rows, hasLength(2));
    active = stale;
    RestNotification.changes.value++;
    await t.pumpAndSettle();
    expect(find.byTooltip('跳过休息'), findsNothing);
  });
}
