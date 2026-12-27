import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/home_dashboard.dart';
import 'package:forty_five_lb/home_overview.dart';
import 'package:forty_five_lb/navigation_home.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_overview.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';

void main() {
  const name = '平板杠铃卧推';
  final now = DateTime(2026, 12, 26, 12);
  List<TrainingSet> visit(
    List<int> reps, {
    int day = 26,
    double kg = 20,
    int goal = 3,
  }) => [
    for (final (i, r) in reps.indexed)
      TrainingSet(
        name,
        kg,
        r,
        DateTime(2026, 12, day, 10, i),
        workout: 'lift-$day',
        finished: DateTime(2026, 12, day, 11),
        targetSets: goal,
      ),
  ];

  testWidgets('Week 改次、删组后，Home 与成绩单同步更新', (t) async {
    await t.binding.setSurfaceSize(const Size(393, 851));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final log = MemoryLog()..rows = visit([9, 8, 8]).reversed.toList();
    await t.pumpWidget(
      MaterialApp(
        theme: GymDesign.theme(),
        home: NavigationHome(
          currentTime: () => now,
          log: log,
          gymStore: MemoryGym(),
          figure: DemoFigure.male,
          onSaveFigure: (_) async {},
        ),
      ),
    );
    await t.pumpAndSettle();
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    Future<void> verify(int done, String target) async {
      expect(find.text('12/20–12/26'), findsOneWidget);
      expect(find.text('加重进度 $done/36'), findsOneWidget);
      expect(find.text('下次 20 kg · 3 组 · $target'), findsOneWidget);
      expect(find.text('${done * 20} kg'), findsOneWidget);
      await tap(find.text('查看成绩单'));
      expect(find.text('下次     20 kg · 3 组 · $target'), findsOneWidget);
      await tap(find.text('完成'));
    }

    await verify(25, '争取合计 26 次');
    for (final delete in [false, true]) {
      await tap(find.text('Week'));
      await tap(find.text('26'));
      await tap(find.text(name));
      if (delete) {
        await t.drag(
          find.text('20 kg', findRichText: true).last,
          const Offset(-180, 0),
        );
        await t.pumpAndSettle();
        expect(log.rows, hasLength(2));
      } else {
        await tap(find.byTooltip('减少次数').first);
        expect(log.rows.map((s) => s.reps), [8, 8, 8]);
      }
      await tap(find.text('‹ 返回'));
      await tap(find.text('Home'));
      await verify(delete ? 16 : 24, delete ? '每组 8–12 次' : '争取合计 25 次');
    }
  });

  testWidgets('按工作重量逐组封顶，区分加练、加重、回调和无负重', (t) async {
    String? selected;
    Future<void> show(List<TrainingSet> rows) async {
      final data = TrainingOverview(rows, now);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: HomeDashboard(
                header: const Text('My Gym'),
                home: HomeOverview(rows, now, data),
                rows: rows,
                data: data,
                figure: DemoFigure.male,
                onTrain: () => fail('误触开始训练'),
                onWeek: () => fail('误入 Week'),
                onExercise: (name) => selected = name,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    await show([
      TrainingSet(name, 10, 12, DateTime(2026, 12, 26, 9), workout: 'lift-26'),
      ...visit([9, 8, 8]),
    ]);
    expect(find.text('加重进度 25/36'), findsOneWidget);
    expect(find.text('下次 20 kg · 3 组 · 争取合计 26 次'), findsOneWidget);
    await show(visit([15, 8, 8, 8]));
    expect(find.text('加重进度 36/48'), findsOneWidget);
    await t.tap(find.text('加重进度 36/48'));
    expect(selected, name);
    await show(visit([12, 12], goal: 2));
    expect(find.text('已达标 · 可加重'), findsOneWidget);
    expect(find.text('下次 25 kg · 2 组 · 每组 8–12 次'), findsOneWidget);
    await show([
      ...visit([5, 6]),
      ...visit([6, 7], day: 25),
    ]);
    expect(find.text('建议回调'), findsOneWidget);
    expect(find.text('下次 15 kg · 3 组 · 每组 8–12 次'), findsOneWidget);
    await show(visit([9, 8, 8], kg: 0));
    expect(find.textContaining('加重进度'), findsNothing);
    await show(visit([9, 8, 8], day: 19));
    expect(find.textContaining('下次'), findsNothing);
  });
}
