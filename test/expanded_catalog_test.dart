import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/exercise_catalog.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/gym_equipment.dart';

void main() {
  test('全目录保留原 ID，中文名、原文与上游标识都可检索', () {
    final items = File('tools/catalog/exercises.tsv').readAsLinesSync().skip(1);
    expect(items.length, 680);
    expect(catalog.length, 680);
    expect(catalog.map((e) => e.name).toSet().length, 680);
    for (final line in items) {
      final fields = line.split('\t');
      final e = catalogEntry(fields[1])!;
      expect(matchesExercise(e, fields[0], null, null), isTrue, reason: line);
      if (e.expanded && fields[2] != '同义合并') {
        expect(e.unit, fields[4]);
        expect(requiredEquipment(e), e.equipmentSet.where((v) => v != '自重'));
        expect(e.aliases.first, fields[0]);
        expect(exerciseById(e.stableId!), same(e));
      }
    }
  });
  test('旧同名器械与新增内置变式可独立选择，历史别名不改写', () {
    const options = GymOptions(
      custom: {
        '平板支撑': CustomMachine('肩部', 15, ''),
        'Dead Bug': CustomMachine('胸部', 10, ''),
      },
    );
    final choices = options.choices(['平板支撑', 'Dead Bug']);
    expect(choices.singleWhere((e) => e.name == '平板支撑').stableId, isNull);
    expect(choices.singleWhere((e) => e.name == '平板支撑（内置）').unit, '秒');
    expect(options.unitFor('平板支撑'), '次');
    expect(TrainingSet('Dead Bug', 10, 3, DateTime(2026)).exercise, 'Dead Bug');
  });
}
