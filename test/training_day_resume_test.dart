import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/rest_notification.dart';

import 'memory_figure_store.dart';

import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/navigation_home.dart';
import 'package:forty_five_lb/training_page.dart';

import 'memory_training_stores.dart';

import 'package:forty_five_lb/floor_training_session.dart';
import 'package:forty_five_lb/home_overview.dart';
import 'package:forty_five_lb/today_set_editor.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_overview.dart';
import 'package:forty_five_lb/workout.dart';

class _DroppedSave extends MemoryLog {
  @override
  Future<void> save(List<TrainingSet> sets) async {}
}

void main() {
  const name = '平板杠铃卧推';
  final last = DateTime(2026, 12, 21, 23, 55);
  final now = DateTime(2026, 12, 22, 0, 20);
  final id = last.toUtc().toIso8601String();
  final row = TrainingSet(name, 70, 6, last, workout: id);
  HomeOverview home(List<TrainingSet> rows, DateTime time) =>
      HomeOverview(rows, time, TrainingOverview(rows, time));

  test('23:55 未结束，00:20 仍计入历史但不能恢复', () {
    expect(home([row], last).active?.id, id);
    final today = home([row], now);
    expect(today.sessions, 1);
    expect(today.active, isNull);
    expect(Workout.active([row], now), isNull);
  });
  test('空草稿跨午夜不能恢复', () {
    final draft = FloorTrainingSession(id, name, 70, 6, false);
    expect(draft.valid([], last), isTrue);
    expect(draft.valid([], now), isFalse);
  });
  test('结束标记保存重读、编辑、删除末组后，同日及次日均不恢复', () async {
    final dir = await Directory.systemTemp.createTemp('resume-day-');
    addTearDown(() => dir.delete(recursive: true));
    final log = TrainingLog(directory: dir);
    final end = last.add(const Duration(minutes: 2));
    await log.save([
      row,
      TrainingSet(
        name,
        60,
        8,
        last.subtract(const Duration(minutes: 1)),
        workout: id,
      ),
    ]);
    var rows = await log.read();
    await log.saveCorrection(rows, [rows.first.finish(end), rows.last]);
    for (var i = 0; i < 3; i++) {
      rows = await TrainingLog(directory: dir).read();
      expect(rows.first.finished, end);
      expect(home(rows, end).active, isNull);
      expect(home(rows, now).active, isNull);
      if (i == 2) break;
      final change = i == 0
          ? SetCorrection.edit(rows.first, 72, 6)
          : SetCorrection.delete(rows.first);
      await log.saveCorrection(rows, change.apply(rows, end));
    }
  });

  test('同日超时仍为12小时，跨日实做沿用原场历史，多场只看最新场次', () {
    final start = DateTime(2026, 12, 21, 7);
    final early = TrainingSet(name, 60, 8, start, workout: 'early');
    expect(
      Workout.active([early], start.add(const Duration(hours: 12))),
      isNull,
    );
    expect(
      Workout.active([
        early,
      ], start.add(const Duration(hours: 11, minutes: 59)))?.id,
      'early',
    );
    final current = TrainingSet(name, 70, 6, now, workout: id);
    final result = home([current, row], now);
    expect(result.active?.id, id);
    expect(result.sessions, 1);
    expect(result.active!.sets, [row, current]);
    expect(Workout.active([current.finish(now), row, early], now), isNull);
    expect(Workout.active([current.finish(now), row], now), isNull);
  });

  late DateTime time;
  setUp(() => time = last);
  Future<void> mount(WidgetTester t, MemoryLog log) async {
    await t.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: NavigationHome(
          currentTime: () => time,
          log: log,
          gymStore: MemoryGym()
            ..options = const GymOptions(
              rest: 0,
              floorSelection: {TrainingFocus.chest},
            ),
          figure: DemoFigure.male,
          onSaveFigure: (_) async {},
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String text) async {
    final target = text == '结束训练'
        ? find.widgetWithText(FilledButton, text)
        : find.text(text);
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  void idle() {
    expect(find.text('开始训练'), findsOneWidget);
    expect(find.text('继续训练'), findsNothing);
    expect(find.textContaining('训练中 ·'), findsNothing);
    expect(find.textContaining('70 kg × 6 次'), findsNothing);
  }

  for (final path in ['前台', '后台', '重启', '点击瞬间']) {
    testWidgets('23:55→00:20 $path 更新首页，旧场不恢复，开始走部位选择', (t) async {
      final log = MemoryLog()..rows = [row];
      await mount(t, log);
      expect(find.text('继续训练'), findsOneWidget);
      if (path == '后台') {
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      }
      time = now;
      switch (path) {
        case '前台':
          await t.pump(const Duration(minutes: 5));
        case '后台':
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        case '重启':
          await mount(t, log);
        case '点击瞬间':
          await t.tap(find.text('继续训练'));
      }
      await t.pumpAndSettle();
      if (path != '点击瞬间') {
        idle();
        await tap(t, '开始训练');
      }
      expect(find.text('选择训练部位'), findsOneWidget);
      expect(find.byType(TrainingPage), findsNothing);
      expect(log.rows, [row]);
    });
  }

  for (final fromFloor in [false, true]) {
    testWidgets('结束入口 Floor=$fromFloor 成功即不可恢复，同日再开独立场次', (t) async {
      final log = MemoryLog()..rows = [row];
      await mount(t, log);
      if (fromFloor) {
        await tap(t, 'Floor');
        await tap(t, '已练 1 组 · 1 个动作');
      } else {
        await tap(t, '继续训练');
        await tap(t, '今日训练');
      }
      await tap(t, '结束训练');
      expect(log.rows.single.finished, last);
      await tap(t, '完成');
      await tap(t, 'Home');
      idle();
      await mount(t, log);
      idle();
      await tap(t, 'Floor');
      await tap(t, name);
      await tap(t, '第 1 组');
      expect(log.rows, hasLength(2));
      expect(log.rows.first.workout, isNot(id));
      expect(log.rows.last.finished, last);
      expect(Workout.active(log.rows, last)?.id, log.rows.first.workout);
      time = now;
      await mount(t, log);
      idle();
    });
  }

  testWidgets('写入未落盘不能报告结束成功', (t) async {
    final log = _DroppedSave()..rows = [row];
    await mount(t, log);
    await tap(t, '继续训练');
    await tap(t, '今日训练');
    await tap(t, '结束训练');
    expect(find.textContaining('未能结束训练'), findsOneWidget);
    expect(find.text('训练完成'), findsNothing);
    expect(log.rows, [row]);
  });

  testWidgets('首页快照滞后：点击继续后读到已结束，不能带入旧动作', (t) async {
    final log = MemoryLog()..rows = [row];
    await mount(t, log);
    log.rows = [row.finish(last)];
    await tap(t, '继续训练');
    idle();
    expect(find.byType(TrainingPage), findsNothing);
    expect(log.rows.single.finished, last);
  });

  testWidgets('跨日 Floor 不能滑回昨日草稿，重新打开第一组不串场', (t) async {
    final log = MemoryLog()..rows = [row];
    await mount(t, log);
    await tap(t, '继续训练');
    await tap(t, 'Floor');
    time = now;
    await t.dragFrom(const Offset(650, 32), const Offset(-300, 0));
    await t.pumpAndSettle();
    expect(find.byType(TrainingPage), findsNothing);
    await tap(t, name);
    await tap(t, '第 1 组');
    expect(log.rows.first.workout, isNot(id));
    expect(log.rows.last, same(row));
  });

  testWidgets('跨夜前已打开旧场但未在页面记组，首次记组另开今天的场次', (t) async {
    final log = MemoryLog()..rows = [row];
    await mount(t, log);
    await tap(t, '继续训练');
    time = now;
    await tap(t, '第 2 组');
    expect(log.rows, hasLength(2));
    expect(log.rows.first.workout, isNot(id));
    expect(log.rows.last, same(row));
    expect(Workout.active(log.rows, now)?.sets, [log.rows.first]);
  });

  testWidgets('训练页停留后台跨日，不自动恢复昨日场次', (t) async {
    final log = MemoryLog()..rows = [row];
    await mount(t, log);
    await tap(t, '继续训练');
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    time = now;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.byType(TrainingPage), findsNothing);
    idle();
    expect(log.rows, [row]);
  });

  testWidgets('旧训练快照不能覆盖另一入口已写入的结束标记', (t) async {
    final log = MemoryLog()..rows = [row];
    await mount(t, log);
    await tap(t, '继续训练');
    log.rows = [row.finish(last)];
    await tap(t, '第 2 组');
    expect(log.rows.single.finished, last);
    expect(find.textContaining('未能保存'), findsOneWidget);
  });

  testWidgets('昨日或已结束的通知不自动跳转，同日有效通知仍可恢复', (t) async {
    final messenger = t.binding.defaultBinaryMessenger;
    RestNotification.debugEnabled = true;
    addTearDown(() {
      RestNotification.debugEnabled = null;
      messenger.setMockMethodCallHandler(RestNotification.channel, null);
    });
    final current = DateTime.now();
    final yesterday = DateTime(
      current.year,
      current.month,
      current.day,
    ).subtract(const Duration(minutes: 1));
    for (final source in [
      TrainingSet(name, 70, 6, yesterday, workout: 'old'),
      TrainingSet(name, 70, 6, current, workout: 'ended', finished: current),
      TrainingSet(name, 70, 6, current, workout: 'stale'),
      TrainingSet(name, 70, 6, current, workout: 'live'),
    ]) {
      final log = MemoryLog()..rows = [source];
      messenger.setMockMethodCallHandler(
        RestNotification.channel,
        (c) async => c.method == 'open'
            ? jsonEncode({
                'workout': source.workout,
                'exercise': name,
                'source': source.workout == 'stale'
                    ? 'previous'
                    : restSource(source),
                'end': current
                    .add(const Duration(minutes: 2))
                    .millisecondsSinceEpoch,
              })
            : null,
      );
      await t.pumpWidget(
        TrainingApp(
          key: UniqueKey(),
          log: log,
          gymStore: MemoryGym(),
          figureStore: MemoryFigureStore(),
        ),
      );
      await t.pumpAndSettle();
      expect(
        find.byType(TrainingPage),
        source.workout == 'live' ? findsOneWidget : findsNothing,
      );
      expect(log.rows, [source]);
    }
  });

  for (final recording in [false, true]) {
    testWidgets('保持训练页跨午夜，实做连续=$recording', (t) async {
      final log = MemoryLog();
      await mount(t, log);
      await tap(t, 'Floor');
      await tap(t, name);
      if (recording) await tap(t, '第 1 组');
      time = now;
      await tap(t, recording ? '第 2 组' : '第 1 组');
      expect(
        log.rows.first.workout,
        recording ? id : now.toUtc().toIso8601String(),
      );
      expect(Workout.group(log.rows), hasLength(1));
      expect(log.rows, hasLength(recording ? 2 : 1));
      expect(log.rows.first.time, now);
    });
  }
}
