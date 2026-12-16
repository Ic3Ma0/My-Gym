import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/today_exercise_tile.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';

void main() {
  final time = DateTime(2026, 12, 15, 9);
  const press = '平板杠铃卧推';
  testWidgets('连续同重合并显示，回到原重量另起一行，同值组仍能独立点选', (t) async {
    final rows = [
      80.0,
      80.0,
      75.0,
      80.0,
    ].map((kg) => TrainingSet(press, kg, 8, time, workout: 'v')).toList();
    final previous = TrainingSet(
      press,
      80,
      8,
      time,
      workout: 'old',
      targetSets: 1,
      finished: time,
    );
    final edits = <(TrainingSet, int, int)>[];
    int switches = 0, adds = 0;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TodayExerciseTile(
            name: press,
            current: false,
            goal: 3,
            completed: 4,
            sets: rows,
            earlier: [
              Workout('old', [previous]),
            ],
            ended: false,
            options: const GymOptions(),
            onSelect: () => switches++,
            onAdd: () => adds++,
            onEdit: (r, n, g) => edits.add((r, n, g)),
          ),
        ),
      ),
    );
    expect(find.text('80 kg', findRichText: true), findsNWidgets(3));
    expect(find.text('75 kg', findRichText: true), findsOneWidget);
    expect(find.text('本场 3 组完成 · 加练 1 组'), findsOneWidget);
    for (final index in [1, 0, 3, 2]) {
      final cell = find.bySemanticsLabel(RegExp('本场，第${index + 1}组，'));
      expect(t.getSize(cell), const Size(48, 48));
      await t.tap(cell);
      expect(edits.last, (rows[index], index + 1, 3));
    }
    await t.tap(find.bySemanticsLabel(RegExp('已结束，第1组，')));
    expect(edits.last, (previous, 1, 1));
    expect(edits, hasLength(5));
    await t.tap(find.byTooltip('补记一组'));
    expect(adds, 1);
    expect(switches, 0);
    await t.tap(find.text(press));
    expect(switches, 1);
  });

  testWidgets('窄屏大字多组换行，单只磅制及自重保留组序', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 480);
    addTearDown(t.view.reset);
    int edited = 0;
    Widget tile(String name, double kg) => TodayExerciseTile(
      name: name,
      current: true,
      goal: 3,
      completed: 24,
      sets: List.generate(
        24,
        (i) => TrainingSet(name, kg, 12, time, workout: 'v'),
      ),
      earlier: const [],
      ended: false,
      options: const GymOptions(pounds: true),
      onSelect: () {},
      onAdd: () {},
      onEdit: (r, n, g) => edited = n,
    );
    await t.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: Scaffold(
            body: SingleChildScrollView(
              child: Column(children: [tile('平板哑铃卧推', 45), tile('引体向上', 0)]),
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('lb/只', findRichText: true), findsOneWidget);
    expect(find.text('自重', findRichText: true), findsOneWidget);
    for (final weight in ['单只.* lb', '自重']) {
      final last = find.bySemanticsLabel(RegExp('第24组，$weight × 12 次'));
      await t.ensureVisible(last);
      await t.pumpAndSettle();
      await t.tap(last);
      expect(edited, 24);
      edited = 0;
    }
    expect(t.takeException(), isNull);
  });
}
