import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/home_metrics.dart';
import 'package:forty_five_lb/next_exercise.dart';
import 'package:forty_five_lb/rest_notification.dart';
import 'package:forty_five_lb/session_report.dart';
import 'package:forty_five_lb/system_workout.dart';
import 'package:forty_five_lb/today_training_plan.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_overview.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/week_view.dart';
import 'package:forty_five_lb/week/day.dart';
import 'package:forty_five_lb/week/report.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:forty_five_lb/workout_duration.dart';

import 'memory_training_stores.dart';
import 'floor_e_motion_test.dart' show deleteLatestSetAndClose;

class _Plan extends TodayTrainingPlan {
  Set<String> hidden = {};
  _Plan(this.names);
  Set<String> names;
  List<String> savedOrder = [];
  @override
  Future<TodayArrangement> layout(DateTime day) async =>
      TodayArrangement({...names}, savedOrder, hidden);
  @override
  Future<void> save(
    DateTime day,
    Set<String> next, {
    List<String> order = const [],
    Set<String> removed = const {},
  }) async {
    hidden = removed;
    names = {...next};
    savedOrder = order;
  }
}

void main() {
  final now = DateTime.now();
  const a = '引体向上', b = '卷腹', c = '高位下拉', machine = 'ChestPress-A3';
  const custom = GymOptions(custom: {machine: CustomMachine('胸部', 15, '')});
  TrainingSet row(
    String name, {
    String visit = 'v',
    int goal = 2,
    bool done = false,
  }) => TrainingSet(
    name,
    10,
    8,
    now,
    workout: visit,
    targetSets: goal,
    finished: done ? now : null,
  );
  Future<void> open(
    WidgetTester t,
    MemoryLog log,
    _Plan plan, {
    String name = a,
    GymOptions options = const GymOptions(),
  }) async {
    await t.pumpWidget(
      MaterialApp(
        home: TrainingPage(
          key: ValueKey(name),
          log: log,
          plan: plan,
          options: options,
          figure: DemoFigure.male,
          initialExercise: name,
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String text) async {
    final f =
        (text.startsWith('记下 ')
                ? find.bySemanticsLabel(
                    RegExp('记下第 [0-9]+ 组 · ${text.substring(3)}'),
                  )
                : find.text(text))
            .last;
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('上下拖动待练和已练卡片，重开后按顺序推进并保留成绩单顺序', (t) async {
    final log = MemoryLog()..rows = [row(b), row(a), row(a)];
    final plan = _Plan({a, b, c});
    await open(t, log, plan);
    await tap(t, '今日训练');
    expect(find.byTooltip('调整顺序'), findsNothing);
    Future<void> drag(String name, double dy) async {
      await t.timedDrag(
        find.text(name).last,
        Offset(0, dy),
        const Duration(milliseconds: 500),
      );
      await t.pumpAndSettle();
    }

    await drag(c, -96);
    expect(plan.savedOrder, [a, c, b]);
    await drag(a, 180);
    expect(plan.savedOrder, [c, b, a]);
    expect(plan.names.toList(), [a, b, c]);
    expect(find.byKey(const ValueKey('当前动作-$a')), findsOneWidget);
    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    await tap(t, '今日训练');
    double y(String name) => t.getTopLeft(find.byKey(ValueKey(name)).last).dy;
    expect(y(c), lessThan(y(b)));
    expect(y(b), lessThan(y(a)));
    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    await tap(t, '下一个动作');
    expect(find.text(c), findsOneWidget);
    await tap(t, '今日训练');
    await tap(t, '结束训练');
    final saved = log.rows
        .map((s) => TrainingSet.fromJson(s.toJson()))
        .toList();
    expect(saved.map((s) => s.exercise), [b, a, a]);
    expect(saved.map((s) => s.time), everyElement(now));
    expect(saved.first.finished, isNotNull);
    expect(displayExercises(saved).toList(), [b, a]);
    expect(
      LiftReport.build(
        saved.reversed.toList(),
        saved,
        const GymOptions(),
        single: true,
      ).map((r) => r.name),
      [b, a],
    );
    expect(loadVolume(saved), 240);
    expect(
      t.getTopLeft(find.text(b)).dy,
      lessThan(t.getTopLeft(find.text(a)).dy),
    );
    final history = ReportHistory(
      saved,
      now,
      const GymOptions(),
      DemoFigure.male,
    );
    showTrainingDay(t.element(find.text(b)), history.today, history);
    await t.pumpAndSettle();
    expect(
      t.getTopLeft(find.text(b).last).dy,
      lessThan(t.getTopLeft(find.text(a).last).dy),
    );
    expect(find.text('完整成绩单  ›'), findsOneWidget);
  });

  testWidgets('按选择顺序跳过已完成项，继续同场组号，与通知一致；全部完成有兜底', (t) async {
    final log = MemoryLog()..rows = [row(a), row(a), row(b, goal: 1), row(c)];
    final plan = _Plan({a, b, c});
    await open(t, log, plan);
    expect(restHint(log.rows, 'v', a, {}, plan.names, now), '接下来 · 高位下拉 · 第2组');
    await tap(t, '下一个动作');
    expect(find.text(c), findsOneWidget);
    expect(find.bySemanticsLabel('本场已完成 1 组，目标 2 组'), findsOneWidget);
    await tap(t, '记下 10 kg × 8 次');
    expect(log.rows.first.workout, 'v');
    expect(nextExercise(log.rows, 'v', c, {}, plan.names), isNull);
    await tap(t, '下一个动作');
    expect(find.textContaining('本场安排已完成'), findsOneWidget);
  });

  testWidgets('两场分别3/2和1/2，全日四组，本场删除末组后保留上场的加练', (t) async {
    final log = MemoryLog()
      ..rows = [
        row(a),
        for (int i = 0; i < 3; i++) row(a, visit: 'prior', done: true),
      ];
    await open(t, log, _Plan({a}));
    await tap(t, '今日训练');
    expect(find.textContaining('本场 1/2 组'), findsOneWidget);
    final hour = now.hour.toString().padLeft(2, '0');
    final minute = now.minute.toString().padLeft(2, '0');
    final prior = find.descendant(
      of: find.byKey(const ValueKey('prior')),
      matching: find.text('$hour:$minute · 2 组完成 · 加练 1 组'),
    );
    expect(prior, findsOneWidget);
    expect(find.textContaining('加练 2 组'), findsNothing);
    expect(find.text('1 个动作', findRichText: true), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && w.textSpan?.toPlainText() == '4 组',
      ),
      findsOneWidget,
    );
    await t.tap(find.byTooltip('训练$a'));
    await t.pumpAndSettle();
    await tap(t, '记下 自重 × 8 次');
    expect(log.rows.first.kg, 0);
    expect(log.rows.last.kg, 10);
    await t.tap(find.text('今日训练'));
    await t.pumpAndSettle();
    await deleteLatestSetAndClose(t);
    await tap(t, '今日训练');
    expect(find.text('本场 1/2 组'), findsOneWidget);
    expect(prior, findsOneWidget);
    expect(find.byTooltip('删除引体向上第4组'), findsOneWidget);
    expect(restHint(log.rows, 'v', a, {}, [a], now), '接下来 · 引体向上 · 第2组');
  });

  testWidgets('首组不索要通知权限，主动开启后拒绝仍能记下一组', (t) async {
    final log = MemoryLog();
    final messenger = t.binding.defaultBinaryMessenger;
    final calls = <String>[];
    RestNotification.debugEnabled = true;
    addTearDown(() {
      RestNotification.debugEnabled = null;
      messenger.setMockMethodCallHandler(workoutChannel, null);
    });
    messenger.setMockMethodCallHandler(workoutChannel, (call) async {
      calls.add(call.method);
      if (call.method == 'permission') {
        throw PlatformException(code: 'permission');
      }
      return call.method == 'restOffer';
    });
    await open(t, log, _Plan({}));
    await tap(t, '记下 自重 × 8 次');
    expect(log.rows, hasLength(1));
    expect(calls, ['restOffer']);
    await tap(t, '开启');
    expect(calls, ['restOffer', 'hideRestOffer', 'permission']);
    await tap(t, '记下 自重 × 8 次');
    expect(log.rows, hasLength(2));
    expect(find.text('开启'), findsNothing);
  });

  testWidgets('哑铃按单只显示，旧记录和容量按原值，不做双倍换算', (t) async {
    final log = MemoryLog()..rows = [row('哑铃弯举')];
    await open(
      t,
      log,
      _Plan({}),
      name: '哑铃弯举',
      options: const GymOptions(pounds: true),
    );
    expect(find.textContaining('单只重量'), findsOneWidget);
    await tap(t, '记下 22 lb × 8 次');
    expect(log.rows.first.kg, 10);
    expect(loadVolume(log.rows), 160);
  });

  testWidgets('计划休息日实际做七组，周视图明确已练', (t) async {
    final rows = List.generate(7, (_) => row(a));
    const options = GymOptions(days: {});
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              WeekView(
                rows: rows,
                data: TrainingOverview(rows, now, options),
                figure: DemoFigure.male,
                options: options,
                onTrainMuscle: (_) {},
              ),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('，训练日')), findsOneWidget);
    expect(find.bySemanticsLabel('7 组 · 1 个训练日'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'年 .* 月 .* 日$')), findsNWidgets(6));
  });

  test('4分钟加不足1分钟按秒合计，排除间隔，首页、日卡、成绩单相同', () {
    final day = DateTime(2026, 12, 15);
    TrainingSet visit(int hour, int seconds) {
      final start = day.add(Duration(hours: hour));
      return TrainingSet(
        a,
        10,
        8,
        start,
        workout: start.toUtc().toIso8601String(),
        finished: start.add(Duration(seconds: seconds)),
      );
    }

    final rows = [visit(16, 37), visit(10, 240)];
    final visits = Workout.group(rows);
    final end = day.add(const Duration(hours: 18));
    expect(WorkoutDuration([visits.first]).text, '37s');
    expect(WorkoutDuration(visits).text, '4m 37s');
    expect(HomeMetrics(visits, day, end).timeText, '4m 37s');
    expect(TodayTraining(rows, end).metrics.timeText, '4m 37s');
  });

  testWidgets('自建器械可直接训练和在今日安排中搜索，主练部位与起始重量保持一致', (t) async {
    final log = MemoryLog();
    final plan = _Plan({});
    expect(
      custom
          .choices([machine, ' chestpress-a3 '])
          .where((e) => e.name == machine),
      hasLength(1),
    );
    expect(custom.machineName(' ChestPress-a3 '), machine);
    await open(t, log, plan, name: machine, options: custom);
    expect(
      find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 15 kg × 8 次')),
      findsOneWidget,
    );
    expect(find.textContaining('胸部 · 自定义'), findsNothing);
    await open(t, log, plan, name: '平板杠铃卧推', options: custom);
    await tap(t, '今日训练');
    await tap(t, '动作');
    await t.enterText(find.byType(TextField), 'chestpress');
    await t.pumpAndSettle();
    expect(find.text('胸部 · 自定义'), findsOneWidget);
    expect(find.text(machine, findRichText: true), findsOneWidget);
    await t.tap(find.text(machine, findRichText: true));
    await t.pumpAndSettle();
    await tap(t, '保存安排');
    expect(plan.names, contains(machine));
    await tap(t, machine);
    expect(
      find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 15 kg × 8 次')),
      findsOneWidget,
    );
    expect(log.rows, isEmpty);
  });
}
