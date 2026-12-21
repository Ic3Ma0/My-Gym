import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/lift_progress.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout.dart';

import 'memory_training_stores.dart';
import 'floor_e_motion_test.dart' show deleteLatestSetAndClose;

class _Log extends MemoryLog {
  bool fail = false;
  @override
  Future<void> save(List<TrainingSet> sets) async {
    if (fail) throw StateError('write failed');
    await super.save(sets);
  }
}

List<TrainingSet> visit(
  int n,
  List<int> reps, {
  double kg = 70,
  int goal = 3,
  String name = '深蹲',
}) => [
  for (var i = 0; i < reps.length; i++)
    TrainingSet(
      name,
      kg,
      reps[i],
      DateTime(2020, 1, 1, n, i),
      workout: 'visit$n',
      targetSets: goal,
    ),
];

Future<void> tap(WidgetTester t, Finder finder) async {
  if (finder.hitTestable().evaluate().isEmpty) {
    await t.ensureVisible(finder);
    await t.pumpAndSettle();
  }
  await t.tap(finder);
  await t.pumpAndSettle();
}

Future<void> open(
  WidgetTester t,
  MemoryLog log, {
  GymOptions options = const GymOptions(),
  bool reduced = false,
  double scale = 1,
}) async {
  await t.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: reduced,
            textScaler: TextScaler.linear(scale),
          ),
          child: TrainingPage(
            log: log,
            showNavigation: true,
            gymStore: MemoryGym(),
            options: options,
            figure: DemoFigure.male,
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  await tap(t, find.widgetWithText(ActionChip, '深蹲'));
}

List<Object?> impacts(WidgetTester t) {
  final calls = <Object?>[];
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments);
      return null;
    },
  );
  return calls;
}

