import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_sets.dart';
import 'package:forty_five_lb/pose_demo.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_overview.dart';

class _Bars extends Fake implements Canvas {
  final bars = <Rect>[];

  @override
  void drawRRect(RRect rect, Paint paint) => bars.add(rect.outerRect);
}

void main() {
  final now = DateTime(2026, 12, 14, 12);
  Future<void> show(WidgetTester t, List<TrainingSet> sets) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              FloorSets(
                data: TrainingOverview(sets, now),
                figure: DemoFigure.female,
              ),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('七个动作默认都可见，重复三组只显示一个摘要，逐项展开和收起', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    const names = ['平板杠铃卧推', '高位下拉', '哑铃弯举', '杠铃深蹲', '绳索下压', '卷腹', '自定义动作'];
    await show(t, [
      for (var i = 0; i < 3; i++) TrainingSet(names.first, 80, 5, now),
      for (final name in names.skip(1)) TrainingSet(name, 10, 8, now),
    ]);
    for (final name in names) {
      expect(find.text(name).hitTestable(), findsOneWidget);
    }
    expect(
      t.getSize(find.byType(FloorSets)).height,
      lessThanOrEqualTo(7 * 60 + 10),
    );
    expect(
      find.image(
        AssetImage(exerciseThumbnail(names.first, DemoFigure.female)!),
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.fitness_center_rounded), findsWidgets);
    expect(find.text('80 kg × 5 次'), findsOneWidget);
    expect(find.text('3 组'), findsOneWidget);
    expect(find.text('第 1 组'), findsNothing);
    await t.tap(find.text(names.first));
    await t.pumpAndSettle();
    for (var n = 1; n <= 3; n++) {
      expect(find.bySemanticsLabel('第$n组，80 kg × 5 次'), findsOneWidget);
    }
    await t.tap(find.text(names[1]));
    await t.pumpAndSettle();
    expect(find.text('第 1 组'), findsOneWidget);
    expect(find.bySemanticsLabel('第1组，10 kg × 8 次'), findsOneWidget);
    expect(find.text('80 kg × 5 次'), findsOneWidget);
    await t.tap(find.text(names[1]));
    await t.pumpAndSettle();
    expect(find.text('第 1 组'), findsNothing);
  });

  testWidgets('变重标出末组，柱高按真实次数从左到右排列，更新后重绘', (t) async {
    TrainingSet set(double kg, int reps) =>
        TrainingSet('平板杠铃卧推', kg, reps, now);
    final rows = [set(80, 5), set(70, 5)];
    await show(t, rows);
    expect(find.text('末组 80 kg × 5 次'), findsOneWidget);
    await show(t, [set(80, 10), ...rows]);
    expect(find.text('末组 80 kg × 10 次'), findsOneWidget);
    final chart = t
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.byType(FloorSets),
            matching: find.byType(CustomPaint),
          ),
        )
        .singleWhere((p) => p.size == const Size(36, 18));
    final canvas = _Bars();
    chart.painter!.paint(canvas, chart.size);
    expect(canvas.bars.map((r) => r.height), [9, 9, 18]);
    expect(canvas.bars.map((r) => r.left), isSorted<num>());
    await t.tap(find.text('平板杠铃卧推'));
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('第1组，70 kg × 5 次'), findsOneWidget);
    expect(find.bySemanticsLabel('第2组，80 kg × 5 次'), findsOneWidget);
    expect(find.bySemanticsLabel('第3组，80 kg × 10 次'), findsOneWidget);
  });

  testWidgets('窄屏长动作名与大量组数仍能查看完整明细', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 740));
    addTearDown(() => t.binding.setSurfaceSize(null));
    t.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    const name = '自定义坐姿单臂器械推举动作';
    await show(t, List.generate(45, (i) => TrainingSet(name, 55, 8, now)));
    expect(t.widget<Text>(find.text(name)).maxLines, 2);
    await t.tap(find.text('45 组'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('第 45 组'));
    await t.pumpAndSettle();
    expect(find.text('第 45 组').hitTestable(), findsOneWidget);
  });
}
