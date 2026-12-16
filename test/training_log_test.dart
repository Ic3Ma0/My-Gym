import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/today_set_editor.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:forty_five_lb/today_training_plan.dart';

void main() {
  late Directory dir;
  late TrainingLog log;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('edit-log-');
    log = TrainingLog(directory: dir);
  });
  tearDown(() => dir.delete(recursive: true));
  final day = DateTime(2026, 4, 7, 16);
  const name = '高位下拉';
  test('截图11组，删同值中的一组变10，已结束场次补回11，修改中间组、重启', () async {
    final first = day.subtract(const Duration(minutes: 31));
    final start = first.toUtc().toIso8601String();
    final rows = [
      for (int i = 0; i < 11; i++)
        TrainingSet(
          i < 3
              ? '坐姿绳索划船'
              : i < 7
              ? name
              : '引体向上',
          i < 3
              ? 37
              : i < 7
              ? 60
              : 0,
          i == 5 ? 9 : 8,
          day.subtract(Duration(minutes: 1 + i * 3)),
          workout: start,
          finished: i == 0 ? day : null,
          targetSets: i < 3 ? 3 : 4,
        ),
    ];
    await log.save(rows);
    final initial = await log.read();
    expect(TodayTraining(initial, day).count, 11);
    final ten = await log.saveCorrection(
      initial,
      SetCorrection.delete(initial.first).apply(initial, day),
    );
    expect(ten.length, 10);
    expect(ten.first.time, initial[1].time);
    expect(ten.first.finished, day);
    expect(Workout.active(ten, day), isNull);
    expect(TodayTraining(ten, day).summary, '已练 3 项 · 10 组 · 31m');
    final extra = supplement(
      name: '坐姿绳索划船',
      kg: 37,
      reps: 12,
      goal: 3,
      visit: Workout.group(ten).single,
      currentId: 'next',
      now: day.add(const Duration(hours: 3)),
    );
    final eleven = await log.saveCorrection(
      ten,
      SetCorrection.add(extra).apply(ten, day.add(const Duration(hours: 3))),
    );
    expect(eleven.length, 11);
    expect(eleven.where((s) => s.finished != null), hasLength(1));
    final changed = await log.saveCorrection(
      eleven,
      SetCorrection.edit(eleven[5], 62.5, 11).apply(eleven, day),
    );
    final read = await TrainingLog(directory: dir).read();
    expect(read.map((r) => r.toJson()), changed.map((r) => r.toJson()));
    expect(read[5].time, initial[5].time);
    expect(read[5].workout, start);
    expect(read[5].targetSets, 4);
    expect(read[5].summary, '62.5 kg × 11 次');
    expect(read[4].summary, '60 kg × 8 次');
    expect(read.first.supplemental, isTrue);
    expect(TodayTraining(read, day).summary, '已练 3 项 · 11 组 · 31m');
    expect(Workout.active(read, day), isNull);
  });

  test('锁屏事件直接删除不复活，编辑保留标识，不动并发到达的另一事件', () async {
    final inbox = await Directory('${dir.path}/lock-sets').create();
    Future<File> event(String id) => File('${inbox.path}/$id.json')
        .writeAsString(
          jsonEncode(
            TrainingSet(name, 60, 8, day, workout: 'one', eventId: id).toJson(),
          ),
        );
    await event('a');
    final rows = await log.read();
    final b = await event('b');
    final next = await log.saveCorrection(
      rows,
      SetCorrection.delete(rows.single).apply(rows, day),
    );
    expect(next.single.eventId, 'b');
    expect(await b.exists(), isTrue);
    await event('a');
    final fresh = await TrainingLog(directory: dir).read();
    expect(fresh.single.eventId, 'b');
    final update = SetCorrection.edit(fresh.single, 63, 9).apply(fresh, day);
    await log.saveCorrection(fresh, update);
    await event('b');
    final edited = (await log.read()).single;
    expect(edited.eventId, 'b');
    expect(edited.summary, '63 kg × 9 次');
    await log.saveCorrection([edited], []);
    expect(await log.read(), isEmpty);
  });
  test('跨日末组删除仍结束原场，其他场次原样；不允许编辑昨日记录', () {
    final old = TrainingSet(
      name,
      40,
      9,
      day.subtract(const Duration(days: 1)),
      workout: 'night',
    );
    final last = TrainingSet(name, 40, 9, day, workout: 'night', finished: day);
    final other = TrainingSet(name, 40, 9, day, workout: 'another');
    final rows = [other, last, old];
    final changed = SetCorrection.delete(last).apply(rows, day);
    expect(changed.first, same(other));
    expect(changed.last.finished, day);
    expect(changed.last.time, old.time);
    expect(() => SetCorrection.delete(old).apply(rows, day), throwsStateError);
    expect(
      () =>
          SetCorrection.delete(last)
              .apply(rows, day.add(const Duration(days: 1))),
      throwsStateError,
    );
  });
  test('并发改动不被旧草稿覆盖', () async {
    final original = [TrainingSet(name, 10, 8, day)];
    await log.save([TrainingSet(name, 20, 8, day)]);
    await expectLater(log.saveCorrection(original, []), throwsStateError);
    expect((await log.read()).single.kg, 20);
  });
}
