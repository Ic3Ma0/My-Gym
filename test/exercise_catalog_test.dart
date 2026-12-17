import 'memory_training_stores.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/exercise_catalog.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/training_page.dart';

class _Log extends TrainingLog {
  List<TrainingSet> rows = [
    TrainingSet('卧推', 60, 8, DateTime(2025)),
    TrainingSet('Bench press', 55, 8, DateTime(2024)),
  ];
  @override
  Future<List<TrainingSet>> read() async => rows;
  @override
  Future<void> save(List<TrainingSet> sets) async {
    rows = sets;
  }
}

void main() {
  test('部位、器械及关键词交集；旧名称与自定义动作不混入具体变式', () {
    final all = exerciseChoices(['Bench press', '卧推', '自创动作']);
    expect(all.where((e) => e.name == legacyBench).length, 1);
    expect(exerciseChoices([]).any((e) => e.name == legacyBench), isFalse);
    expect(
      all.where((e) => matchesExercise(e, '卧推', '胸部', '哑铃')).map((e) => e.name),
      ['平板哑铃卧推', '上斜哑铃卧推'],
    );
    expect(all.any((e) => matchesExercise(e, '器械推胸', '胸部', '固定器械')), isTrue);
    expect(exerciseName(' 杠铃平板卧推 '), '平板杠铃卧推');
    expect(all.any((e) => matchesExercise(e, '自创', null, null)), isTrue);
  });
  testWidgets('旧卧推留在最近动作，新变式不套用旧重量，保存后成为最近动作', (t) async {
    final log = _Log();
    await t.pumpWidget(
      MaterialApp(
        home: TrainingPage(
          log: log,
          gymStore: MemoryGym(),
          figure: DemoFigure.male,
        ),
      ),
    );
    await t.pumpAndSettle();
    Future<void> tap(Finder f) async {
      await t.tap(f);
      await t.pumpAndSettle();
    }

    expect(find.widgetWithText(ActionChip, legacyBench), findsOneWidget);
    await tap(find.text('全部动作'));
    await t.enterText(find.byType(TextField), '上斜哑铃卧推');
    await t.pumpAndSettle();
    await tap(find.text('上斜哑铃卧推').last);
    expect(
      find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 5 kg × 8 次')),
      findsOneWidget,
    );
    await tap(find.byTooltip('选择重量档位'));
    await tap(find.widgetWithText(ChoiceChip, '45'));
    await tap(find.widgetWithText(FilledButton, '10'));
    await t.tap(find.text('看指导'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('动作指导'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(log.rows.length, 2);
    await tap(find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 45 kg × 10 次')));
    expect(find.bySemanticsLabel('本场已完成 1 组，目标 3 组'), findsOneWidget);
    expect(log.rows.first.summary, '45 kg × 10 次');
    expect(log.rows.length, 3);
    expect(log.rows[1].kg, 60);
    expect(log.rows[2].exercise, legacyBench);
    await tap(find.text('换动作'));
    expect(
      t
          .widgetList<ActionChip>(find.byType(ActionChip))
          .map((c) => (c.label as Text).data),
      ['上斜哑铃卧推', legacyBench],
    );
  });
}
