import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/navigation_home.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/week/history_day.dart';
import 'package:material_ui/material_ui.dart';

import '../memory_training_stores.dart';

class _FailingLog extends MemoryLog {
  bool fail = true;
  @override
  Future<void> save(List<TrainingSet> sets) async {
    if (fail) throw const FileSystemException('fixture');
    await super.save(sets);
  }
}

void main() {
  const bench = '平板杠铃卧推';
  final now = DateTime(2026, 12, 24, 15);
  final morning = DateTime(2026, 12, 22, 7);
  List<TrainingSet> seed() => [
    TrainingSet(bench, 999, 1, DateTime(2026, 12, 25)),
    TrainingSet(bench, 60, 10, DateTime(2026, 12, 22, 19), workout: 'pm'),
    TrainingSet(
      bench,
      40,
      10,
      morning,
      workout: 'am',
      exerciseRank: 0,
      finished: morning.add(const Duration(minutes: 30)),
      note: 'test',
    ),
    TrainingSet(bench, 40, 10, morning, workout: 'am', exerciseRank: 0),
    TrainingSet('杠铃深蹲', 20, 10, DateTime(2026, 12, 21, 10)),
    TrainingSet(bench, 50, 10, DateTime(2026, 12, 15, 8)),
  ];
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> mount(WidgetTester t, MemoryLog log, {DateTime? at}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 568);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: GymDesign.theme(),
        home: NavigationHome(
          figure: DemoFigure.male,
          onSaveFigure: (_) async {},
          currentTime: () => at ?? now,
          log: log,
          gymStore: MemoryGym(),
        ),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.text('Week'));
  }

  Finder rich(String text) => find.text(text, findRichText: true);
  Future<void> swipe(WidgetTester t, Finder f, Offset offset) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.drag(f, offset);
    await t.pumpAndSettle();
  }

  testWidgets('跨年周一仅计当日，时间区分同名卡片，改早场不影响晚场', (t) async {
    final log = MemoryLog();
    for (final (day, hour, reps) in [
      (23, 8, [7, 6, 6]),
      (28, 7, [8, 8, 8]),
      (28, 19, [9, 8, 8]),
    ]) {
      final start = DateTime(2026, 12, day, hour);
      for (final (i, count) in reps.indexed) {
        log.rows.insert(
          0,
          TrainingSet(
            bench,
            20,
            count,
            start.add(Duration(minutes: i + 1)),
            workout: start.toIso8601String(),
          ),
        );
      }
    }
    await mount(t, log, at: DateTime(2026, 12, 28, 22));
    expect(find.text('12/28   –   1/3'), findsOneWidget);
    expect(find.text('12/28'), findsOneWidget);
    expect(find.text('12/21'), findsOneWidget);
    expect(find.text('980'), findsOneWidget);
    await tap(t, find.text('28'));
    expect(find.text('19:00'), findsOneWidget);
    await tap(t, find.text('07:00'));
    await tap(t, find.byTooltip('增加次数').first);
    expect(rich('1,000 kg'), findsOneWidget);
    expect(log.rows.where((s) => s.time.hour == 19).map((s) => s.reps), [
      8,
      8,
      9,
    ]);
    await tap(t, find.text('关闭'));
    expect(find.text('1,000'), findsOneWidget);
  });

  testWidgets('跨午夜两日均显示本场组数，当日只含本地日期内的组', (t) async {
    final start = DateTime(2026, 12, 26, 23, 59, 49);
    final log = MemoryLog()
      ..rows = [
        for (final seconds in [12, 0])
          TrainingSet(
            bench,
            30,
            7,
            start.add(Duration(seconds: seconds)),
            workout: start.toIso8601String(),
          ),
      ];
    await mount(t, log, at: DateTime(2026, 12, 27, 12));
    expect(find.text('420'), findsOneWidget);
    for (final day in ['26', '27']) {
      await tap(t, find.text(day));
      expect(rich('当日 210 kg'), findsOneWidget);
      expect(find.text('12/26 → 12/27 · 本场 2 组'), findsOneWidget);
      expect(find.textContaining('23:59'), findsNothing);
      await tap(t, find.text(bench));
      expect(find.byTooltip('增加次数'), findsOneWidget);
      await tap(t, find.text('关闭'));
    }
  });

  testWidgets('日期与按天看每次进入都收起，同名动作和单组动作独立展开', (t) async {
    await mount(t, MemoryLog()..rows = seed());
    for (final daily in [false, true]) {
      if (daily) await tap(t, find.text('按天看 ›'));
      for (var i = 0; i < 2; i++) {
        await tap(t, find.text(daily ? '12/22 周二' : '22'));
        expect(rich('1,400 kg'), findsOneWidget);
        expect(find.text(bench), findsNWidgets(2));
        expect(find.byIcon(Icons.keyboard_arrow_down), findsNWidgets(2));
        expect(find.byTooltip('增加重量'), findsNothing);
        await tap(t, find.text(bench).last);
        expect(rich('60 kg'), findsOneWidget);
        expect(rich('40 kg'), findsNothing);
        await tap(t, find.text(bench).first);
        expect(find.byIcon(Icons.keyboard_arrow_up), findsNWidgets(2));
        await tap(t, find.text(bench).last);
        expect(rich('60 kg'), findsNothing);
        expect(rich('40 kg'), findsNWidgets(2));
        await tap(t, find.text('‹ 返回'));
      }
      if (daily) await tap(t, find.text('关闭'));
    }
  });

  testWidgets('同日同名动作独立修改、重读、删除并逐层刷新统计', (t) async {
    final log = MemoryLog()..rows = seed();
    await mount(t, log);
    expect(find.text('1,600'), findsOneWidget);
    expect(find.text('较上周同期 +220.0%'), findsOneWidget);
    await tap(t, find.text('22'));
    expect(find.byTooltip('增加重量'), findsNothing);
    await tap(t, find.text(bench).first);
    expect(find.text(bench), findsNWidgets(2));
    expect(rich('2 场'), findsOneWidget);
    expect(rich('1,400 kg'), findsOneWidget);
    expect(rich('60 kg'), findsNothing);
    await tap(t, find.text(bench).last);
    await swipe(t, rich('40 kg').first, const Offset(-30, 0));
    await swipe(t, find.text(bench).first, const Offset(-16, -100));
    expect(log.rows.length, 6);
    await tap(t, find.byTooltip('增加重量').first);
    expect(log.rows[3].kg, 45);
    expect(log.rows[2].kg, 40);
    await tap(t, find.byTooltip('减少次数').first);
    expect(log.rows[3].reps, 9);
    await tap(t, rich('60 kg'));
    await t.enterText(find.byType(TextField), '60.25');
    await tap(t, find.text('保存'));
    expect(log.rows[1].kg, 60.25);
    expect(rich('1,407.5 kg'), findsOneWidget);
    await tap(t, rich('10 次').last);
    await t.enterText(find.byType(TextField), '0');
    await tap(t, find.text('保存'));
    expect(find.textContaining('请输入'), findsOneWidget);
    await t.enterText(find.byType(TextField), '9');
    await tap(t, find.text('保存'));
    expect(rich('1,347.25 kg'), findsOneWidget);
    await tap(t, rich('9 次').last);
    await t.enterText(find.byType(TextField), '8');
    await tap(t, find.text('保存'));
    expect(log.rows[1].reps, 8);
    await tap(t, find.text('‹ 返回'));
    expect(find.text('1,487'), findsOneWidget);
    expect(find.text('较上周同期 +197.4%'), findsOneWidget);
    final dir = Directory.systemTemp.createTempSync('week-v4-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final saved = await t.runAsync(() async {
      await TrainingLog(directory: dir).save(log.rows);
      return TrainingLog(directory: dir).read();
    });
    expect(saved!.map((r) => r.toJson()), log.rows.map((r) => r.toJson()));
    await t.pumpWidget(const SizedBox.shrink());
    log.rows = saved;
    await mount(t, log);
    await tap(t, find.text('按天看 ›'));
    await tap(t, find.text('12/22 周二'));
    expect(find.byTooltip('增加重量'), findsNothing);
    await tap(t, find.text(bench).first);
    await tap(t, find.text(bench).last);
    await swipe(t, rich('40 kg'), const Offset(-130, 0));
    expect(log.rows[2].kg, 45);
    expect(log.rows[2].note, 'test');
    expect(rich('45 kg'), findsOneWidget);
    expect(log.rows[2].finished, isNotNull);
    expect(log.rows[2].exerciseRank, 0);
    await swipe(t, find.text(bench).first, const Offset(-140, 0));
    expect(log.rows[1].workout, 'pm');
    expect(rich('482 kg'), findsOneWidget);
    await swipe(t, rich('60.25 kg'), const Offset(-150, 0));
    expect(find.text('休息日'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    await tap(t, find.text('‹ 返回'));
    expect(find.text('按天看容量'), findsOneWidget);
    expect(find.text('200 kg'), findsNWidgets(2));
    await tap(t, find.text('关闭'));
    expect(find.text('较上周同期 -60.0%'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('腿 1 组')), findsOneWidget);
    expect(find.text('2 天'), findsOneWidget);
    expect(log.rows.first.kg, 999);
    await tap(t, find.text('21'));
    await tap(t, find.text('杠铃深蹲').first);
    await tap(t, find.byTooltip('增加次数'));
    expect(log.rows[1].workout, isNull);
    expect(log.rows[1].reps, 11);
    await tap(t, find.text('关闭'));
    expect(find.text('较上周同期 -56.0%'), findsOneWidget);
    await tap(t, find.byTooltip('上一周'));
    await tap(t, find.text('15'));
    await tap(t, find.text(bench).first);
    await tap(t, find.byTooltip('增加重量'));
    await tap(t, find.text('关闭'));
    await tap(t, find.byTooltip('下一周'));
    await t.pumpAndSettle();
    expect(find.text('较上周同期 -60.0%'), findsOneWidget);
    expect(log.rows.last.kg, 55);
  });
  testWidgets('今日手动顺序、长详情竖滚与整动作删除不会影响另一场', (t) async {
    final log = MemoryLog()
      ..rows = [
        TrainingSet(bench, 60, 9, DateTime(2026, 12, 24, 14), workout: 'pm'),
        TrainingSet(
          '杠铃深蹲',
          20,
          8,
          DateTime(2026, 12, 24, 10),
          workout: 'am',
          exerciseRank: 0,
        ),
        for (var i = 9; i >= 0; i--)
          TrainingSet(
            bench,
            40,
            10,
            DateTime(2026, 12, 24, 8, i),
            workout: 'am',
            exerciseRank: 1,
          ),
      ];
    await mount(t, log);
    await tap(t, find.text('24'));
    await tap(t, find.text(bench).first);
    expect(
      t.getTopLeft(find.text('杠铃深蹲')).dy,
      lessThan(t.getTopLeft(find.text(bench).first).dy),
    );
    final first = rich('40 kg').first;
    final scroll = Scrollable.of(t.element(first)).position;
    final origin = t.getCenter(first);
    await t.drag(first, const Offset(-29, 0));
    await t.pumpAndSettle();
    expect(t.getCenter(first), origin);
    await t.drag(first, const Offset(-24, -175));
    await t.pumpAndSettle();
    expect(scroll.pixels, greaterThan(0));
    expect(log.rows, hasLength(12));
    await swipe(t, find.text(bench).first, const Offset(-150, 0));
    expect(log.rows.map((s) => s.exercise), [bench, '杠铃深蹲']);
    expect(log.rows.first.workout, 'pm');
    await tap(t, find.text('关闭'));
    await tap(t, find.text('Floor'));
    expect(find.text('已练 2 组 · 2 个动作'), findsOneWidget);
  });

  testWidgets('写入失败或快照过期保留原组和外部新记录', (t) async {
    final log = _FailingLog()..rows = seed();
    await mount(t, log);
    await tap(t, find.text('22'));
    expect(find.byTooltip('增加重量'), findsNothing);
    await tap(t, find.text(bench).first);
    await swipe(t, find.text(bench).first, const Offset(-140, 0));
    expect(find.text('保存失败，请重新打开核对记录'), findsOneWidget);
    expect(log.rows, hasLength(6));
    expect(rich('40 kg'), findsNWidgets(2));
    log.fail = false;
    log.rows = [...log.rows, TrainingSet(bench, 10, 5, DateTime(2025))];
    await tap(t, find.byTooltip('增加重量').first);
    expect(find.text('保存失败，请重新打开核对记录'), findsOneWidget);
    expect(log.rows, hasLength(7));
    expect(find.byType(HistoryDay), findsOneWidget);
    expect(log.rows[3].kg, 40);
  });
  for (final daily in [false, true]) {
    testWidgets('历史 A 连删组和动作，逐次恢复同时间组、两场和统计 daily=$daily', (t) async {
      final original = seed();
      final log = MemoryLog()..rows = [...original];
      await mount(t, log);
      if (daily) await tap(t, find.text('按天看 ›'));
      await tap(t, find.text(daily ? '12/22 周二' : '22'));
      await tap(t, find.text(bench).first);
      await swipe(t, rich('40 kg').last, const Offset(-145, 0));
      expect(find.text('已删除第 2 组'), findsOneWidget);
      expect(log.rows[2].note, 'test');
      await swipe(t, find.text(bench).first, const Offset(-145, 0));
      expect(find.text('已删除$bench'), findsOneWidget);
      expect(find.text('撤销'), findsOneWidget);
      expect(rich('600 kg'), findsOneWidget);
      await tap(t, find.text('撤销'));
      expect(find.text('已删除第 2 组'), findsOneWidget);
      expect(rich('1,000 kg'), findsOneWidget);
      final undo = t
          .widget<TextButton>(find.widgetWithText(TextButton, '撤销'))
          .onPressed!;
      undo();
      undo();
      await t.pumpAndSettle();
      expect(find.text('撤销'), findsNothing);
      expect(log.rows.map((s) => s.toJson()), original.map((s) => s.toJson()));
      expect(rich('1,400 kg'), findsOneWidget);
      await tap(t, find.text('关闭'));
      expect(find.text('1,600'), findsOneWidget);
    });
  }

  testWidgets('休息日重开仍能撤销，失败重试保留并发组', (t) async {
    final log = _FailingLog()
      ..rows = [seed()[2]]
      ..fail = false;
    await mount(t, log);
    await tap(t, find.text('22'));
    await swipe(t, find.text(bench), const Offset(-145, 0));
    expect(find.text('休息日'), findsOneWidget);
    await tap(t, find.text('关闭'));
    await tap(t, find.text('22'));
    log.fail = true;
    await tap(t, find.text('撤销'));
    expect(log.rows, isEmpty);
    expect(find.text('保存失败，请重新打开核对记录'), findsOneWidget);
    log.fail = false;
    final extra = seed()[1];
    log.rows = [extra];
    await tap(t, find.text('撤销'));
    expect(log.rows, [extra]);
    await tap(t, find.text('关闭'));
    await tap(t, find.text('22'));
    await tap(t, find.text('撤销'));
    expect(log.rows.first, extra);
    expect(log.rows.last.toJson(), seed()[2].toJson());
    expect(rich('1,000 kg'), findsOneWidget);
  });

  testWidgets('跨日场次保留另一日编辑，旧计时器不取消后一次删除，超时不可重放', (t) async {
    final other = TrainingSet(
      bench,
      30,
      9,
      DateTime(2026, 12, 21, 23),
      workout: 'am',
    );
    final log = MemoryLog()..rows = [seed()[2], other];
    await mount(t, log);
    await tap(t, find.text('22'));
    await swipe(t, find.text(bench), const Offset(-145, 0));
    expect(log.rows.single.note, 'test');
    await tap(t, find.text('关闭'));
    await tap(t, find.text('21'));
    expect(find.text('撤销'), findsNothing);
    await tap(t, find.text(bench));
    await tap(t, find.byTooltip('增加次数'));
    await tap(t, find.text('关闭'));
    await tap(t, find.text('22'));
    await tap(t, find.text('撤销'));
    expect(log.rows.last.reps, 10);
    expect(log.rows.last.note, isEmpty);
    expect(log.rows.last.finished, isNull);
    expect(log.rows.first.toJson(), seed()[2].toJson());
    await swipe(t, find.text(bench), const Offset(-145, 0));
    await t.pump(const Duration(seconds: 2));
    await tap(t, find.text('关闭'));
    await tap(t, find.text('21'));
    await swipe(t, find.text(bench), const Offset(-145, 0));
    await t.pump(const Duration(seconds: 3));
    expect(find.text('撤销'), findsOneWidget);
    final stale = t
        .widget<TextButton>(find.widgetWithText(TextButton, '撤销'))
        .onPressed!;
    await t.pump(const Duration(seconds: 2));
    expect(find.text('撤销'), findsNothing);
    stale();
    await t.pumpAndSettle();
    expect(log.rows, isEmpty);
  });

  testWidgets('同日第二次删除不续期第一条，撤销最新后不再展示过期项', (t) async {
    final log = MemoryLog()..rows = seed();
    await mount(t, log);
    await tap(t, find.text('22'));
    await tap(t, find.text(bench).first);
    await swipe(t, rich('40 kg').first, const Offset(-145, 0));
    await t.pump(const Duration(seconds: 3));
    await swipe(t, find.text(bench).first, const Offset(-145, 0));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('已删除$bench'), findsOneWidget);
    await tap(t, find.text('撤销'));
    expect(find.text('撤销'), findsNothing);
    expect(log.rows, hasLength(5));
    expect(rich('1,000 kg'), findsOneWidget);
  });

  testWidgets('今日仅已结束场次显示浮条，应用重建不恢复已删行或入口', (t) async {
    final active = TrainingSet(
      bench,
      50,
      8,
      DateTime(2026, 12, 24, 14),
      workout: 'active',
    );
    final done = TrainingSet(
      bench,
      45,
      9,
      DateTime(2026, 12, 24, 8),
      workout: 'done',
      finished: DateTime(2026, 12, 24, 9),
    );
    final log = MemoryLog()..rows = [active, done];
    await mount(t, log);
    await tap(t, find.text('24'));
    await swipe(t, find.text(bench).last, const Offset(-145, 0));
    expect(find.text('撤销'), findsNothing);
    expect(log.rows, [done]);
    await swipe(t, find.text(bench), const Offset(-145, 0));
    expect(find.text('撤销'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    await mount(t, log);
    await tap(t, find.text('24'));
    expect(find.text('撤销'), findsNothing);
    expect(find.text('休息日'), findsOneWidget);
  });

  testWidgets('休息日底栏独立于滚动区，安全区内满五秒到期', (t) async {
    final log = MemoryLog()..rows = [seed()[2]];
    await mount(t, log);
    t.view.padding = const FakeViewPadding(top: 24, bottom: 34);
    await t.pumpAndSettle();
    await tap(t, find.text('22'));
    await tap(t, find.text(bench));
    await t.drag(rich('40 kg'), const Offset(-145, 0));
    await t.pump();
    await t.pump(const Duration(milliseconds: 4999));
    final button = find.widgetWithText(TextButton, '撤销');
    expect(t.getBottomLeft(button).dy, lessThanOrEqualTo(568 - 34));
    expect(
      t.getTopLeft(button).dy,
      greaterThan(t.getBottomLeft(find.text('当天没有训练记录')).dy),
    );
    expect(log.rows, isEmpty);
    await t.pump(const Duration(milliseconds: 1));
    expect(find.text('撤销'), findsNothing);
    expect(log.rows, isEmpty);
  });
  testWidgets('跨页查看 Progress 后回原日期撤销并重算容量及进展', (t) async {
    final original = [
      TrainingSet(
        bench,
        60,
        8,
        morning.add(const Duration(minutes: 10)),
        workout: 'am',
        finished: morning.add(const Duration(minutes: 20)),
        note: '早',
      ),
      TrainingSet(bench, 50, 8, morning, workout: 'am'),
      TrainingSet(bench, 40, 8, DateTime(2026, 12, 15), workout: 'previous'),
    ];
    final log = MemoryLog()..rows = [...original];
    await mount(t, log);
    await tap(t, find.text('22'));
    expect(rich('880 kg'), findsOneWidget);
    await tap(t, find.text(bench));
    await swipe(t, rich('60 kg'), const Offset(-150, 0));
    expect(rich('400 kg'), findsOneWidget);
    expect(find.text('撤销'), findsOneWidget);
    final start = t.binding.clock.now();
    await tap(t, find.text('关闭'));
    await tap(t, find.text('Progress'));
    expect(find.text('+25%'), findsOneWidget);
    expect(find.text('撤销'), findsNothing);
    await tap(t, find.text('Week'));
    expect(find.text('撤销'), findsNothing);
    await tap(t, find.text('22'));
    expect(
      t.binding.clock.now().difference(start),
      lessThan(const Duration(seconds: 4)),
    );
    expect(find.text('撤销'), findsOneWidget);
    await tap(t, find.text('撤销'));
    expect(rich('880 kg'), findsOneWidget);
    expect(log.rows.map((s) => s.toJson()), original.map((s) => s.toJson()));
    await tap(t, find.text('关闭'));
    await tap(t, find.text('Progress'));
    expect(find.text('+50%'), findsOneWidget);
  });

  testWidgets('跨页回到休息日只展示当日撤销，切页不延长独立期限', (t) async {
    Future<void> click(String label) async {
      await t.tap(find.text(label));
      await t.pumpAndSettle(const Duration(milliseconds: 16));
    }

    final log = MemoryLog()..rows = seed().sublist(1, 3);
    await mount(t, log);
    await click('22');
    await swipe(t, find.text(bench).first, const Offset(-150, 0));
    await t.pump(const Duration(seconds: 2));
    await swipe(t, find.text(bench), const Offset(-150, 0));
    expect(find.text('休息日'), findsOneWidget);
    final start = t.binding.clock.now();
    await click('关闭');
    await click('Progress');
    expect(find.text('撤销'), findsNothing);
    await click('Week');
    await click('21');
    expect(find.text('撤销'), findsNothing);
    await click('关闭');
    await click('22');
    await t.pump(
      const Duration(seconds: 4) - t.binding.clock.now().difference(start),
    );
    expect(find.text('撤销'), findsOneWidget);
    await click('撤销');
    expect(log.rows.single.workout, 'pm');
    expect(find.text('撤销'), findsNothing);
    await swipe(t, find.text(bench), const Offset(-150, 0));
    final last = t.binding.clock.now();
    await click('关闭');
    await click('Home');
    expect(find.text('撤销'), findsNothing);
    await click('Week');
    await click('22');
    expect(find.text('撤销'), findsOneWidget);
    await t.pump(
      const Duration(seconds: 5) - t.binding.clock.now().difference(last),
    );
    expect(find.text('撤销'), findsNothing);
    expect(log.rows, isEmpty);
  });
}
