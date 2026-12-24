import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/today_training_plan.dart';

void main() {
  test('当日多场不计场间空档，逐组按时间合并，排除跨日及未来', () {
    DateTime at(int h, int m) => DateTime(2026, 1, 1, h, m);
    final t = TodayTraining([
      TrainingSet('推', 99, 1, at(22, 0)),
      TrainingSet('推', 60, 8, at(19, 5), workout: 'eve'),
      TrainingSet('拉', 10, 8, at(19, 0), workout: 'eve'),
      TrainingSet(
        '推',
        55,
        7,
        at(8, 5),
        workout: at(8, 0).toIso8601String(),
        finished: at(8, 20),
      ),
      TrainingSet('推', 40, 10, at(-1, 45)),
    ], at(20, 0));
    expect(t.summary, '已练 2 项 · 3 组 · 约25m');
    expect(t.actual['推']!.map((s) => s.kg), [55, 60]);
    expect(t.metrics.sessions, 2);
  });
  test('计划重开可读，跨午夜清空，不写入实绩', () async {
    final dir = await Directory.systemTemp.createTemp('gym-plan-');
    addTearDown(() => dir.delete(recursive: true));
    final day = DateTime(2026, 12, 31, 23, 59);
    final log = TrainingLog(directory: dir);
    final store = TodayTrainingPlan(directory: dir);
    expect(await store.read(day), isEmpty);
    await store.save(day, {'推', '拉'});
    expect(await TodayTrainingPlan(directory: dir).read(day), {'推', '拉'});
    expect(await store.read(day.add(const Duration(minutes: 1))), isEmpty);
    await store.save(day, {'拉'}, removed: {'推'}, order: ['拉', '推']);
    final reopened = await TodayTrainingPlan(directory: dir).layout(day);
    expect(reopened.removed, {'推'});
    expect(reopened.names, {'拉'});
    expect(
      (await store.layout(day.add(const Duration(minutes: 1)))).removed,
      isEmpty,
    );
    expect(await log.read(), isEmpty);
  });
}
