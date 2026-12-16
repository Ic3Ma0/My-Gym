import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/brand_theme.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/home_muscles.dart';
import 'package:forty_five_lb/muscle_map.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_overview.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final now = DateTime(2026, 12, 14, 12);
  Future<void> launch(
    WidgetTester t,
    DemoFigure figure,
    List<TrainingSet> rows, {
    bool pounds = false,
  }) async {
    await t.pumpWidget(
      MaterialApp(
        theme: buildBrandTheme(),
        home: Scaffold(
          body: Center(
            child: InkWell(
              onTap: () => fail('误入 Week'),
              child: HomeMuscles(
                rows: rows,
                data: TrainingOverview(rows, now, GymOptions(pounds: pounds)),
                figure: figure,
                height: 200,
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(BodyMap), findsOneWidget);
    expect(find.byType(ImageFiltered), findsNothing);
    expect(find.byType(AspectRatio), findsOneWidget);
    expect(t.widget<BodyMap>(find.byType(BodyMap)).frontOnly, isTrue);
    await t.tap(find.byType(AspectRatio));
    await t.pumpAndSettle();
    expect(find.byType(AspectRatio), findsNWidgets(2));
    expect(t.widget<BodyMap>(find.byType(BodyMap)).figure, figure);
  }

  Future<void> tap(WidgetTester t, bool back, double x, double y) async {
    final rect = t.getRect(find.byType(AspectRatio).at(back ? 1 : 0));
    await t.tapAt(rect.topLeft + Offset(rect.width * x, rect.height * y));
    await t.pumpAndSettle();
  }

  for (final figure in DemoFigure.values) {
    testWidgets('${figure.label}正反面及左右肌群可独立点开', (t) async {
      await launch(t, figure, []);
      for (final (back, x, y, m) in [
        (false, .40, .25, Muscle.chest),
        (false, .74, .22, Muscle.shoulders),
        (false, .24, .30, Muscle.biceps),
        (false, .55, .35, Muscle.abs),
        (false, .37, .57, Muscle.quads),
        (true, .40, .25, Muscle.back),
        (true, .26, .22, Muscle.shoulders),
        (true, .76, .30, Muscle.triceps),
        (true, .39, .47, Muscle.glutes),
        (true, .63, .57, Muscle.hamstrings),
        (true, .35, .76, Muscle.calves),
      ]) {
        await tap(t, back, x, y);
        expect(find.text('${m.label} · 近 7 天'), findsOneWidget);
        expect(find.text('近 7 天还没有练到这里'), findsOneWidget);
        await t.tap(find.byType(CloseButton).last);
        await t.pumpAndSettle();
      }
      await t.tap(find.byType(CloseButton));
      await t.pumpAndSettle();
      expect(find.byType(AspectRatio), findsOneWidget);
    });
  }
  testWidgets('主练与协同分开，日期按本地近七天，实际组不合并', (t) async {
    await launch(t, DemoFigure.female, [
      TrainingSet('平板杠铃卧推', 40, 7, DateTime(2026, 12, 8).toUtc()),
      TrainingSet('平板杠铃卧推', 45, 6, DateTime(2026, 12, 8, 1)),
      TrainingSet('绳索下压', 15, 10, now),
      TrainingSet('绳索下压', 99, 2, DateTime(2026, 12, 7, 23)),
      TrainingSet('绳索下压', 99, 3, DateTime(2026, 12, 14, 13)),
      TrainingSet('高位下拉', 99, 4, now),
    ]);
    expect(find.semantics.byLabel('肱三头肌，近 7 天覆盖 2 组'), findsOneWidget);
    await tap(t, true, .25, .30);
    for (final label in [
      '覆盖 2 组 · 目标 4 组',
      '主练',
      '协同',
      '平板杠铃卧推',
      '绳索下压',
      '12 月 8 日 · 2 组',
      '12 月 14 日 · 1 组',
      '40 kg × 7 次',
      '45 kg × 6 次',
      '15 kg × 10 次',
    ]) {
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text(label),
        ),
        findsOneWidget,
      );
    }
    expect(find.textContaining('99 kg'), findsNothing);
    expect(
      t.getTopLeft(find.text('绳索下压')).dy,
      lessThan(t.getTopLeft(find.text('平板杠铃卧推')).dy),
    );
  });
  testWidgets('背部达标和二头协同使用相同记录，沿用磅单位', (t) async {
    await launch(
      t,
      DemoFigure.male,
      List.generate(6, (i) => TrainingSet('高位下拉', 25, 8, now)),
      pounds: true,
    );
    await tap(t, false, .22, .30);
    expect(find.text('覆盖 3 组 · 目标 4 组'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(BottomSheet), matching: find.text('协同')),
      findsOneWidget,
    );
    expect(find.text('55.1 lb × 8 次'), findsNWidgets(6));
  });
}
