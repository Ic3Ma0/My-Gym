import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/data_backup.dart';
import 'package:forty_five_lb/exercise_catalog.dart';
import 'package:forty_five_lb/gym_equipment.dart';
import 'package:forty_five_lb/session_report.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:material_ui/material_ui.dart';

class _Log extends TrainingLog {
  List<TrainingSet> rows = [];
  @override
  Future<List<TrainingSet>> read() async => rows;
  @override
  Future<void> save(List<TrainingSet> sets) async {
    rows = sets;
  }
}

void main() {
  test('全量记录逐条导出、恢复和修正保留身份，计时和测量不进入训练量', () async {
    final dir = await Directory.systemTemp.createTemp('catalog-test');
    addTearDown(() => dir.delete(recursive: true));
    final store = BackupStore(TrainingLog(directory: dir), dir);
    final empty = await store.snapshot();
    const options = GymOptions(
      custom: {
        '平板支撑': CustomMachine('肩部', 15, ''),
        'Dead Bug': CustomMachine('胸部', 10, ''),
      },
    );
    await GymStore(directory: dir).saveOptions(options);
    final choices = options.choices([]);
    final rows = [
      for (final (i, e) in choices.indexed)
        TrainingSet(
          e.name,
          e.supportsLoad ? 10 : 0,
          13,
          DateTime(2026, 1, 1).subtract(Duration(seconds: i)),
          exerciseId: e.expanded ? e.stableId : null,
        ),
    ];
    await store.log.save(rows);
    final original = await store.snapshot();
    final decoded = GymBackup.decode(original.encode());
    expect(decoded.rows.length, 682);
    expect(decoded.csv(), contains('记录单位'));
    expect(decoded.rows.map((r) => r.unit), choices.map((e) => e.unit));
    expect(
      loadVolume(decoded.rows),
      130 *
          rows
              .where((r) => !r.measured && r.kg > 0 && r.exercise != '辅助引体向上')
              .length,
    );
    for (final r in decoded.rows.where((r) => r.measured)) {
      expect(r.toJson().containsKey('reps'), isFalse);
      expect(r.corrected(0, 15).unit, r.unit);
      expect(
        () => TrainingSet.fromJson({...r.toJson(), 'measure': '次'}),
        throwsFormatException,
      );
    }
    await store.apply(BackupPreview(original, empty), restore: true);
    await store.apply(
      BackupPreview(await store.snapshot(), decoded),
      restore: true,
    );
    expect((await store.snapshot()).encode(), decoded.encode());
  });
  for (final (name, unit) in [
    ('平板支撑', '秒'),
    ('哑铃农夫行走', '米'),
    ('膝碰墙踝背屈测试', '厘米'),
    ('坐姿髋旋转活动度测试', '度'),
    ('相扑硬拉', '次'),
  ]) {
    testWidgets('$name 速记保留 $unit', (t) async {
      final log = _Log();
      await t.pumpWidget(
        MaterialApp(
          home: TrainingPage(
            initialExercise: name,
            log: log,
            figure: DemoFigure.female,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text(measureLabel(unit)), findsWidgets);
      final save = find.bySemanticsLabel(RegExp('记下第 1 组 .* $unit'));
      await t.tap(save);
      await t.pumpAndSettle();
      expect(log.rows.single.unit, unit);
      expect(log.rows.single.exerciseId, catalogEntry(name)!.stableId);
    });
  }
}
