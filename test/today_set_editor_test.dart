import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/bench_motion/wheel.dart';
import 'package:forty_five_lb/brand_theme.dart';
import 'package:forty_five_lb/today_set_editor.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const name = '引体向上';
  const options = GymOptions(steps: {name: 1.25}, pounds: true);
  final weight = find.byKey(const ValueKey('编辑重量'));
  final count = find.byKey(const ValueKey('编辑次数'));
  Future<void> open(
    WidgetTester t,
    List<TrainingSet> rows,
    Future<void> Function(SetCorrection) save, {
    bool edit = false,
    bool dark = false,
    GymOptions prefs = options,
  }) async {
    await t.pumpWidget(
      MaterialApp(
        theme: dark ? ThemeData.dark() : buildBrandTheme(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => TodaySetEditor(
                  name: name,
                  records: rows,
                  options: prefs,
                  currentId: 'session',
                  goal: 4,
                  save: save,
                  original: edit ? rows.first : null,
                  number: edit ? 1 : null,
                ),
              ),
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('打开'));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(t.testTextInput.isVisible, isFalse);
  }

  Future<void> step(WidgetTester t, String action) async {
    await t.tap(find.byTooltip(action));
    await t.pumpAndSettle();
  }

  Future<void> slide(WidgetTester t, Finder selector, int delta) async {
    final width = t.getSize(selector).width;
    await t.drag(selector, Offset(-delta * width / (width >= 238 ? 7 : 5), 2));
    await t.pumpAndSettle();
    expect(t.testTextInput.isVisible, isFalse);
    expect(find.byType(TodaySetEditor), findsOneWidget);
  }

  for (final dark in [true, false]) {
    testWidgets('补记并排控件，320宽大字、键盘、切换时间和场次 dark=$dark', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 568);
      t.platformDispatcher.textScaleFactorTestValue = 1.7;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetViewInsets);
      final now = DateTime.now();
      SetCorrection? saved;
      await open(
        t,
        [
          TrainingSet(name, 10, 8, now, workout: 'session'),
          TrainingSet(
            name,
            22.5,
            9,
            now.subtract(const Duration(microseconds: 1)),
            workout: 'old',
            finished: now,
          ),
        ],
        (c) async => saved = c,
        dark: dark,
      );
      expect(t.getCenter(weight).dy, t.getCenter(count).dy);
      expect(t.getCenter(weight).dx, lessThan(t.getCenter(count).dx));
      expect(find.text('补记一组'), findsOneWidget);
      expect(find.text('取消'), findsNothing);
      expect(find.textContaining('左右滑动'), findsNothing);
      await step(t, '所属场次');
      await t.tap(find.textContaining('已结束'));
      await t.pumpAndSettle();
      expect(t.widget<BenchWheel>(weight).value, 22.5);
      await t.tap(count);
      await t.pumpAndSettle();
      t.view.viewInsets = const FakeViewPadding(bottom: 230);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), '12');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      await t.tap(find.text('补记一组'));
      await t.pumpAndSettle();
      expect(saved!.addition!.workout, 'old');
      expect(saved!.addition!.reps, 12);
      expect(saved!.addition!.finished, now);
      expect(t.takeException(), isNull);
    });
  }

  for (final editing in [true, false]) {
    testWidgets('${editing ? "修改" : "补记"}滑动重量次数、加减和重新读取，保留非整档及磅制精度', (t) async {
      late Directory dir;
      late TrainingLog log;
      late List<TrainingSet> rows;
      await t.runAsync(() async {
        dir = await Directory.systemTemp.createTemp('gym-editor-');
        log = TrainingLog(directory: dir);
        await log.save([
          TrainingSet(
            name,
            7.125,
            9,
            DateTime.now(),
            workout: 'session',
            targetSets: 4,
          ),
        ]);
        rows = await log.read();
      });
      addTearDown(() => dir.delete(recursive: true));
      SetCorrection? saved;
      await open(t, rows, (c) async {
        saved = c;
      }, edit: editing);
      expect(t.widget<BenchWheel>(weight).value, 7.125);
      await slide(t, weight, 2);
      expect(t.widget<BenchWheel>(weight).value, 9.625);
      await step(t, '减少重量');
      await slide(t, count, -2);
      expect(t.widget<BenchWheel>(count).value, 7);
      await step(t, '增加次数');
      expect(saved, isNull);
      await t.tap(find.text(editing ? '保存修改' : '补记一组'));
      await t.pumpAndSettle();
      await t.runAsync(() async {
        await log.saveCorrection(rows, saved!.apply(rows, DateTime.now()));
        final read = await log.read();
        expect(read, hasLength(editing ? 1 : 2));
        expect(read.first.kg, 8.375);
        expect(read.first.reps, 8);
        expect(read.first.workout, 'session');
        expect(read.first.targetSets, 4);
        expect(read.first.supplemental, !editing);
        if (editing) expect(read.first.time, rows.first.time);
      });
    });
  }

  testWidgets('无历史直接加减，自重与1次下限，点数字才输入，取消无写入', (t) async {
    await open(t, [], (c) async => fail('不应提交'), prefs: const GymOptions());
    expect(t.widget<BenchWheel>(weight).value, 0);
    expect(t.widget<BenchWheel>(count).value, 8);
    await step(t, '增加重量');
    expect(t.widget<BenchWheel>(weight).value, 5);
    await slide(t, weight, -2);
    expect(t.widget<BenchWheel>(weight).value, 0);
    await t.tap(count);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '2');
    await t.tap(find.text('确定'));
    await t.pumpAndSettle();
    await step(t, '减少次数');
    expect(t.widget<BenchWheel>(count).value, 1);
    expect(
      t
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.remove).last,
          )
          .onPressed,
      isNull,
    );
    await t.tap(weight);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '-5');
    await t.tap(find.text('确定'));
    await t.pumpAndSettle();
    expect(find.text('重量须为非负数'), findsOneWidget);
    await t.tap(find.text('取消').last);
    await t.pumpAndSettle();
    expect(t.widget<BenchWheel>(weight).value, 0);
    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    expect(find.byType(TodaySetEditor), findsNothing);
  });
}
