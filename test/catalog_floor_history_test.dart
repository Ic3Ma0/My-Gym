import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/bench_motion/panel.dart';
import 'package:forty_five_lb/exercise_catalog.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/week/history_day.dart';
import 'package:forty_five_lb/week/report.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';

void main() {
  final day = DateTime(2026, 12, 25);
  const options = GymOptions();
  final plank = TrainingSet(
    '平板支撑',
    0,
    30,
    day,
    exerciseId: catalogEntry('平板支撑')!.stableId,
  );
  final reps = TrainingSet('俯卧撑', 0, 12, day);
  final bench = TrainingSet('平板杠铃卧推', 40, 8, day);
  for (final (rows, expected) in [
    ([plank, plank], ['60 秒']),
    ([reps, reps], ['24 次']),
    ([bench, plank, reps], ['320 kg', '30 秒', '12 次']),
  ]) {
    testWidgets('历史按记录单位汇总 $expected', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 568);
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                HistoryDay(
                  day: day,
                  history: ReportHistory(rows, day, options, DemoFigure.male),
                  source: rows,
                  amount: options.weight,
                  commit: (_, {deletion}) async {},
                ),
              ],
            ),
          ),
        ),
      );
      for (final text in expected) {
        expect(find.text(text, findRichText: true), findsWidgets);
      }
      expect(find.text('0 kg', findRichText: true), findsNothing);
    });
  }
  testWidgets('历史修改秒数同步重算，保留原动作身份', (t) async {
    var rows = [plank];
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, update) => ListView(
              children: [
                HistoryDay(
                  day: day,
                  history: ReportHistory(
                    rows,
                    day.add(const Duration(hours: 1)),
                    options,
                    DemoFigure.male,
                  ),
                  source: rows,
                  amount: options.weight,
                  commit: (updated, {deletion}) async {
                    update(() => rows = updated);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('平板支撑'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('增加时长（秒）'));
    await t.pumpAndSettle();
    expect(rows.single.exerciseId, plank.exerciseId);
    expect(rows.single.reps, 31);
    expect(find.text('31 秒', findRichText: true), findsWidgets);
    expect(find.text('30 秒', findRichText: true), findsNothing);
  });
  for (final dark in [false, true]) {
    testWidgets('无片收起，切换形象恢复，单击记组 dark=$dark', (t) async {
      final log = MemoryLog();
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      Future<void> show(String name, DemoFigure figure, bool demo) async {
        await t.pumpWidget(
          MaterialApp(
            theme: dark ? ThemeData.dark() : ThemeData.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(1.5)),
              child: child!,
            ),
            home: TrainingPage(
              key: ValueKey(name),
              initialExercise: name,
              log: log,
              figure: figure,
            ),
          ),
        );
        await t.pumpAndSettle();
        final panel = find.byType(BenchPanel);
        expect(
          t.widget<BenchPanel>(panel).preferences,
          demo ? isNotNull : isNull,
        );
        if (!demo) {
          expect(find.byTooltip('展开演示'), findsNothing);
          expect(find.byTooltip('收起演示'), findsNothing);
          expect(t.getSize(panel).height, lessThan(180));
          expect(
            find.bySemanticsLabel(RegExp('记下第 1 组 .*')).hitTestable(),
            findsOneWidget,
          );
        }
      }

      t.view.physicalSize = const Size(390, 844);
      await show('杠铃哈克深蹲', DemoFigure.male, false);
      for (final sex in [
        DemoFigure.female,
        DemoFigure.male,
        DemoFigure.female,
        DemoFigure.male,
      ]) {
        await show('哑铃相扑深蹲', sex, sex == DemoFigure.male);
        expect(
          find.byTooltip('收起演示'),
          sex == DemoFigure.male ? findsOneWidget : findsNothing,
        );
      }
      t.view.physicalSize = const Size(320, 568);
      await show('徒手深蹲伸腿起身', DemoFigure.male, false);
      await t.tap(find.bySemanticsLabel(RegExp('记下第 1 组 .*')));
      await t.pumpAndSettle();
      expect(log.rows.single.exercise, '徒手深蹲伸腿起身');
    });
  }
}
