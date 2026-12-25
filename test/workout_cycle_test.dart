import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

void main() {
  const name = '坐姿腿屈伸', opts = GymOptions();
  List<TrainingSet> visit(int day, List<int> reps, {double kg = 25}) => [
    for (var i = 0; i < reps.length; i++)
      TrainingSet(
        name,
        kg,
        reps[i],
        DateTime(2026, 1, day, 11, i),
        workout: DateTime(2026, 1, day, 11).toUtc().toIso8601String(),
        targetSets: 3,
      ),
  ];
  test('加重、接近、保持、连续两次回调按独立训练场次判定', () {
    expect(loadAdvice(name, visit(1, [12, 12, 12]), opts).kg, 30);
    expect(loadAdvice(name, visit(1, [12, 12]), opts).kg, 25);
    expect(loadAdvice(name, visit(1, [11, 12, 12]), opts).near, isTrue);
    expect(loadAdvice(name, visit(1, [6, 6, 7]), opts).kg, 25);
    expect(
      loadAdvice(name, [
        ...visit(1, [6, 6, 7]),
        ...visit(2, [5, 7, 6]),
      ], opts).kg,
      20,
    );
    expect(
      loadAdvice(
        name,
        visit(1, [12, 12, 12]),
        opts,
        current: visit(1, [12]).first.workout,
      ).kg,
      5,
    );
    final pounds = opts.withChanges({'pounds': true});
    expect(pounds.toKg(pounds.display(42.5)), closeTo(42.5, .00001));
    expect(
      Workout.group([
        ...visit(1, [8, 9]),
        ...visit(2, [9], kg: 30),
      ]).first.bests([
        ...visit(1, [8, 9]),
        ...visit(2, [9], kg: 30),
      ]),
      {name},
    );
  });
  test('锁屏事件与原记录合并，重复读取及保存不会重复记组', () async {
    final dir = await Directory.systemTemp.createTemp('45lb-action-');
    addTearDown(() => dir.delete(recursive: true));
    final log = TrainingLog(directory: dir);
    final old = visit(1, [8]).first;
    await log.save([old]);
    final inbox = await Directory('${dir.path}/lock-sets').create();
    final event = TrainingSet(
      name,
      25,
      9,
      DateTime(2026, 1, 1, 13),
      workout: old.workout,
      eventId: 'set-1',
    );
    final payload = jsonEncode(event.toJson());
    final file = File('${inbox.path}/set-1.json');
    await file.writeAsString(payload);
    for (var i = 0; i < 2; i++) {
      expect(await log.read(), hasLength(2));
    }
    await log.save(await log.read());
    expect(await file.exists(), isFalse);
    await file.writeAsString(payload);
    expect(await log.read(), hasLength(2));
  });
  testWidgets('结束训练后可从周记录重新查看当次摘要，已有磅制偏好仍用于录入', (t) async {
    final log = MemoryLog();
    final gym = MemoryGym()..options = const GymOptions(pounds: true);
    await t.pumpWidget(
      TrainingApp(
        log: log,
        gymStore: gym,
        figureStore: MemoryFigureStore(DemoFigure.female),
      ),
    );
    await t.pumpAndSettle();
    Future<void> tap(String text) async {
      final f = (text.startsWith('记下 ')
          ? find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · ${text.substring(3)}'))
          : find.text(text));
      await t.ensureVisible(f);
      await t.tap(f);
      await t.pumpAndSettle();
    }

    expect(find.text('训练记录'), findsNothing);
    await tap('开始训练');
    await tap('胸部');
    await tap('应用选择（1）');
    await tap('平板杠铃卧推');
    await tap('记下 44.1 lb × 8 次');
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('训练记录'), findsNothing);
    await tap('已练 1 组 · 1 个动作');
    await t.tap(find.widgetWithText(FilledButton, '结束训练'));
    await t.pumpAndSettle();
    expect(find.text('训练完成'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('保存备注'), findsNothing);
    expect(find.textContaining('训练备注'), findsNothing);
    expect(log.rows.single.finished, isNotNull);
    // Simulate a session written by a previous version.
    final id = log.rows.single.workout!;
    await log.saveNote(id, '今天握距很稳');
    await tap('完成');
    await tap('Week');
    await t.tap(find.bySemanticsLabel(RegExp('，训练日')));
    await t.pumpAndSettle();
    await tap('平板杠铃卧推');
    expect(find.text('44.09 lb', findRichText: true), findsOneWidget);
    expect(find.text('8 次', findRichText: true), findsOneWidget);
    await tap('关闭');
    await t.ensureVisible(find.text('查看月历'));
    await t.pumpAndSettle();
    await tap('查看月历');
    await t.drag(find.byType(ListView).last, const Offset(0, -390));
    await t.pumpAndSettle();
    final summary = find.textContaining(RegExp(r'^1 组')).last;
    await t.ensureVisible(summary);
    await t.pumpAndSettle();
    await t.tap(summary);
    await t.pumpAndSettle();
    await tap('完整成绩单  ›');
    expect(find.text('分享训练卡'), findsOneWidget);
    expect(find.text('训练备注：今天握距很稳'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('保存备注'), findsNothing);
    await tap('完成');
    await t.tap(find.byType(CloseButton));
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    expect(log.rows.single.note, '今天握距很稳');
    await log.saveNote(id, '下次保持');
    expect((await log.read()).single.note, '下次保持');
    await log.saveNote(id, '   ');
    expect((await log.read()).single.note, isEmpty);
    await tap('Home');
    await t.tap(find.byTooltip('个人中心'));
    await t.pumpAndSettle();
    expect(find.text('训练偏好'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap('Floor');
    final benchCard = find.text('平板杠铃卧推').last;
    await t.ensureVisible(benchCard);
    await t.tap(benchCard);
    await t.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 44.1 lb × 8 次')),
      findsOneWidget,
    );
  });
}
