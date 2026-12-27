import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_progress_bar.dart';
import 'package:forty_five_lb/home_trend.dart';
import 'package:forty_five_lb/home_overview.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/muscle_map.dart';
import 'package:forty_five_lb/navigation_home.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_overview.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:forty_five_lb/workout_navigation.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

void main() {
  test('跨日场次只算一次，同日多场分开计，突破按历史最高和本场峰值比较', () {
    final now = DateTime(2026, 12, 14, 12);
    final rows = [
      TrainingSet('高位下拉', 30, 8, DateTime(2025)),
      TrainingSet('高位下拉', 25, 8, DateTime(2026, 12, 7)),
      TrainingSet('高位下拉', 30, 8, DateTime(2026, 12, 8), workout: 'a'),
      TrainingSet('高位下拉', 32, 8, DateTime(2026, 12, 8, 23), workout: 'b'),
      TrainingSet('高位下拉', 35, 8, DateTime(2026, 12, 9), workout: 'b'),
      TrainingSet('高位下拉', 28, 8, DateTime(2026, 12, 9, 1), workout: 'b'),
      TrainingSet('高位下拉', 40, 8, DateTime(2026, 12, 9, 13), workout: 'c'),
      TrainingSet('杠铃深蹲', 80, 8, DateTime(2026, 12, 9, 14), workout: 'c'),
      TrainingSet('杠铃深蹲', 90, 8, DateTime(2026, 12, 9, 15), workout: 'c'),
      TrainingSet('高位下拉', 50, 8, DateTime(2026, 12, 15), workout: 'd'),
    ].reversed.toList();
    final home = HomeOverview(rows, now, TrainingOverview(rows, now));
    expect(home.sessions, 3);
    expect(home.daysAgo, 5);
    expect(home.active, isNull);
    expect(home.records.map((r) => (r.previous, r.peak.kg)), [
      (35, 40),
      (30, 35),
    ]);
    expect(home.lastFocus, {TrainingFocus.back, TrainingFocus.legs});
  });

  Future<MemoryLog> launch(
    WidgetTester t,
    MemoryGym gym,
    List<TrainingSet> rows, {
    ThemeMode mode = ThemeMode.light,
  }) async {
    final log = MemoryLog()..rows = rows;
    await t.pumpWidget(
      TrainingApp(
        initialMode: mode,
        gymStore: gym,
        log: log,
        figureStore: MemoryFigureStore(DemoFigure.female),
      ),
    );
    await t.pumpAndSettle();
    return log;
  }

  Future<void> tap(WidgetTester t, String text) async {
    await t.ensureVisible(find.text(text));
    await t.pumpAndSettle();
    await t.tap(find.text(text));
    await t.pumpAndSettle();
  }

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final (width, height, top, bottom) in [
      (451.0, 905.0, 32.0, 24.0),
      (393.0, 852.0, 59.0, 34.0),
      (320.0, 640.0, 24.0, 16.0),
      (320.0, 568.0, 20.0, 16.0),
    ]) {
      testWidgets('Home 安全区和总览布局 $width × $height $mode', (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = Size(width, height);
        t.view.padding = FakeViewPadding(top: top, bottom: bottom);
        t.view.viewPadding = t.view.padding;
        addTearDown(t.view.reset);
        final now = DateTime.now();
        final start = now.subtract(const Duration(hours: 2));
        final empty = height == 568;
        await launch(t, MemoryGym(), [
          if (!empty)
            for (final i in [1, 2, 3])
              TrainingSet(
                '蝴蝶机夹胸',
                5,
                8,
                start.add(Duration(minutes: i)),
                workout: start.toIso8601String(),
                finished: start.add(
                  const Duration(hours: 1, minutes: 5, seconds: 37),
                ),
              ),
        ], mode: mode);
        final gear = t.getRect(find.byTooltip('个人中心'));
        expect(gear.size, const Size.square(46));
        expect(gear.top, greaterThanOrEqualTo(top));
        for (final item in [find.byType(HomeDate), find.text('My Gym')]) {
          expect(t.getCenter(item).dy, closeTo(gear.center.dy, .01));
        }
        expect(find.byType(BodyMap), findsNothing);
        expect(find.text('下次目标'), findsNothing);
        final button = t.getRect(find.widgetWithText(FilledButton, '开始训练'));
        expect(button.bottom, lessThanOrEqualTo(height - bottom - 60));
        expect(find.text('开始训练').hitTestable(), findsOneWidget);
        if (empty) {
          expect(find.text('从第一个动作开始'), findsOneWidget);
          expect(find.text('累计训练'), findsNothing);
        } else {
          expect(find.text('1 小时 5 分'), findsOneWidget);
          expect(find.text('120 kg'), findsWidgets);
          expect(find.text('1 天'), findsOneWidget);
          expect(find.byType(HomeTrend), findsNothing);
          await tap(t, '全部记录');
          expect(find.text('训练月历'), findsOneWidget);
          await t.pageBack();
          await t.pumpAndSettle();
          expect(find.text('开始训练').hitTestable(), findsOneWidget);
        }
      });
    }
  }

  for (final active in [false, true]) {
    testWidgets('常规屏${active ? "继续" : "开始"}训练紧邻底栏，保留日历和首组引导', (t) async {
      await t.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final now = DateTime.now();
      await launch(t, MemoryGym(), [
        if (active)
          TrainingSet(
            '高位下拉',
            25,
            9,
            now,
            workout: now.toUtc().toIso8601String(),
          ),
      ]);
      final action = active ? '继续训练' : '开始训练';
      expect(find.text(action).hitTestable(), findsOneWidget);
      final button = t.getRect(find.widgetWithText(FilledButton, action));
      final bar = t.getRect(find.byType(NavigationBar));
      expect(bar.top - button.bottom, inInclusiveRange(12, 28));
      expect(find.byType(BodyMap), findsNothing);
      final title = find.text(active ? '今日训练' : '从第一个动作开始');
      expect(
        t.getTopLeft(title).dy,
        greaterThan(t.getBottomLeft(find.text('今天')).dy),
      );
      expect(button.top, greaterThan(t.getBottomLeft(title).dy));
      expect(find.text('累计训练'), active ? findsOneWidget : findsNothing);
      expect(find.text('今天').hitTestable(), findsOneWidget);
    });
  }

  for (final active in [false, true]) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets(
        'Week 和 Progress 仅保留底栏，Floor 与 Home 入口独立 active=$active $mode',
        (t) async {
          await t.binding.setSurfaceSize(const Size(320, 660));
          addTearDown(() => t.binding.setSurfaceSize(null));
          t.platformDispatcher.textScaleFactorTestValue = 1.4;
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          final now = DateTime.now();
          final row = TrainingSet(
            '平板杠铃卧推',
            70,
            6,
            now,
            workout: now.toUtc().toIso8601String(),
          );
          final log = await launch(t, MemoryGym(), [
            if (active) row,
          ], mode: mode);
          for (final tab in ['Week', 'Progress', 'Week']) {
            await tap(t, tab);
            expect(find.text(tab == 'Week' ? '一周训练' : '训练进展'), findsOneWidget);
            expect(find.textContaining('继续 ·'), findsNothing);
            expect(find.bySemanticsLabel(RegExp('继续 ·')), findsNothing);
            expect(find.byIcon(Icons.play_circle_outline), findsNothing);
            expect(find.byType(FloorProgressBar), findsNothing);
            final bar = t
                .widget<Scaffold>(find.byType(Scaffold))
                .bottomNavigationBar!;
            expect(
              t.getRect(find.byWidget(bar)),
              t.getRect(find.byType(WorkoutNavigation)),
            );
            final list = find.byType(ListView).first;
            await t.drag(list, const Offset(0, -1200));
            await t.pumpAndSettle();
            expect(
              t.getBottomLeft(list).dy,
              closeTo(t.getTopLeft(find.byWidget(bar)).dy, .1),
            );
            await t.drag(list, const Offset(0, 1200));
            await t.pumpAndSettle();
            expect(t.takeException(), isNull);
          }
          await tap(t, 'Floor');
          expect(
            find.byType(FloorProgressBar),
            active ? findsOneWidget : findsNothing,
          );
          if (active) {
            await tap(t, '已练 1 组 · 1 个动作');
            expect(find.byType(FloorEditor), findsOneWidget);
            await t.tap(find.byTooltip('关闭'));
            await t.pumpAndSettle();
          }
          await tap(t, 'Home');
          if (active) {
            await tap(t, '继续训练');
            expect(find.text(row.exercise), findsOneWidget);
            expect(
              find.bySemanticsLabel(RegExp('记下第 2 组 · 70 kg × 6 次')),
              findsOneWidget,
            );
            expect(log.rows, [row]);
          } else {
            expect(find.text('开始训练'), findsOneWidget);
            expect(log.rows, isEmpty);
          }
        },
      );
    }
  }

  testWidgets('小屏大字可滚动到继续训练，底栏保持可用', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 480));
    addTearDown(() => t.binding.setSurfaceSize(null));
    t.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final now = DateTime.now();
    await launch(t, MemoryGym(), [
      TrainingSet('平板杠铃卧推', 25, 9, now, workout: now.toUtc().toIso8601String()),
    ]);
    final action = find.text('继续训练');
    expect(action.hitTestable(), findsNothing);
    await t.ensureVisible(action);
    await t.pumpAndSettle();
    expect(action.hitTestable(), findsOneWidget);
    expect(find.text('Progress').hitTestable(), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('窄屏四个入口单行显示，首次没有默认部位或推荐，手动选动作可返回 Home', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final gym = MemoryGym();
    await launch(t, gym, []);
    expect(
      t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      3,
    );
    for (final name in ['Floor', 'Week', 'Progress', 'Home']) {
      expect(t.getSize(find.text(name)).height, lessThan(18));
    }
    final title = t.widget<Text>(find.text('My Gym')).style!;
    expect(title.fontFamily, 'Manrope');
    expect(title.fontWeight, FontWeight.w200);
    final labels = t
        .widget<NavigationBar>(find.byType(NavigationBar))
        .labelTextStyle!;
    for (final states in [
      <WidgetState>{},
      {WidgetState.selected},
    ]) {
      final label = labels.resolve(states)!;
      expect(label.fontFamily, 'Manrope');
      expect(label.fontWeight, FontWeight.w700);
    }
    expect(find.text('从第一个动作开始'), findsOneWidget);
    expect(find.text('累计训练'), findsNothing);
    expect(find.text('从第一组开始'), findsNothing);
    expect(find.textContaining('天有记录'), findsNothing);
    expect(find.text('最近突破'), findsNothing);
    expect(find.text('下一个目标'), findsNothing);
    expect(find.text('下次练同一动作时，试试刷新重量纪录。'), findsNothing);
    expect(find.text('近 7 天暂无已完成的负重训练。'), findsNothing);
    expect(find.text('开始训练').hitTestable(), findsOneWidget);
    await tap(t, '开始训练');
    expect(
      t
          .widget<FilledButton>(find.widgetWithText(FilledButton, '应用选择'))
          .onPressed,
      isNull,
    );
    expect(find.textContaining('沿用上次'), findsNothing);
    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    await tap(t, 'Floor');
    expect(find.text('常用动作'), findsOneWidget);
    expect(find.textContaining('其他可练动作'), findsOneWidget);
    expect(find.text('添加动作'), findsNothing);
    expect(find.text('全部动作'), findsNothing);
    await t.tap(find.text('胸部'));
    await t.pumpAndSettle();
    await t.tap(find.text('平板杠铃卧推').hitTestable());
    await t.pumpAndSettle();
    expect(find.text('看指导'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, '清空');
    await tap(t, 'Home');
    expect(find.text('开始训练'), findsOneWidget);
    expect(gym.options.floorSelection, isEmpty);
  });

  testWidgets('首次开始、首组、继续加组和返回 Home 即时刷新', (t) async {
    final log = await launch(
      t,
      MemoryGym()..options = const GymOptions(rest: 0),
      [],
    );
    await tap(t, '开始训练');
    await tap(t, '胸部');
    await tap(t, '应用选择（1）');
    await tap(t, '平板杠铃卧推');
    for (final i in [1, 2]) {
      await t.tap(find.bySemanticsLabel(RegExp('记下第 $i 组')));
      await t.pumpAndSettle();
      await tap(t, 'Home');
      expect(log.rows, hasLength(i));
      expect(find.text('今日训练'), findsOneWidget);
      expect(find.textContaining('已完成 $i 组'), findsOneWidget);
      expect(find.text('1 天'), findsOneWidget);
      expect(find.text('${20 * 8 * i} kg'), findsOneWidget);
      expect(find.byType(HomeTrend), findsNothing);
      if (i == 1) await tap(t, '进行中');
    }
  });

  testWidgets('已有待练安排从首页开始后仍能打开，不计入累计', (t) async {
    final log = await launch(t, MemoryGym(), []);
    final now = DateTime.now();
    await log.todayPlan.save(trainingDay(now), {'平板哑铃卧推'});
    await tap(t, '开始训练');
    await tap(t, '胸部');
    await tap(t, '应用选择（1）');
    await tap(t, '平板杠铃卧推');
    await tap(t, '今日训练');
    expect(find.bySemanticsLabel(RegExp('平板哑铃卧推，今日已练 0 组')), findsOneWidget);
    expect(log.rows, isEmpty);
    expect((await log.todayPlan.layout(now)).names, {'平板哑铃卧推'});
  });

  testWidgets('训练中每组更新七天、环比和累计，返回后仍保留本场', (t) async {
    final now = DateTime.now();
    final log = await launch(
      t,
      MemoryGym()..options = const GymOptions(rest: 0),
      [
        TrainingSet('平板杠铃卧推', 20, 8, now, workout: now.toIso8601String()),
        TrainingSet('平板杠铃卧推', 20, 8, now.subtract(const Duration(days: 8))),
      ],
    );
    expect(find.text('较前 7 天持平'), findsOneWidget);
    await tap(t, '继续训练');
    await t.tap(find.bySemanticsLabel(RegExp('记下第 2 组')));
    await t.pumpAndSettle();
    await tap(t, 'Home');
    expect(log.rows, hasLength(3));
    expect(find.text('320 kg'), findsOneWidget);
    expect(find.text('480 kg'), findsOneWidget);
    expect(find.text('较前 7 天 ↑ 100.0%'), findsOneWidget);
    expect(find.text('继续训练'), findsOneWidget);
  });

  testWidgets('历史主练部位可选，取消不保存，确认后进入 Floor', (t) async {
    final gym = MemoryGym();
    await launch(t, gym, [TrainingSet('高位下拉', 20, 8, DateTime.now())]);
    await tap(t, '开始训练');
    await tap(t, '沿用上次 · 背');
    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    expect(gym.options.floorSelection, isEmpty);
    await tap(t, '开始训练');
    await tap(t, '沿用上次 · 背');
    await tap(t, '应用选择（1）');
    expect(gym.options.floorSelection, {TrainingFocus.back});
    expect(find.text('今日训练'), findsOneWidget);
    expect(find.textContaining('筛选结果'), findsOneWidget);
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('当天腿部计划不强制筛选，手动选择保持为空 $mode', (t) async {
      await t.binding.setSurfaceSize(const Size(320, 740));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final day = DateTime.now().weekday;
      final gym = MemoryGym()
        ..options = GymOptions(
          days: {day},
          dayFocus: {day: TrainingFocus.legs},
        );
      await launch(t, gym, [], mode: mode);
      await tap(t, 'Floor');
      expect(gym.options.focusOn(day), TrainingFocus.legs);
      expect(find.text('清空'), findsNothing);
      expect(find.text('常用动作'), findsOneWidget);
      expect(
        t.getCenter(find.text('腿部')).dy,
        closeTo(t.getCenter(find.text('胸部')).dy, 1),
      );
      expect(gym.options.floorSelection, isEmpty);
    });
  }

  testWidgets('磅制重量、趋势及继续训练均来自记录，速记和首页可切换各页', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 667));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.runAsync(() async {
      final loader = FontLoader('Barlow')
        ..addFont(rootBundle.load('assets/fonts/barlow/Barlow-ExtraBold.ttf'));
      await loader.load();
    });
    final gym = MemoryGym()..options = const GymOptions(pounds: true);
    final now = DateTime.now();
    await launch(t, gym, [
      TrainingSet('高位下拉', 25, 9, now, workout: now.toUtc().toIso8601String()),
      TrainingSet('高位下拉', 20, 8, now.subtract(const Duration(days: 10))),
    ]);
    expect(find.text('较前 7 天 ↑ 40.6%'), findsOneWidget);
    expect(find.textContaining('上次 ·'), findsNothing);
    expect(find.textContaining('天前'), findsNothing);
    expect(find.text('496 lb'), findsOneWidget);
    expect(find.text('最近突破'), findsNothing);
    expect(find.text('近 7 天 · 1 次'), findsNothing);
    expect(find.text('下一个目标'), findsNothing);
    expect(find.text('训练中，结束后更新目标。'), findsNothing);
    expect(find.byType(HomeTrend), findsOneWidget);
    expect(find.text('848.8 lb'), findsOneWidget);
    expect(find.textContaining('继续 ·'), findsNothing);
    await tap(t, '继续训练');
    expect(
      find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 55.1 lb × 9 次')),
      findsOneWidget,
    );
    final weight = find.text('55.1');
    final style = t.widget<Text>(weight).style!;
    expect(style.fontFamily, 'Barlow');
    expect(style.fontWeight, FontWeight.w800);
    final button = find
        .ancestor(of: weight, matching: find.byType(TextButton))
        .first;
    expect(
      t.getTopLeft(weight).dx,
      greaterThanOrEqualTo(t.getTopLeft(button).dx),
    );
    expect(
      t.getBottomRight(weight).dx,
      lessThanOrEqualTo(t.getBottomRight(button).dx),
    );
    await t.binding.setSurfaceSize(null);
    await t.pumpAndSettle();
    await tap(t, 'Home');
    await tap(t, '近 6 周');
    expect(find.text('352.7 lb'), findsOneWidget);
    await tap(t, '查看一周训练');
    expect(find.text('一周训练'), findsOneWidget);
    await tap(t, 'Home');
    await tap(t, 'Progress');
    expect(find.text('训练进展'), findsOneWidget);
    await tap(t, 'Home');
    await tap(t, '继续训练');
    expect(find.byTooltip('个人中心'), findsNothing);
    await tap(t, 'Home');
    await t.tap(find.byTooltip('个人中心'));
    await t.pumpAndSettle();
    expect(find.text('我的健身房'), findsOneWidget);
  });

  testWidgets('首页月日连写与星期同排，跨月整读且不重复日历按钮', (t) async {
    for (final (day, weekday) in [
      (DateTime(2026, 12, 15), '周二'),
      (DateTime(2026, 12, 31), '周四'),
      (DateTime(2027, 1, 1), '周五'),
    ]) {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Center(child: HomeDate(day))),
        ),
      );
      final date = find.text('${day.month}月${day.day}日');
      final week = find.text(weekday);
      expect(t.getCenter(date).dy, closeTo(t.getCenter(week).dy, .01));
      expect(t.getTopRight(date).dx, lessThan(t.getTopLeft(week).dx));
      final monthStyle = t.widget<Text>(date).style!;
      final weekStyle = t.widget<Text>(week).style!;
      expect(monthStyle.fontSize, 15);
      expect(monthStyle.fontWeight, FontWeight.w400);
      expect(weekStyle.fontSize, monthStyle.fontSize);
      expect(weekStyle.fontWeight, FontWeight.w400);
      expect(weekStyle.fontFamily, monthStyle.fontFamily);
      expect(
        find.bySemanticsLabel('${day.month} 月 ${day.day} 日，$weekday'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(weekday), findsNothing);
      expect(find.text('${day.day}'), findsNothing);
    }
  });

  testWidgets('320 宽大字号首页品牌单行，设置齿轮与日期对齐', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 667));
    addTearDown(() => t.binding.setSurfaceSize(null));
    t.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final now = DateTime.now();
    await launch(t, MemoryGym(), [
      TrainingSet('高位下拉', 45, 8, now.subtract(const Duration(days: 2))),
      TrainingSet('平板杠铃卧推', 45, 8, now.subtract(const Duration(days: 2))),
      TrainingSet('高位下拉', 40, 8, now.subtract(const Duration(days: 9))),
    ]);
    final text = find.text('My Gym');
    expect(
      find.ancestor(of: text, matching: find.byType(FittedBox)),
      findsWidgets,
    );
    final date = find.byType(HomeDate);
    expect(t.getSize(date).height, lessThanOrEqualTo(42));
    expect(find.text('${now.day}'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        '${now.month} 月 ${now.day} 日，周${"一二三四五六日"[now.weekday - 1]}',
      ),
      findsOneWidget,
    );
    final heading = find
        .ancestor(of: text, matching: find.byType(FittedBox))
        .first;
    final titleBox = t.getRect(heading);
    final dateBox = t.getRect(date);
    expect(
      dateBox.top >= titleBox.bottom || dateBox.left >= titleBox.right + 8,
      isTrue,
    );
    expect(dateBox.height, greaterThan(20));
    expect(t.getSize(text).height, lessThan(70));
    expect(find.textContaining('上次'), findsNothing);
    expect(find.textContaining('天前'), findsNothing);
    expect(find.textContaining('二头'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('截止的 7 天，320 kg')), findsOneWidget);
    final gear = find.byTooltip('个人中心');
    expect(find.byIcon(Icons.person_outline_rounded), findsNothing);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
    expect(t.getSize(gear), const Size.square(46));
    expect(t.getCenter(gear).dy, closeTo(t.getCenter(date).dy, .01));
    expect(t.getTopLeft(gear).dx, greaterThanOrEqualTo(t.getTopRight(date).dx));
    await t.tap(find.byTooltip('个人中心'));
    await t.pumpAndSettle();
    expect(find.text('个人中心'), findsOneWidget);
    expect(find.text('我的健身房'), findsOneWidget);
  });
}
