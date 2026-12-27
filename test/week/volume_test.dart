import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/navigation_home.dart';
import 'package:forty_five_lb/training_calendar.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import '../memory_training_stores.dart';

void main() {
  const bench = '平板杠铃卧推';
  final now = DateTime(2025, 1, 2, 15);
  TrainingSet row(
    int day,
    double kg,
    int reps, {
    int hour = 9,
    String name = bench,
  }) => TrainingSet(
    name,
    kg,
    reps,
    day > 3 ? DateTime(2024, 12, day, hour) : DateTime(2025, 1, day, hour),
    workout: 'day$day',
  );

  Future<void> mount(
    WidgetTester t,
    List<TrainingSet> rows, {
    bool pounds = false,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(393, 852);
    t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    t.view.viewPadding = t.view.padding;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: GymDesign.theme(pounds ? Brightness.dark : Brightness.light),
        home: NavigationHome(
          figure: DemoFigure.male,
          onSaveFigure: (_) async {},
          currentTime: () => now,
          log: MemoryLog()..rows = rows,
          gymStore: MemoryGym()..options = GymOptions(pounds: pounds),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Week'));
    await t.pumpAndSettle();
    expect(
      Scrollable.of(t.element(find.byType(MonthDots))).position.maxScrollExtent,
      0,
    );
  }

  Future<void> tap(WidgetTester t, String text) async {
    final f = find.text(text);
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('跨年本周对上周同期，休息日和逐组返回，再切到历史整周', (t) async {
    await mount(t, [
      row(3, 999, 10), row(2, 999, 10, hour: 16),
      row(2, 76, 10), row(1, 100, 10, name: '杠铃深蹲'),
      for (var hour = 8; hour < 19; hour++) row(30, 100, 10, hour: hour),
      row(29, 64, 10), // Sunday outside the matched Monday–Thursday window.
      row(26, 36, 10),
      for (var i = 0; i < 17; i++) row(23, 100, 10),
      row(21, 100, 10),
    ]);
    expect(find.text('12,760'), findsOneWidget);
    expect(find.text('12/30–1/2'), findsOneWidget);
    expect(find.text('12/23–26'), findsOneWidget);
    expect(find.text('较上周同期 -26.5%'), findsOneWidget);
    expect(find.text('约10'), findsNothing);
    expect(find.text('小时'), findsNothing);
    expect(find.text('分钟'), findsNothing);
    await tap(t, '按天看 ›');
    expect(find.text('12/30 – 1/2'), findsOneWidget);
    expect(find.text('12,760 kg'), findsOneWidget);
    expect(find.text('上周同期 12/23 – 12/26　17,360 kg'), findsOneWidget);
    expect(find.text('休息日'), findsOneWidget);
    expect(find.text('11,000 kg'), findsOneWidget);
    expect(find.text('1 场 · 11 组'), findsOneWidget);
    await tap(t, '12/31 周二');
    expect(find.text('当天没有训练记录'), findsOneWidget);
    await tap(t, '‹ 返回');
    await tap(t, '12/30 周一');
    await tap(t, bench);
    expect(find.text('11'), findsOneWidget);
    expect(find.text('100 kg', findRichText: true), findsNWidgets(11));
    expect(find.text('10 次', findRichText: true), findsNWidgets(11));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('按天看容量'), findsOneWidget);
    await tap(t, '关闭');
    await t.tap(find.byTooltip('上一周'));
    await t.pumpAndSettle();
    expect(find.text('18,000'), findsOneWidget);
    expect(find.text('较上周同期 +1700.0%'), findsOneWidget);
    await tap(t, '按天看 ›');
    expect(find.text('12/23 – 12/29'), findsOneWidget);
    expect(find.text('上周同期 12/16 – 12/22　1,000 kg'), findsOneWidget);
    expect(find.text('12/29 周日'), findsOneWidget);
    await tap(t, '12/29 周日');
    await tap(t, '关闭');
    expect(find.text('按天看容量'), findsNothing);
    await t.drag(find.text('18,000'), const Offset(-230, 0));
    await t.pumpAndSettle();
    expect(find.text('12,760'), findsOneWidget);
  });

  testWidgets('磅按合计换算，零负重保留组数，零基数及空周不显示百分比', (t) async {
    await mount(t, [row(2, 10, 3), row(26, 0, 8)], pounds: true);
    expect(find.text('自然周容量 · lb'), findsOneWidget);
    expect(find.text('66.1'), findsOneWidget);
    expect(find.text('上周同期容量为 0'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    await tap(t, '按天看 ›');
    expect(find.text('66.1 lb'), findsNWidgets(2));
    await tap(t, '1/2 周四');
    await tap(t, bench);
    expect(find.text('22.05 lb', findRichText: true), findsOneWidget);
    expect(find.text('3 次', findRichText: true), findsOneWidget);
    await tap(t, '关闭');
    for (var i = 0; i < 2; i++) {
      await t.tap(find.byTooltip('上一周'));
      await t.pumpAndSettle();
      expect(find.text('上周同期无记录'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
      if (i == 0) expect(find.bySemanticsLabel('1 组 · 1 个训练日'), findsOneWidget);
    }
    await tap(t, '按天看 ›');
    expect(find.text('休息日'), findsNWidgets(7));
  });
}
