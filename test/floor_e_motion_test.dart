import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_progress_bar.dart';
import 'package:forty_five_lb/floor_swipe_row.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/today_set_editor.dart';
import 'package:forty_five_lb/training_log.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

Future<void> deleteLatestSetAndClose(WidgetTester t) async {
  final current = t.widget<FloorEditor>(find.byType(FloorEditor)).current!;
  final button = find
      .byTooltip(RegExp('^删除${RegExp.escape(current)}第[0-9]+组'))
      .last;
  await t.ensureVisible(button);
  await t.pumpAndSettle();
  await t.tap(button);
  await t.pumpAndSettle();
  await t.tap(find.byTooltip('关闭'));
  await t.pumpAndSettle();
}

void main() {
  const name = '平板杠铃卧推';
  final lines = find.byType(FloorSwipeRow);
  final extents = find.byType(FloorExtent);
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<MemoryLog> launch(
    WidgetTester t, {
    int count = 2,
    bool reduced = false,
    bool open = true,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = Size(reduced ? 320 : 390, 791);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    if (reduced) {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    }
    final now = DateTime.now();
    final log = MemoryLog()
      ..rows = [
        for (var i = count; i > 0; i--)
          TrainingSet(name, i * 10.0, 8, now, workout: 'today'),
      ];
    await t.pumpWidget(
      TrainingApp(
        initialMode: reduced ? ThemeMode.dark : ThemeMode.light,
        log: log,
        gymStore: MemoryGym(),
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.text('Floor'));
    if (open) await tap(t, find.byType(FloorProgressBar));
    return log;
  }

  for (final reduced in [false, true]) {
    testWidgets('动作标题删除至空，全宽返回训练，大字深色 $reduced', (t) async {
      final log = await launch(t, count: 1, reduced: reduced);
      await tap(
        t,
        find.descendant(
          of: find.byType(FloorEditor),
          matching: find.text(name),
        ),
      );
      await tap(t, find.text('今日训练'));
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpAndSettle();
      await tap(t, find.byTooltip('删除平板杠铃卧推第1组'));
      expect(log.rows, isEmpty);
      expect(find.textContaining('撤回'), findsNothing);
      expect(find.byIcon(Icons.undo), findsNothing);
      final back = find.widgetWithText(FilledButton, '返回训练');
      expect(
        t.getSize(back).width,
        closeTo(t.view.physicalSize.width * .94, 1),
      );
      await tap(t, back);
      expect(find.byType(FloorEditor), findsNothing);
      expect(find.text('第 1 组'), findsOneWidget);
      expect(log.rows, isEmpty);
    });
    testWidgets('动作标题与底栏共享进度、编辑、删除、完成，减少动画 $reduced', (t) async {
      final log = await launch(t, open: false, reduced: reduced);
      Future<void> press(Finder target) async {
        await t.ensureVisible(target);
        await t.pumpAndSettle();
        await tap(t, target);
      }

      final highlight = find.byKey(const ValueKey('当前动作-平板杠铃卧推'));
      await press(find.byType(FloorProgressBar));
      expect(highlight, findsNothing);
      expect(find.text('2/3 组'), findsOneWidget);
      await press(
        find.descendant(
          of: find.byType(FloorEditor),
          matching: find.text(name),
        ),
      );
      await press(find.text('今日训练'));
      expect(highlight, findsOneWidget);
      expect(find.textContaining('撤回'), findsNothing);
      expect(find.byTooltip('撤销上一组'), findsNothing);
      final finish = find.widgetWithText(FilledButton, '结束训练');
      expect(
        t.getSize(finish).width,
        closeTo(t.view.physicalSize.width * .94, 1),
      );
      expect(find.text('总训练量　240 kg', findRichText: true), findsOneWidget);
      await t.drag(lines.first, const Offset(100, 0));
      await t.pumpAndSettle();
      expect(find.text('3 组完成'), findsOneWidget);
      expect(log.rows.map((r) => r.kg), [20, 10, 10]);
      await press(find.byTooltip('增加次数').last);
      expect(log.rows.first.reps, 9);
      await press(find.byTooltip('关闭'));
      expect(find.bySemanticsLabel('本场已完成 3 组，目标 3 组'), findsOneWidget);
      await press(find.text('加练一组'));
      expect(log.rows, hasLength(3));
      await press(find.text('Floor'));
      await press(find.byType(FloorProgressBar));
      expect(find.text('3/4 组'), findsOneWidget);
      expect(find.text('总训练量　340 kg', findRichText: true), findsOneWidget);
      expect(highlight, findsNothing);
      await t.drag(lines.last, const Offset(-90, 0));
      await t.pumpAndSettle();
      expect(log.rows, hasLength(2));
      expect(find.text('撤回'), findsNothing);
      await press(find.text('再来一组'));
      await press(find.byTooltip('增加次数').last);
      expect(log.rows.first.reps, 9);
      await press(
        find.descendant(
          of: find.byType(FloorEditor),
          matching: find.text(name),
        ),
      );
      await press(find.text('今日训练'));
      expect(find.text('3/4 组'), findsOneWidget);
      await press(find.text('结束训练'));
      expect(find.text('训练完成'), findsOneWidget);
      expect(log.rows.where((r) => r.finished != null), hasLength(1));
      await press(find.text('完成'));
      expect(find.byType(FloorProgressBar), findsOneWidget);
      expect(log.rows, hasLength(3));
    });
  }
  testWidgets('部位并集、取消、清空，底栏不受筛选影响', (t) async {
    await launch(t, open: false);
    expect(find.text('常用动作'), findsOneWidget);
    await tap(t, find.text('背部'));
    expect(find.text(name), findsNothing);
    expect(find.text('杠铃俯身划船'), findsOneWidget);
    await tap(t, find.text('胸部'));
    expect(find.text(name), findsOneWidget);
    expect(find.text('杠铃俯身划船'), findsOneWidget);
    await tap(t, find.text('胸部'));
    expect(find.text(name), findsNothing);
    expect(find.text('已练 2 组 · 1 个动作'), findsOneWidget);
    await tap(t, find.text('清空'));
    expect(find.text('常用动作'), findsOneWidget);
    expect(find.textContaining('其他可练动作'), findsOneWidget);
  });

  testWidgets('方向锁、超程、回弹、松手复制，逐帧展开和收拢', (t) async {
    final log = await launch(t);
    final marker = find.byTooltip('删除$name第1组');
    double x() => t.getCenter(marker.first).dx;
    final origin = x();
    final gesture = await t.startGesture(t.getCenter(lines.first));
    await gesture.moveBy(const Offset(7, 0));
    await t.pump();
    expect(x(), origin);
    await gesture.moveBy(const Offset(1, 0));
    await t.pump();
    expect(x(), origin + 8);
    await gesture.moveBy(const Offset(40, 0));
    await gesture.up();
    await t.pump();
    await t.pump(const Duration(milliseconds: 70));
    expect(x(), inExclusiveRange(origin, origin + 48));
    await t.pump(const Duration(milliseconds: 190));
    expect(x(), closeTo(origin, .01));
    expect(log.rows, hasLength(2));
    final diagonal = await t.startGesture(t.getCenter(lines.first));
    await diagonal.moveBy(const Offset(9, 8));
    await diagonal.moveBy(const Offset(100, 0));
    await diagonal.up();
    await t.pumpAndSettle();
    expect(log.rows, hasLength(2));
    final swipe = await t.startGesture(t.getCenter(lines.first));
    await swipe.moveBy(const Offset(162, 0));
    await t.pump();
    final limit = t.getSize(lines.first).width * .21;
    final extra = 162 - limit;
    expect(x(), closeTo(origin + limit + extra / (1 + extra / 90), .01));
    expect(log.rows, hasLength(2));
    await swipe.up();
    await t.pump();
    expect(log.rows.map((s) => s.kg), [20, 10, 10]);
    final heights = <double>[];
    for (var i = 0; i < 21; i++) {
      heights.add(t.getSize(extents.at(2)).height);
      if (i == 2) {
        expect(
          t
              .widget<Opacity>(
                find
                    .descendant(of: lines.at(1), matching: find.byType(Opacity))
                    .first,
              )
              .opacity,
          0,
        );
      }
      if (i == 6) expect(x(), inExclusiveRange(origin, origin + 117));
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(heights.first, 0);
    expect(heights.last, 54);
    expect(heights, isSorted<num>());
    expect(heights.toSet().length, greaterThan(10));
    expect(x(), closeTo(origin, .01));
    await t.drag(lines.first, const Offset(-95, 0));
    await t.pump();
    expect(log.rows, hasLength(2));
    await t.pump(const Duration(milliseconds: 90));
    expect(t.getSize(extents.at(1)).height, 54);
    expect(x(), lessThan(origin - 95));
    await t.pump(const Duration(milliseconds: 100));
    expect(t.getSize(extents.at(1)).height, inExclusiveRange(0, 54));
    await t.pumpAndSettle();
    expect(lines, findsNWidgets(2));
    expect(log.rows, hasLength(2));
    await tap(t, find.byTooltip('关闭'));
    await tap(t, find.byType(FloorProgressBar));
    expect(lines, findsNWidgets(2));
  });
  testWidgets('数字直接输入、加减、快速连续滑动、删最后一组整卡收拢', (t) async {
    final log = await launch(t, count: 1);
    await tap(t, find.bySemanticsLabel('10 kg'));
    await t.enterText(find.byType(TextField), '12.25');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(log.rows.single.kg, 12.25);
    await tap(t, find.bySemanticsLabel('8 次'));
    await t.enterText(find.byType(TextField), '0');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(find.textContaining('输入无效'), findsOneWidget);
    expect(log.rows.single.reps, 8);
    await tap(t, find.byTooltip('增加次数'));
    expect(log.rows.single.reps, 9);
    for (var i = 0; i < 2; i++) {
      await t.drag(lines.first, const Offset(100, 0));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(log.rows, hasLength(3));
    for (var i = 0; i < 2; i++) {
      await t.drag(lines.last, const Offset(-100, 0));
      await t.pumpAndSettle();
    }
    final height = t.getSize(extents.first).height;
    await t.drag(lines.first, const Offset(-100, 0));
    await t.pump();
    expect(log.rows, isEmpty);
    expect(t.getSize(extents.first).height, height);
    await t.pump(const Duration(milliseconds: 165));
    expect(t.getSize(extents.first).height, inExclusiveRange(0, height));
    await t.pumpAndSettle();
    expect(extents, findsNothing);
    expect(find.textContaining('撤回'), findsNothing);
    await tap(t, find.text('返回动作列表'));
    expect(find.byType(FloorProgressBar), findsNothing);
    expect(log.rows, isEmpty);
  });
  testWidgets('复制按钮、实时训练量、快速连续删除至空', (t) async {
    final log = await launch(t, count: 1);
    await tap(t, find.text('再来一组'));
    expect(log.rows.map((r) => r.kg), [10, 10]);
    expect(find.text('总训练量　160 kg', findRichText: true), findsOneWidget);
    await t.drag(lines.first, const Offset(-90, 0));
    await t.pump();
    await t.drag(lines.last, const Offset(-90, 0));
    await t.pumpAndSettle();
    expect(log.rows, isEmpty);
    expect(lines, findsNothing);
    expect(find.text('总训练量　0 kg', findRichText: true), findsOneWidget);
    await tap(t, find.byTooltip('关闭'));
    expect(log.rows, isEmpty);
  });
  for (final reduced in [false, true]) {
    testWidgets('竖滚到底不误触，复制跟随，减少动画 $reduced', (t) async {
      final log = await launch(t, count: 18, reduced: reduced);
      await t.drag(lines.at(4), const Offset(4, -600));
      await t.pumpAndSettle();
      expect(log.rows, hasLength(18));
      expect(lines.last.hitTestable(), findsOneWidget);
      await t.drag(lines.last, const Offset(100, 0));
      await t.pump();
      if (reduced) expect(t.getSize(extents.last).height, 54);
      await t.pumpAndSettle();
      expect(log.rows, hasLength(19));
      expect(
        t.getBottomLeft(lines.last).dy,
        lessThan(t.getTopLeft(find.text('结束训练')).dy),
      );
      expect(lines.last.hitTestable(), findsOneWidget);
      await t.drag(lines.last, const Offset(-85, 0));
      await t.pumpAndSettle();
      expect(log.rows, hasLength(18));
      expect(lines.last.hitTestable(), findsOneWidget);
    });
  }
  test('同刻中间组复制与重读；备注、目标、结束、事件唯一，跨日拒绝', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final log = TrainingLog(directory: dir);
    final now = DateTime(2026, 12, 21, 10), old = DateTime(2026, 12, 20);
    final rows = [
      TrainingSet(
        name,
        20,
        8,
        now,
        workout: 'w',
        eventId: 'a',
        targetSets: 4,
        note: '好',
        finished: now,
      ),
      TrainingSet(name, 10, 7, now, workout: 'w'),
      TrainingSet(name, 30, 4, old),
    ];
    await log.save(rows);
    expect(() => copyFloorSet(rows, rows.last, now), throwsStateError);
    final next = copyFloorSet(rows, rows[1], now);
    await log.saveCorrection(rows, next);
    await log.saveCorrection(next, copyFloorSet(next, next.first, now));
    final result = await log.read();
    expect(result.map((s) => s.kg), [20, 20, 10, 10, 30]);
    expect(result.first.note, '好');
    expect(result.first.targetSets, 4);
    expect(result.where((s) => s.note.isNotEmpty), hasLength(1));
    expect(result.where((s) => s.finished != null), hasLength(1));
    expect(result.where((s) => s.eventId != null), hasLength(1));
    expect(result.last.toJson(), rows.last.toJson());
  });
}
