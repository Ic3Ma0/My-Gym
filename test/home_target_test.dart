import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/home_target.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final now = DateTime(2026, 12, 14, 12);
  const strength = GymOptions(goal: LiftGoal.strength);
  List<TrainingSet> visit(
    List<int> reps, {
    String name = '杠铃深蹲',
    int days = 0,
    double kg = 80,
    int? goal,
    bool active = false,
  }) {
    final time = DateTime(2026, 12, 14 - days, 10);
    return [
      for (final (i, r) in reps.indexed)
        TrainingSet(
          name,
          kg,
          r,
          time.add(Duration(minutes: i)),
          workout: time.toIso8601String(),
          targetSets: goal,
          finished: active ? null : time.add(const Duration(hours: 1)),
        ),
    ];
  }

  Future<void> show(
    WidgetTester tester,
    List<TrainingSet> rows, [
    GymOptions options = strength,
  ]) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          child: SizedBox(
            width: 280,
            child: HomeTarget(rows: rows, options: options, now: now),
          ),
        ),
      ),
    ),
  );
  double? progress(WidgetTester t) => t
      .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
      .value;

  testWidgets('最近接近加重的动作优先，只看末组工作重量，未达标不建议加重', (t) async {
    await show(t, [
      ...visit([8, 8, 8], name: '高位下拉'),
      ...visit([8, 8, 7], days: 1).reversed,
      ...visit([12], days: 1, kg: 40),
      ...visit([7, 7, 7], days: 2, name: '腿举'),
    ]);
    expect(find.text('杠铃深蹲'), findsOneWidget);
    expect(progress(t), 23 / 24);
    expect(find.text('23/24 次'), findsOneWidget);
    expect(find.text('末组差 1 次'), findsOneWidget);
    expect(find.text('80 kg → 达标后 85 kg'), findsOneWidget);
    expect(find.textContaining('可尝试'), findsNothing);
  });

  testWidgets('超额次数不能抵缺组或其他组，额外工作组也影响加重', (t) async {
    await show(t, visit([16, 7]));
    expect(progress(t), 15 / 24);
    expect(find.textContaining('还差 1 组 × 8 次'), findsOneWidget);
    await show(t, visit([9, 8, 8, 7]));
    expect(progress(t), 31 / 32);
    expect(find.textContaining('可尝试'), findsNothing);
  });

  testWidgets('使用实际目标组数、增肌上限、器械步长和磅制', (t) async {
    await show(
      t,
      visit([13, 12], goal: 2),
      const GymOptions(pounds: true, steps: {'杠铃深蹲': 2.5}),
    );
    expect(progress(t), 1);
    expect(find.text('24/24 次'), findsOneWidget);
    expect(find.text('176.4 lb → 可尝试 181.9 lb'), findsOneWidget);
    expect(find.text('各组已达标'), findsNothing);
  });

  testWidgets('连续两场低于下限仅提示回调，历史场次可在窗口外', (t) async {
    await show(t, [
      ...visit([4, 3]),
      ...visit([3, 3], days: 10),
    ]);
    expect(find.textContaining('80 kg → 75 kg'), findsOneWidget);
    expect(find.textContaining('建议回调'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('空记录、自重、未来、进行中和过期记录不生成目标', (t) async {
    await show(t, []);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await show(t, [
      ...visit([8, 8, 8], kg: 0, days: 1),
      ...visit([8, 8, 8], days: -1),
      ...visit([8, 8, 8], active: true),
      ...visit([8, 8, 8], days: 7),
      ...visit([
        8,
        8,
        8,
      ], days: 2).map((s) => s.finish(now.add(const Duration(minutes: 1)))),
    ]);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('训练中，结束后更新目标。'), findsOneWidget);
  });

  testWidgets('同动作只取最近完成场次，不沿用更早的达标成绩', (t) async {
    await show(t, [
      ...visit([8, 8, 8], days: 6),
      ...visit([6, 6], days: 3),
      ...visit([8, 8, 8], active: true),
    ]);
    expect(progress(t), 12 / 24);
    expect(find.textContaining('可尝试'), findsNothing);
  });

  testWidgets('多组未达标时概括缺口，大量组不逐组罗列', (t) async {
    await show(t, visit(List.filled(10, 6), goal: 10));
    expect(find.text('10 组未达标，共差 20 次'), findsOneWidget);
    expect(find.text('上次 10 组 · 目标 10 × 8'), findsOneWidget);
    expect(progress(t), 60 / 80);
  });

  testWidgets('本场达到或超过推荐重量，保留上次进度，结束后才更新建议', (t) async {
    const name = '平板杠铃卧推';
    final previous = visit([8, 8, 8], name: name, kg: 75, days: 4);
    for (final kg in [80.0, 85.0]) {
      await show(t, [
        ...previous,
        ...visit([8, 8, 8], name: name, kg: kg, active: true),
        ...visit([5, 5, 5, 5], name: '绳索夹胸', kg: 17, active: true),
      ]);
      expect(
        find.text('本场已达 ${strength.weight(kg)} kg · 结束后更新'),
        findsOneWidget,
      );
      expect(find.textContaining('可尝试'), findsNothing);
      expect(find.text('上次 8/8/8 · 目标 3 × 8'), findsOneWidget);
      expect(find.text('24/24 次'), findsOneWidget);
      expect(progress(t), 1);
    }
    await show(t, [
      ...previous,
      ...visit([8, 8, 8], name: name),
    ]);
    expect(find.text('80 kg → 可尝试 85 kg'), findsOneWidget);
  });

  testWidgets('其他动作、过期场次和本场热身不触发已达到提示', (t) async {
    await show(t, [
      ...visit([8, 8, 8], days: 4, kg: 75),
      ...visit([8], days: 2, active: true),
      ...visit([5], kg: 60, active: true),
      ...visit([5], name: '腿举', kg: 100, active: true),
    ]);
    expect(find.text('75 kg → 可尝试 80 kg'), findsOneWidget);
  });
  testWidgets('首页同一行展示动作重量，本场超越门槛后保留上次进度', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 145,
              child: HomeTarget(
                compact: true,
                options: strength,
                now: now,
                rows: [
                  ...visit([8, 8, 7], days: 1),
                  ...visit([6], kg: 90, active: true),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('本场已达 · 结束后更新'), findsOneWidget);
    expect(find.text('23 / 24 次'), findsOneWidget);
    expect(progress(t), 23 / 24);
    expect(
      t.getCenter(find.text('杠铃深蹲')).dy,
      closeTo(t.getCenter(find.text('90 kg')).dy, 1),
    );
  });
}