void main() {
  const options = GymOptions();
  test('按目标组数和器械步长建议，手调、首次与无负重不显示加重', () {
    const strength = GymOptions(goal: LiftGoal.strength, steps: {'深蹲': 2.5});
    final rows = visit(1, [8, 9], goal: 2);
    final advice = loadAdvice('深蹲', rows, strength);
    expect(advice.kg, 72.5);
    expect(openingHint(advice, 70, 72.5, strength), contains('70 → 72.5 kg'));
    expect(openingHint(advice, 70, 75, strength), isNull);
    expect(openingHint(advice, 0, 72.5, strength), isNull);
    final hold = loadAdvice('深蹲', rows, options);
    expect(openingHint(hold, 70, 70, options), contains('沿用'));
    final back = loadAdvice('深蹲', [
      ...visit(2, [7]),
      ...visit(1, [6]),
    ], options);
    expect(openingHint(back, 70, 65, options), contains('回调'));
  });

  test('新高须有往场，同日分场，计入本场已记重量，排除其他动作和未来记录', () {
    final saved = visit(3, [8], kg: 80).single;
    final warmup = visit(3, [8], kg: 40);
    final other = visit(2, [7], name: '硬拉', kg: 100);
    expect(weightBest(saved, [...warmup, ...other]), isNull);
    final before = [
      ...other,
      ...warmup,
      ...visit(1, [8, 7]),
      ...visit(2, [7], kg: 65),
      ...visit(4, [7], kg: 100),
    ];
    expect(weightBest(saved, before), (previous: 70.0, visit: 3));
    expect(
      weightBest(saved, [
        ...before,
        ...visit(1, [8], kg: 80),
      ]),
      isNull,
    );
    expect(
      weightBest(saved, [
        ...before,
        ...visit(3, [8], kg: 85),
      ]),
      isNull,
    );
    expect(
      weightBest(saved, [
        ...before,
        ...visit(3, [8], kg: 75),
      ]),
      (previous: 75.0, visit: 3),
    );
  });

  test('只在同重同目标的最后一组前提示可达的总次数', () {
    final last = visit(1, [8, 7, 6]);
    String? hint(List<TrainingSet> rows, {List<TrainingSet>? old}) =>
        repFeedback(old ?? last, rows, 3, options);
    expect(hint(visit(2, [8, 8])), contains('第 3 组做 6 次'));
    expect(hint(visit(2, [8, 8, 6])), contains('共 22 次，比上次多 1 次'));
    for (final current in [
      visit(2, [8]),
      visit(2, [8, 8, 6]),
      visit(2, [8, 8], goal: 4),
      visit(2, [8, 8], kg: 65),
      visit(2, [3, 3]),
      visit(2, [12, 12]),
      [
        ...visit(2, [8], kg: 40),
        ...visit(2, [8]),
      ],
    ]) {
      expect(hint(current), isNot(contains('超过')));
    }
    expect(
      hint(visit(2, [8, 8]), old: visit(1, [8, 7, 6], goal: 4)),
      isNot(contains('超过')),
    );
  });

  Future<void> checkInsight(
    WidgetTester t,
    String text,
    Matcher matcher,
  ) async {
    await tap(t, find.text('今日训练'));
    expect(find.byTooltip(RegExp(RegExp.escape(text))), matcher);
    Navigator.of(t.element(find.byType(BottomSheet))).pop();
    await t.pumpAndSettle();
  }

  testWidgets('保存失败不庆祝，成功仅一次，手调和重建不重放，删除末组还原', (t) async {
    final log = _Log()
      ..rows = visit(1, [12, 12, 12]).reversed.toList()
      ..fail = true;
    final calls = impacts(t);
    await open(t, log);
    await checkInsight(t, '70 → 75 kg', findsOneWidget);
    await tap(t, find.byTooltip('减少重量'));
    await checkInsight(t, '可以试试', findsNothing);
    await tap(t, find.byTooltip('增加重量'));
    final save = find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 75 kg × 8 次'));
    await tap(t, save);
    expect(find.textContaining('未能保存'), findsOneWidget);
    await checkInsight(t, '个人重量新高', findsNothing);
    expect(calls, isEmpty);
    log.fail = false;
    await tap(t, save);
    await checkInsight(t, '第 2 次练这个动作，创下个人重量新高！', findsOneWidget);
    await tap(t, find.byTooltip('增加重量'));
    await checkInsight(t, '70 → 75 kg', findsOneWidget);
    await t.tap(find.text('今日训练'));
    await t.pumpAndSettle();
    await deleteLatestSetAndClose(t);
    expect(log.rows.length, 3);
    await checkInsight(t, '个人重量新高', findsNothing);
    expect(calls, ['HapticFeedbackType.mediumImpact']);
  });

  testWidgets('窄屏大字、磅和减少动态效果下可继续记组，换动作不重放', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final calls = impacts(t);
    final log = MemoryLog()
      ..rows = [
        ...visit(1, [12, 12, 12], goal: 1),
        ...visit(1, [8], name: '硬拉'),
      ];
    await open(
      t,
      log,
      options: const GymOptions(pounds: true),
      reduced: true,
      scale: 2,
    );
    await checkInsight(t, '154.3 → 165.3 lb', findsOneWidget);
    final save = find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 165.3 lb × 8 次'));
    await tap(t, save);
    await checkInsight(t, '个人重量新高', findsOneWidget);
    await checkInsight(t, '154.3 → 165.3 lb', findsOneWidget);
    expect(find.byTooltip('跳过休息'), findsOneWidget);
    await tap(t, find.text('今日训练'));
    expect(find.byTooltip('撤销上一组'), findsNothing);
    expect(find.text('结束训练').hitTestable(), findsOneWidget);
    Navigator.of(t.element(find.byType(BottomSheet))).pop();
    await t.pumpAndSettle();
    expect(find.text('下一个动作').hitTestable(), findsOneWidget);
    await tap(t, find.text('换动作'));
    await tap(t, find.widgetWithText(ActionChip, '硬拉'));
    await checkInsight(t, '个人重量新高', findsNothing);
    await tap(t, find.text('换动作'));
    await tap(t, find.widgetWithText(ActionChip, '深蹲'));
    await checkInsight(t, '个人重量新高', findsNothing);
    await tap(t, find.text('加练一组'));
    expect(log.rows.length, 5);
    await tap(t, save);
    expect(log.rows.length, 6);
    expect(calls, [
      'HapticFeedbackType.heavyImpact',
      'HapticFeedbackType.mediumImpact',
    ]);
    expect(t.takeException(), isNull);
  });

  testWidgets('上次 8/7/6，本场 8/8 后提示，调重或删除末组即消失', (t) async {
    final log = MemoryLog()..rows = visit(1, [8, 7, 6]).reversed.toList();
    await open(t, log);
    await tap(t, find.text('8'));
    final save = find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 70 kg × 8 次'));
    await tap(t, save);
    await tap(t, save);
    const hint = '第 3 组做 6 次';
    await checkInsight(t, hint, findsOneWidget);
    await tap(t, find.byTooltip('增加重量'));
    await checkInsight(t, hint, findsNothing);
    await tap(t, find.byTooltip('减少重量'));
    await t.tap(find.text('今日训练'));
    await t.pumpAndSettle();
    await deleteLatestSetAndClose(t);
    await checkInsight(t, hint, findsNothing);
  });
}
