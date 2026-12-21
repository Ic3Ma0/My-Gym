import 'memory_training_stores.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/training_log.dart';

import 'floor_e_motion_test.dart' show deleteLatestSetAndClose;

void main() {
  test('两次写入后，从新实例读回两组及各自的时间', () async {
    final dir = await Directory.systemTemp.createTemp('sets-test-');
    final log = TrainingLog(directory: dir);
    expect(await log.read(), isEmpty);
    final a = TrainingSet('卧推（未细分）', 42.5, 8, DateTime(2026, 1, 1));
    final b = TrainingSet('深蹲', 0, 12, DateTime(2026, 1, 2));
    await log.save([a]);
    await log.save([b, a]);
    final rows = await TrainingLog(directory: dir).read();
    expect(rows.map((s) => s.toJson()), [b.toJson(), a.toJson()]);
  });
  testWidgets('选择动作，沿用同动作数值，加减、连记和精准删除末组', (t) async {
    final bench = TrainingSet.fromJson({
      'exercise': 'Bench press',
      'kg': 42.5,
      'reps': 8,
      'time': '2026-01-01T12:00:00Z',
    });
    expect(bench.exercise, '卧推（未细分）');
    final squat = TrainingSet('深蹲', 80, 5, DateTime(2026, 1, 2));
    final log = MemoryLog()..rows = [squat, bench];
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
      if (f.hitTestable().evaluate().isEmpty) {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
      }
      await t.tap(f);
      await t.pumpAndSettle();
    }

    expect(find.text('最近练过'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Bench press'), findsNothing);
    expect(find.widgetWithText(ActionChip, '卧推（未细分）'), findsOneWidget);
    await tap(find.widgetWithText(ActionChip, '卧推（未细分）'));
    expect(
      find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 42.5 kg × 8 次')),
      findsOneWidget,
    );
    expect(find.text('看指导'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    await tap(find.byTooltip('增加重量'));
    await tap(find.byTooltip('减少次数'));
    final save = find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 47.5 kg × 7 次'));
    await tap(save);
    final first = log.rows.first;
    await tap(save);
    expect(log.rows.length, 4);
    await t.tap(find.text('今日训练'));
    await t.pumpAndSettle();
    await deleteLatestSetAndClose(t);
    expect(log.rows, [first, squat, bench]);
    await tap(find.text('换动作'));
    await tap(find.widgetWithText(ActionChip, '深蹲'));
    expect(
      find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 80 kg × 5 次')),
      findsOneWidget,
    );
    await tap(find.text('换动作'));
    expect(find.text('历史记录'), findsNothing);
    expect(find.text('2026-01-02'), findsNothing);
    expect(find.byType(ListTile), findsNothing);
    expect(log.rows, [first, squat, bench]);
  });
}
