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

  Future<void> mount(WidgetTester t, MemoryLog log) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 568);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: GymDesign.theme(),
        home: NavigationHome(
          figure: DemoFigure.male,
          onSaveFigure: (_) async {},
          currentTime: () => now,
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
}
