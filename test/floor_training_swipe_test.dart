import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/bench_motion.dart';
import 'package:forty_five_lb/floor_rest_panel.dart';
import 'package:forty_five_lb/floor_training_session.dart';
import 'package:forty_five_lb/navigation_home.dart';
import 'package:forty_five_lb/quick_set_panel.dart';
import 'package:forty_five_lb/set_goal_picker.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout.dart';

import 'memory_training_stores.dart';

class _SlowLog extends MemoryLog {
  final gate = Completer<void>();
  @override
  Future<void> save(List<TrainingSet> sets) async {
    await gate.future;
    await super.save(sets);
  }
}

void main() {
  const bench = '平板杠铃卧推';
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> launch(
    WidgetTester t,
    MemoryLog log, {
    bool reduced = false,
  }) async {
    await t.binding.setSurfaceSize(const Size(360, 760));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        theme: reduced ? ThemeData.dark() : ThemeData.light(),
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(disableAnimations: reduced),
          child: child!,
        ),
        home: NavigationHome(
          figure: DemoFigure.male,
          onSaveFigure: (_) async {},
          log: log,
          gymStore: MemoryGym()
            ..options = const GymOptions(floorSelection: {TrainingFocus.chest}),
        ),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.text('Floor'));
  }

  Future<void> swipe(WidgetTester t, double dx, {double? x}) async {
    await t.dragFrom(Offset(x ?? (dx > 0 ? 65 : 290), 32), Offset(dx, 0));
    await t.pumpAndSettle();
  }

  testWidgets('演示点击全屏、横滑返回，关闭与系统返回保留草稿和播放器', (t) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('45lb/storage'),
      (_) async => null,
    );
    final log = MemoryLog();
    await launch(t, log);
    await tap(t, find.text(bench));
    await tap(t, find.byTooltip('增加重量'));
    await tap(t, find.byTooltip('增加次数'));
    final motion = find.byType(BenchMotion);
    final player = t.state(motion);
    final pause = find.byTooltip('暂停演示');
    final expand = find.byTooltip('全屏演示');
    expect(t.getRect(pause).overlaps(t.getRect(expand)), isFalse);
    await t.drag(motion, const Offset(52, 0));
    await t.pumpAndSettle();
    expect(t.state(motion), same(player));
    await tap(t, pause);
    expect(find.byType(CloseButton), findsNothing);
    for (final icon in [true, false]) {
      await tap(t, icon ? find.byTooltip('全屏演示') : motion);
      expect(find.byType(TrainingPage), findsNothing);
      expect(find.text('Floor'), findsNothing);
      expect(t.state(motion), same(player));
      expect(find.byTooltip('播放演示'), findsOneWidget);
      await t.drag(motion, const Offset(145, 40));
      await t.pumpAndSettle();
      expect(find.byType(CloseButton), findsOneWidget);
      if (icon) {
        await tap(t, find.byType(CloseButton));
      } else {
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
      }
      expect(t.state(motion), same(player));
      expect(find.byTooltip('播放演示'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('记下第 1 组 · 25 kg × 9 次')),
        findsOneWidget,
      );
    }
    await t.drag(motion, const Offset(145, 0));
    await t.pumpAndSettle();
    expect(find.byType(TrainingPage), findsNothing);
    expect(find.byType(CloseButton), findsNothing);
    expect(log.rows, isEmpty);
  });

  testWidgets('卧推未记组返回保留草稿，休息连续往返沿用截止时间，结束清空', (t) async {
    final log = MemoryLog();
    await launch(t, log);
    await swipe(t, -200);
    expect(find.byType(TrainingPage), findsNothing);
    await tap(t, find.text(bench));
    await tap(t, find.byTooltip('增加重量'));
    await tap(t, find.byTooltip('增加次数'));
    await t.pageBack();
    await t.pumpAndSettle();
    await swipe(t, 200);
    expect(find.byType(TrainingPage), findsNothing);
    await swipe(t, -48);
    await swipe(t, -200, x: 356);
    expect(find.byType(TrainingPage), findsNothing);
    final drag = await t.startGesture(const Offset(290, 32));
    await drag.moveBy(const Offset(-130, 0));
    await t.pump();
    expect(t.getTopLeft(find.byType(TrainingPage)).dx, closeTo(230, 1));
    expect(t.getTopLeft(find.byType(ListView).first).dx, closeTo(-130, 1));
    await drag.up();
    await t.pumpAndSettle();
    expect(log.rows, isEmpty);
    await tap(t, find.bySemanticsLabel(RegExp('记下第 1 组 · 25 kg × 9 次')));
    final end = t.widget<FloorRestPanel>(find.byType(FloorRestPanel)).clock.end;
    final back = await t.startGesture(const Offset(65, 32));
    await back.moveBy(const Offset(125, 0));
    await t.pump();
    expect(t.getTopLeft(find.byType(TrainingPage)).dx, closeTo(125, 1));
    expect(t.getTopLeft(find.byType(ListView).first).dx, closeTo(-235, 1));
    await back.cancel();
    await t.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await swipe(t, 200);
      expect(find.text('已练 1 组 · 1 个动作'), findsOneWidget);
      await swipe(t, -200);
      expect(
        t.widget<FloorRestPanel>(find.byType(FloorRestPanel)).clock.end,
        end,
      );
      expect(log.rows, hasLength(1));
    }
    await swipe(t, 200);
    await tap(t, find.text('已练 1 组 · 1 个动作'));
    await tap(t, find.widgetWithText(FilledButton, '结束训练'));
    await tap(t, find.text('完成'));
    await swipe(t, -200);
    expect(find.byType(TrainingPage), findsNothing);
    expect(log.rows.single.finished, isNotNull);
  });
  testWidgets('深色减少动画，目标、滚轮和弹层手势不翻页，系统返回可恢复', (t) async {
    await launch(t, MemoryLog(), reduced: true);
    await tap(t, find.text(bench));
    await swipe(t, -200);
    expect(find.byType(QuickSetPanel), findsOneWidget);
    await swipe(t, 200, x: 4);
    expect(find.byType(QuickSetPanel), findsOneWidget);
    await swipe(t, 42);
    for (final f in [
      find.byType(SetGoalPicker),
      find.byKey(const ValueKey('reps')),
    ]) {
      await t.drag(f, const Offset(135, 0));
      await t.pumpAndSettle();
      expect(find.byType(QuickSetPanel), findsOneWidget);
    }
    await tap(t, find.text('今日训练'));
    await swipe(t, 200);
    expect(find.byType(BottomSheet), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(QuickSetPanel), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await swipe(t, -200);
    expect(find.byType(QuickSetPanel), findsOneWidget);
  });
  testWidgets('写入时拦截返回和滑动，完成后可快速反向滑动', (t) async {
    final log = _SlowLog();
    await launch(t, log);
    await tap(t, find.text(bench));
    await t.tap(find.bySemanticsLabel(RegExp('记下第 1 组')));
    await t.pump();
    await t.binding.handlePopRoute();
    await t.dragFrom(const Offset(65, 32), const Offset(200, 0));
    await t.pump();
    expect(find.byType(QuickSetPanel), findsOneWidget);
    log.gate.complete();
    await t.pumpAndSettle();
    await t.dragFrom(const Offset(65, 32), const Offset(170, 0));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    final page = find.byType(TrainingPage);
    final settling = t.getTopLeft(page).dx;
    expect(settling, inExclusiveRange(170, 360));
    final reverse = await t.startGesture(const Offset(306, 32));
    await reverse.moveBy(const Offset(-42, 0));
    await t.pump();
    expect(t.getTopLeft(page).dx, closeTo(settling - 42, 1));
    await reverse.moveBy(const Offset(-245, 0));
    await reverse.up();
    await t.pumpAndSettle();
    expect(find.byType(QuickSetPanel), findsOneWidget);
    expect(log.rows, hasLength(1));
  });
  testWidgets('Home 返回原页，手选动作换动作后可从 Floor 恢复最新选择', (t) async {
    final log = MemoryLog()
      ..rows = [
        TrainingSet(bench, 20, 8, DateTime.now(), workout: 'visit'),
        TrainingSet(
          '卷腹',
          0,
          10,
          DateTime.now().subtract(const Duration(days: 1)),
        ),
      ];
    await launch(t, log);
    await tap(t, find.text('Home'));
    await tap(t, find.text('继续训练'));
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('继续训练'), findsOneWidget);
    await tap(t, find.text('Floor'));
    await tap(t, find.text('清空'));
    await t.tap(find.text('卷腹').hitTestable());
    await t.pumpAndSettle();
    expect(find.text('换动作'), findsNothing);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('常用动作'), findsOneWidget);
    expect(find.text('最近练过'), findsNothing);
    await swipe(t, -200);
    expect(t.widget<QuickSetPanel>(find.byType(QuickSetPanel)).name, '卷腹');
    expect(log.rows, hasLength(2));
  });
  testWidgets('无安排时下一个动作回到 Floor，保留筛选和本场记录', (t) async {
    final log = MemoryLog()
      ..rows = [
        TrainingSet(
          bench,
          20,
          8,
          DateTime.now(),
          workout: 'visit',
          targetSets: 1,
        ),
      ];
    await launch(t, log);
    await tap(t, find.text(bench));
    await tap(t, find.text('下一个动作'));
    expect(find.byType(TrainingPage), findsNothing);
    expect(find.textContaining('筛选结果 ·'), findsOneWidget);
    for (final label in ['添加动作', '训练记录', '最近练过', '全部动作', '＋ 自定义动作']) {
      expect(find.text(label), findsNothing);
    }
    await tap(t, find.text(bench));
    expect(find.bySemanticsLabel('本场已完成 1 组，目标 1 组'), findsOneWidget);
    expect(log.rows.single.workout, 'visit');
  });
  test('草稿过期或场次已结束时不恢复', () {
    final now = DateTime.now();
    final id = now.toUtc().toIso8601String();
    final draft = FloorTrainingSession(id, bench, 20, 8, false);
    expect(draft.valid([], now.add(const Duration(hours: 12))), isFalse);
    expect(
      draft.valid([
        TrainingSet(bench, 20, 8, now, workout: id, finished: now),
      ], now),
      isFalse,
    );
  });
}
