import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/progress_view.dart';
import 'package:forty_five_lb/training_history.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_overview.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

const bench = '平板杠铃卧推';

List<TrainingSet> visit(DateTime start, double kg, List<int> reps) => [
  for (final (i, count) in reps.indexed)
    TrainingSet(
      bench,
      kg,
      count,
      start.add(Duration(seconds: i * 12)),
      workout: start.toIso8601String(),
      finished: start.add(const Duration(minutes: 1)),
    ),
];

Future<void> hit(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> mount(WidgetTester t, List<TrainingSet> rows) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(320, 568);
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(
    MaterialApp(
      theme: GymDesign.theme(Brightness.dark),
      home: Scaffold(
        body: ListView(
          children: [
            ProgressView(
              data: TrainingOverview(rows, DateTime(2026, 12, 27, 1)),
              rows: rows,
              figure: DemoFigure.male,
              options: const GymOptions(),
              onTrain: (_) => fail('误入训练'),
            ),
          ],
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('同日两场按顺序点选，次数按期内和上场分别比较，返回保留筛选', (t) async {
    await mount(t, [
      ...visit(DateTime(2026, 12, 23, 9), 20, [7, 6, 6]),
      ...visit(DateTime(2026, 12, 26, 9), 20, [8, 8, 8]),
      ...visit(DateTime(2026, 12, 26, 18), 20, [9, 8, 8]),
    ]);
    await hit(t, find.bySemanticsLabel('胸部'));
    await hit(t, find.text('只看进步'));
    expect(find.text('期内'), findsOneWidget);
    expect(find.text('+6 次'), findsOneWidget);
    await hit(t, find.text(bench));
    expect(find.text('期内 +6 次'), findsOneWidget);
    expect(find.text('较上场 +1 次'), findsOneWidget);
    expect(find.text('20 kg · 3 组 · 25 次'), findsNWidgets(2));
    final chart = find.byKey(const ValueKey('progress-visit-chart'));
    await hit(t, chart);
    expect(find.text('较上场 +5 次'), findsOneWidget);
    expect(find.text('第 1 组 · 20 kg × 8 次'), findsOneWidget);
    await t.tapAt(t.getRect(chart).centerRight - const Offset(4, 0));
    await t.pumpAndSettle();
    expect(find.text('较上场 +1 次'), findsOneWidget);
    await hit(t, find.text('2026/12/26 · 09:00'));
    expect(find.text('较上场 +5 次'), findsOneWidget);
    await hit(t, find.byTooltip('返回'));
    expect(t.widget<Switch>(find.byType(Switch)).value, isTrue);
    expect(find.text('+6 次'), findsOneWidget);
  });

  testWidgets('跨午夜一次计入，重量与组数变化时不显示次数增幅', (t) async {
    await mount(t, [
      ...visit(DateTime(2026, 12, 26, 17), 25, [7]),
      ...visit(DateTime(2026, 12, 26, 23, 59, 49), 30, [7, 7]),
    ]);
    await hit(t, find.text(bench));
    expect(find.text('期内 +5 kg'), findsOneWidget);
    expect(find.text('较上场 +5 kg'), findsOneWidget);
    await hit(t, find.text('次数'));
    expect(find.textContaining('2 次训练'), findsOneWidget);
    expect(find.text('2026/12/26 23:59 → 12/27 00:00'), findsOneWidget);
    expect(find.text('首场 25 kg · 1 组 · 7 次'), findsOneWidget);
    expect(find.text('30 kg · 2 组 · 14 次'), findsNWidgets(2));
    expect(find.text('期内 条件变化'), findsOneWidget);
    expect(find.text('较上场 条件变化'), findsOneWidget);
    expect(find.textContaining('+7 次'), findsNothing);
  });

  testWidgets('隔离样例改次数再删组，期内可比不代表与上场可比', (t) async {
    final rows = [
      ...visit(DateTime(2026, 12, 23, 9), 20, [7, 6, 6]),
      ...visit(DateTime(2026, 12, 26, 9), 20, [8, 8, 8]),
      ...visit(DateTime(2026, 12, 26, 18), 20, [9, 8, 8]),
    ];
    await mount(t, rows);
    expect(find.text('+6 次'), findsOneWidget);
    rows[6] = rows[6].corrected(20, 8);
    rows.removeAt(5);
    await mount(t, rows);
    await hit(t, find.text(bench));
    expect(find.text('期内 +5 次'), findsOneWidget);
    expect(find.text('较上场 条件变化'), findsOneWidget);
    expect(find.text('20 kg · 2 组 · 16 次'), findsOneWidget);
  });
  testWidgets('同分钟两场用序号区分，可选首场且不虚构上场', (t) async {
    await mount(t, [
      ...visit(DateTime(2026, 12, 26, 9), 20, [6]),
      ...visit(DateTime(2026, 12, 26, 9, 0, 45), 20, [8]),
    ]);
    await hit(t, find.text(bench));
    await hit(t, find.text('第 1 场 · 2026/12/26 · 09:00'));
    expect(find.textContaining('较上场'), findsNothing);
    expect(find.text('第 1 组 · 20 kg × 6 次'), findsOneWidget);
    expect(find.text('期内 +2 次'), findsOneWidget);
  });

  testWidgets('跨日场次的另一动作在次日，首日动作仍能对应整场日期', (t) async {
    final start = DateTime(2026, 12, 26, 23, 59);
    final end = DateTime(2026, 12, 27, 0, 2);
    await mount(t, [
      TrainingSet(bench, 20, 8, start, workout: 'night'),
      TrainingSet('高位下拉', 30, 8, end, workout: 'night', finished: end),
    ]);
    await hit(t, find.text(bench));
    expect(find.text('1 次训练 · 2026/12/26 – 2026/12/27'), findsOneWidget);
    expect(find.text('2026/12/26 23:59 → 12/27 00:02'), findsOneWidget);
    expect(find.textContaining('第 2 组'), findsNothing);
  });

  testWidgets('近八周截断同一动作时不报进步，全部范围恢复完整组数', (t) async {
    await mount(t, [
      ...visit(DateTime(2026, 11, 1, 23, 59, 49), 20, [8, 7]),
      ...visit(DateTime(2026, 12, 26, 9), 20, [9]),
    ]);
    expect(find.text('部分记录'), findsOneWidget);
    expect(find.text('+2 次'), findsNothing);
    await hit(t, find.text('只看进步'));
    expect(find.text(bench), findsNothing);
    await hit(t, find.text('查看所有变化'));
    await hit(t, find.text(bench));
    for (final label in ['重量', '预估 1RM', '次数']) {
      await hit(t, find.text(label));
      expect(find.text('期内 仅含部分组，暂不比较'), findsOneWidget);
      expect(find.text('上场仅计期内组'), findsOneWidget);
      expect(find.textContaining('+2 次'), findsNothing);
    }
    await hit(t, find.text('2026/11/1 23:59 → 11/2 00:00 · 部分记录'));
    expect(find.text('20 kg · 1 组 · 7 次'), findsNWidgets(2));
    expect(find.textContaining('第 2 组'), findsNothing);
    await hit(t, find.byTooltip('返回'));
    await hit(t, find.byTooltip('选择统计范围'));
    await hit(t, find.widgetWithText(PopupMenuItem<ProgressRange>, '全部'));
    expect(find.text('部分记录'), findsNothing);
    await hit(t, find.text(bench));
    await hit(t, find.text('次数'));
    expect(find.text('20 kg · 2 组 · 15 次'), findsOneWidget);
    expect(find.text('期内 条件变化'), findsOneWidget);
    expect(find.text('较上场 条件变化'), findsOneWidget);
    await hit(t, find.byTooltip('返回'));
    await hit(t, find.text('只看进步'));
    expect(find.text(bench), findsNothing);
  });

  testWidgets('首场截断不影响随后两场完整记录的比较', (t) async {
    await mount(t, [
      ...visit(DateTime(2026, 11, 1, 23, 59, 49), 20, [8, 7]),
      ...visit(DateTime(2026, 12, 25), 25, [8]),
      ...visit(DateTime(2026, 12, 26), 25, [9]),
    ]);
    await hit(t, find.text('只看进步'));
    expect(find.text(bench), findsNothing);
    await hit(t, find.text('查看所有变化'));
    await hit(t, find.text(bench));
    await hit(t, find.text('次数'));
    expect(find.text('较上场 +1 次'), findsOneWidget);
    expect(find.text('期内 仅含部分组，暂不比较'), findsOneWidget);
  });

  testWidgets('窗口外仅有其他动作，零点整的当前动作可正常比较', (t) async {
    final start = DateTime(2026, 11, 2);
    await mount(t, [
      TrainingSet(
        '高位下拉',
        30,
        7,
        DateTime(2026, 11, 1, 23, 59),
        workout: 'night',
      ),
      TrainingSet(bench, 20, 7, start, workout: 'night', finished: start),
      ...visit(DateTime(2026, 12, 26), 20, [9]),
    ]);
    await hit(t, find.text('只看进步'));
    expect(find.text('+2 次'), findsOneWidget);
    await hit(t, find.text(bench));
    expect(find.text('期内 +2 次'), findsOneWidget);
    expect(find.text('较上场 +2 次'), findsOneWidget);
  });
}
