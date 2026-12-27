import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/brand_theme.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/home_dashboard.dart';
import 'package:forty_five_lb/home_trend.dart';
import 'package:forty_five_lb/home_overview.dart';
import 'package:forty_five_lb/home_records.dart';
import 'package:forty_five_lb/home_target.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_overview.dart';
import 'package:forty_five_lb/workout_summary.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final now = DateTime(2027, 1, 2, 12);
  TrainingSet lift(double kg, DateTime time, String id) =>
      TrainingSet('高位下拉', kg, 8, time, workout: id, finished: time);
  final rows = [
    lift(30, DateTime(2026, 11), 'old'),
    lift(40, DateTime(2026, 12, 31, 8), 'a'),
    lift(35, DateTime(2026, 12, 31, 16), 'b'),
    lift(45, now, 'c'),
    lift(99, now.add(const Duration(minutes: 1)), 'future'),
  ];
  Widget page(List<TrainingSet> sets) {
    final data = TrainingOverview(sets, now);
    return MaterialApp(
      theme: buildBrandTheme(),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: HomeDashboard(
            header: const Text('My Gym'),
            home: HomeOverview(sets, now, data),
            data: data,
            figure: DemoFigure.female,
            rows: sets,
            onTrain: () {},
            onWeek: () => fail('误入 Week'),
          ),
        ),
      ),
    );
  }

  Widget records(List<TrainingSet> sets, {bool reduce = false}) {
    final data = TrainingOverview(sets, now);
    return MaterialApp(
      theme: buildBrandTheme(),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduce),
        child: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: HomeRecords(
              home: HomeOverview(sets, now, data),
              options: data.options,
              onProgress: () => fail('误入 Progress'),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('跨年七天和累计覆盖相同记录时只显示一次容量，并标明周期', (t) async {
    await t.pumpWidget(page([rows[1], lift(45, DateTime(2027, 1, 1), 'c')]));
    await t.pumpAndSettle();
    expect(find.text('680 kg'), findsOneWidget);
    expect(find.text('12/27–1/2'), findsOneWidget);
    expect(find.text('2 组'), findsOneWidget);
    expect(find.text('2 天'), findsOneWidget);
    expect(find.text('2 场训练'), findsOneWidget);
    expect(find.byType(HomeTrend), findsNothing);
    expect(
      t.getTopLeft(find.text('累计训练')).dy,
      greaterThan(t.getBottomLeft(find.text('近 7 天训练容量')).dy),
    );
  });

  testWidgets('长名称、大容量和大字号保留累计与成绩单', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    t.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    const name = '长名称自定义器械坐姿单臂高位下拉';
    final time = now.subtract(const Duration(hours: 2));
    await t.pumpWidget(
      page([
        for (final reps in [12, 12, 11])
          TrainingSet(
            name,
            12345,
            reps,
            time,
            workout: time.toIso8601String(),
            finished: now,
          ),
      ]),
    );
    await t.pumpAndSettle();
    expect(find.text('432,075 kg'), findsOneWidget);
    expect(find.text(name), findsOneWidget);
    expect(find.text('2 小时'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    await t.ensureVisible(find.text('查看成绩单'));
    await t.tap(find.text('查看成绩单'));
    await t.pumpAndSettle();
    expect(
      t.widget<WorkoutSummary>(find.byType(WorkoutSummary)).visits.single.sets,
      hasLength(3),
    );
  });

  testWidgets('跨年点日期，休息日、同日多场和今天只显示截至当前的记录', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(page(rows));
    await t.pumpAndSettle();
    expect(find.text('2 天有记录'), findsNothing);
    expect(find.textContaining('上次'), findsNothing);
    expect(find.text('3 天'), findsOneWidget);
    expect(
      t.widget<HomeDashboard>(find.byType(HomeDashboard)).home.sessions,
      3,
    );
    expect(find.semantics.byLabel('12 月 31 日，周四，2 场，2 组'), findsOneWidget);
    expect(find.byType(HomeRecords), findsNothing);
    expect(find.byType(HomeTarget), findsNothing);
    expect(
      t.getBottomLeft(find.byType(HomeDashboard)).dy,
      closeTo(
        t.getBottomLeft(find.widgetWithText(FilledButton, '开始训练')).dy,
        .01,
      ),
    );
    await t.tap(find.text('31'));
    await t.pumpAndSettle();
    final summary = t.widget<WorkoutSummary>(find.byType(WorkoutSummary));
    expect(summary.day, DateTime(2026, 12, 31));
    expect(summary.visits.map((v) => v.id), ['b', 'a']);
    await t.tap(find.text('完成'));
    await t.pumpAndSettle();
    await t.tap(find.text('1'));
    await t.pumpAndSettle();
    expect(find.text('当天没有训练记录'), findsOneWidget);
    await t.tap(find.byType(CloseButton));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('1 月 2 日，周六，今天，1 场，1 组'));
    await t.pumpAndSettle();
    final today = t.widget<WorkoutSummary>(find.byType(WorkoutSummary));
    expect(today.visits.single.sets.single.kg, 45);
    expect(today.rows.length, 4);
  });
  testWidgets('全部记录打开训练月历，返回首页仍可开始另一场', (t) async {
    await t.pumpWidget(page(rows));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('全部记录'));
    await t.tap(find.text('全部记录'));
    await t.pumpAndSettle();
    expect(find.text('训练月历'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('开始训练'), findsOneWidget);
    expect(find.text('查看成绩单'), findsOneWidget);
  });

  testWidgets('独立突破组件按场次保留回落，点次数查看全部新高', (t) async {
    await t.pumpWidget(records(rows));
    await t.pumpAndSettle();
    expect(find.text('+12.5%'), findsOneWidget);
    await t.ensureVisible(find.text('+12.5%'));
    await t.pumpAndSettle();
    expect(find.semantics.byLabel('高位下拉各场最高重量，30、40、35、45 kg'), findsOneWidget);
    await t.ensureVisible(find.text('近 7 天 · 2 次'));
    await t.pumpAndSettle();
    await t.tap(find.text('近 7 天 · 2 次'));
    await t.pumpAndSettle();
    expect(find.textContaining('30 → 40 kg'), findsOneWidget);
    expect(find.textContaining('40 → 45 kg'), findsOneWidget);
  });
  testWidgets('新高首帧显示真实重量，重建、返回和刷新纪录时均不滚动', (t) async {
    await t.pumpWidget(records(rows));
    expect(find.text('45 kg'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 150));
    expect(find.text('45 kg'), findsOneWidget);
    await t.pumpWidget(records(rows));
    expect(find.text('45 kg'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(records(rows));
    expect(find.text('45 kg'), findsOneWidget);
    await t.pumpWidget(records([...rows, lift(50, now, 'c')]));
    expect(find.text('50 kg'), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.text('50 kg'), findsOneWidget);
  });
  testWidgets('减弱动态直接呈现峰值，原纪录零不展示百分比', (t) async {
    await t.pumpWidget(
      records([lift(0, DateTime(2026), 'a'), lift(45, now, 'b')], reduce: true),
    );
    expect(find.text('45 kg'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    await t.pumpAndSettle();
  });

  testWidgets('连续八场持平时保留真实峰值并绘制水平趋势', (t) async {
    await t.pumpWidget(
      records([
        rows.first,
        for (var i = 0; i < 8; i++)
          lift(40, now.subtract(Duration(hours: i)), '$i'),
      ]),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('40 kg'));
    await t.pumpAndSettle();
    expect(
      find.semantics.byLabel('高位下拉各场最高重量，40、40、40、40、40、40、40、40 kg'),
      findsOneWidget,
    );
  });
}
