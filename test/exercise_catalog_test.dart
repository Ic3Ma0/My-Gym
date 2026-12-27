import 'package:forty_five_lb/exercise_library.dart';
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
  test('计划和历史合并时保留自定义器械，别名不重复，单只哑铃不变', () {
    const custom = Exercise('中文器械甲', '胸部', '自定义');
    final entries = exerciseChoices(
      ['中文器械甲', '中文器械乙', '坐姿推胸'],
      machines: [custom],
    );
    expect(entries.skip(catalog.length).map((e) => e.name), ['中文器械甲', '中文器械乙']);
    expect(entries[catalog.length], same(custom));
    expect(perDumbbell('上斜哑铃卧推'), isTrue);
  });

  test('固定 ID、名称与别名对应同一内置动作', () {
    expect(catalog.map((e) => e.stableId).toSet(), hasLength(catalog.length));
    for (final e in catalog) {
      expect(e.stableId, matches(r'^builtin[.][0-9]{3}$'));
      expect(exerciseById(e.stableId!), same(e));
      expect(resolveExercise(e.name), same(e));
      expect(e.details!.primaryMuscle, isNotEmpty);
      expect(e.equipmentSet, contains(e.equipment));
      for (final a in e.aliases) {
        expect(resolveExercise('  ${a.toUpperCase()} '), same(e));
        expect(matchesExercise(e, a, e.region, e.equipment), isTrue);
      }
    }
    expect(exerciseById('builtin.002')!.name, '上斜杠铃卧推');
    expect(exerciseById('builtin.011')!.details!.isUnilateral, isTrue);
    expect(exerciseById('builtin.055')!.name, '站姿提踵');
    expect(resolveExercise('旧名', id: 'builtin.001')!.name, '平板杠铃卧推');
    expect(resolveExercise('坐姿推胸', id: 'unknown')!.name, '坐姿器械推胸');
  });

  test('旧记录按名称读写，自定义中文、符号和类似 ID 的名字均保留', () {
    for (final name in [
      '自创甲',
      '自创乙',
      '🦾',
      'builtin.001',
      legacyBench,
      '上斜杠铃卧推',
    ]) {
      final data = {
        'exercise': name,
        'kg': 12.5,
        'reps': 8,
        'time': '2025-01-01T00:00:00.000Z',
      };
      final row = TrainingSet.fromJson(data);
      expect(row.toJson(), data);
      if (name != '上斜杠铃卧推') {
        expect(resolveExercise(name), isNull);
        expect(exerciseChoices([name]).last.stableId, isNull);
        expect(exerciseChoices([name]).last.name, name);
      }
    }
    expect(
      TrainingSet('Flat   Barbell Bench Press', 20, 8, DateTime(2025)).exercise,
      '平板杠铃卧推',
    );
  });
  test('部位、器械及关键词交集；旧名称与自定义动作不混入具体变式', () {
    final all = exerciseChoices(['Bench press', '卧推', '自创动作']);
    expect(all.where((e) => e.name == legacyBench).length, 1);
    expect(exerciseChoices([]).any((e) => e.name == legacyBench), isFalse);
    expect(
      all.where((e) => matchesExercise(e, '卧推', '胸部', '哑铃')).map((e) => e.name),
      ['平板哑铃卧推', '上斜哑铃卧推', '下斜哑铃卧推', '对握哑铃卧推', '单臂哑铃卧推'],
    );
    expect(all.any((e) => matchesExercise(e, '器械推胸', '胸部', '固定器械')), isTrue);
    expect(exerciseName(' 杠铃平板卧推 '), '平板杠铃卧推');
    expect(all.any((e) => matchesExercise(e, '自创', null, null)), isTrue);
  });
  testWidgets('动作库可搜索新变式，速记独立沿用重量，旧卧推保留', (t) async {
    final log = _Log();
    await t.pumpWidget(
      const MaterialApp(home: ExerciseLibrary.guides(figure: DemoFigure.male)),
    );
    await t.pumpAndSettle();
    Future<void> tap(Finder f) async {
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await t.enterText(find.byType(TextField), '上斜哑铃卧推');
    await t.pumpAndSettle();
    expect(find.widgetWithText(InkWell, '上斜哑铃卧推'), findsOneWidget);
    Future<void> train(String name) async {
      await t.pumpWidget(
        MaterialApp(
          home: TrainingPage(
            key: ValueKey(name),
            initialExercise: name,
            log: log,
            figure: DemoFigure.male,
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    await train('上斜哑铃卧推');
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
    await train(legacyBench);
    expect(
      find.bySemanticsLabel(RegExp('记下第 1 组 · 60 kg × 8 次')),
      findsOneWidget,
    );
    await train('上斜哑铃卧推');
    expect(
      find.bySemanticsLabel(RegExp('记下第 2 组 · 45 kg × 10 次')),
      findsOneWidget,
    );
    expect(log.rows.length, 3);
  });
}
