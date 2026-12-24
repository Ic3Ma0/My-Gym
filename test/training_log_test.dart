import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/floor_set_editor.dart';
import 'package:forty_five_lb/training_history.dart';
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
  test('已结束场次手排后补记再删原组，重启仍保留动作顺序', () async {
    const other = '引体向上';
    final now = day.add(const Duration(hours: 1));
    await log.save([
      TrainingSet(name, 60, 8, day, workout: 'am', finished: day).ranked(0),
      TrainingSet(
        other,
        0,
        6,
        day.subtract(const Duration(minutes: 1)),
        workout: 'am',
      ).ranked(1),
    ]);
    final rows = await log.read();
    expect(displayExercises(rows), orderedEquals([name, other]));
    final extra = supplement(
      name: name,
      kg: 55,
      reps: 9,
      goal: 3,
      visit: Workout.group(rows).single,
      currentId: 'pm',
      now: now,
    );
    final added = await log.saveCorrection(
      rows,
      SetCorrection.add(extra).apply(rows, now),
    );
    final original = added.singleWhere(
      (s) => s.exercise == name && !s.supplemental,
    );
    await log.saveCorrection(
      added,
      SetCorrection.delete(original).apply(added, now),
    );
    final saved = await TrainingLog(directory: dir).read();
    expect(displayExercises(saved), orderedEquals([name, other]));
    expect(saved.singleWhere((s) => s.supplemental).exerciseRank, 0);
    expect(Workout.group(saved).single.finished, isTrue);
  });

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
    final last = TrainingSet(
      name,
      40,
      9,
      day,
      workout: 'night',
      finished: day,
      note: '跨日',
    );
    final other = TrainingSet(name, 40, 9, day, workout: 'another');
    final rows = [other, last, old];
    final changed = SetCorrection.delete(last).apply(rows, day);
    expect(changed.first, same(other));
    expect(changed.last.finished, day);
    expect(changed.last.note, '跨日');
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

  test('场次备注持久化、编辑并可安全清空，旧记录仍可读取', () async {
    final start = day.subtract(const Duration(minutes: 10));
    final rows = [
      TrainingSet(name, 40, 8, start, workout: 'session'),
      TrainingSet(name, 42.5, 8, day, workout: 'session', finished: day),
    ];
    await log.save(rows);

    final saved = await log.saveNote('session', '  今天状态很好  ');
    expect(saved.first.note, '今天状态很好');
    expect((await TrainingLog(directory: dir).read()).first.note, '今天状态很好');
    expect((await log.saveNote('session', '调整握距')).first.note, '调整握距');
    await expectLater(
      log.saveCorrection(
        saved,
        SetCorrection.delete(saved.first).apply(saved, day),
      ),
      throwsStateError,
    );
    expect((await log.read()).first.note, '调整握距');
    final cleared = await log.saveNote('session', '   ');
    expect(cleared.every((row) => row.note.isEmpty), isTrue);
    expect(cleared.map((row) => row.summary), ['42.5 kg × 8 次', '40 kg × 8 次']);

    final legacy = jsonDecode(
      jsonEncode(rows.map((row) => row.toJson()).toList()),
    ) as List;
    expect(legacy.every((row) => !row.containsKey('note')), isTrue);
    expect((await TrainingLog(directory: dir).read()).length, 2);
  });

  test('场次备注随末组删除转移，修改与补组再删后重读，隔离同日另一场', () async {
    final now = day.add(const Duration(hours: 2));
    final other = TrainingSet(name, 60, 8, now, workout: 'pm', note: '下午');
    await log.save([
      other,
      TrainingSet(name, 40, 8, day, workout: 'am', finished: day),
      TrainingSet(
        '引体向上',
        0,
        6,
        day.subtract(const Duration(minutes: 2)),
        workout: 'am',
        eventId: 'original',
      ),
    ]);
    var rows = await log.saveNote('am', '上午');
    Future<void> correct(SetCorrection change) async {
      final next = change.apply(rows, now);
      await log.saveCorrection(rows, next);
      rows = await TrainingLog(directory: dir).read();
      expect(rows.first.toJson(), other.toJson());
    }

    await correct(SetCorrection.delete(rows[1]));
    expect(rows.last.note, '上午');
    expect(rows.last.finished, day);
    expect(rows.last.eventId, 'original');
    await correct(SetCorrection.edit(rows.last, 5, 7));
    expect(rows.last.note, '上午');
    final visit = Workout.group(rows).singleWhere((w) => w.id == 'am');
    final extra = supplement(
      name: name,
      kg: 45,
      reps: 8,
      goal: 3,
      visit: visit,
      currentId: 'pm',
      now: now,
    );
    await correct(SetCorrection.add(extra));
    expect(rows[1].supplemental, isTrue);
    expect(rows[1].note, '上午');
    expect(rows.last.note, isEmpty);
    rows = await log.saveNote('am', '调整握距');
    await correct(SetCorrection.delete(rows[1]));
    expect(Workout.group(rows).last.note, '调整握距');
    expect(rows.last.finished, day);
    expect(rows.last.summary, '5 kg × 7 次');
    await correct(SetCorrection.delete(rows.last));
    expect(rows, hasLength(1));
  });

  test('场次备注独立于结束标记，旧记录按本地日期隔离，清空后删除不恢复', () async {
    final yesterday = day.subtract(const Duration(days: 1));
    await log.save([
      TrainingSet(name, 40, 8, day),
      TrainingSet(name, 40, 8, day.subtract(const Duration(minutes: 1))),
      TrainingSet(name, 40, 8, day.subtract(const Duration(minutes: 2))),
      TrainingSet(name, 20, 8, yesterday, note: '昨天'),
    ]);
    final id = workoutKey((await log.read()).first);
    var rows = await log.saveNote(id, '今天');
    rows = await log.saveCorrection(
      rows,
      SetCorrection.delete(rows.first).apply(rows, day),
    );
    expect(rows.first.note, '今天');
    expect(rows.first.finished, isNull);
    rows = await log.saveNote(id, '  ');
    await log.saveCorrection(
      rows,
      SetCorrection.delete(rows.first).apply(rows, day),
    );
    final visits = Workout.group(await log.read());
    expect(visits.first.note, isNull);
    expect(visits.last.note, '昨天');
  });

  test('备注后继续速记同动作，整项移除保留同场其他动作的备注', () async {
    final first = TrainingSet('引体向上', 0, 8, day, workout: 'live');
    final before = TrainingSet(
      name,
      40,
      8,
      day.add(const Duration(minutes: 1)),
      workout: 'live',
      note: '握距',
    );
    final now = day.add(const Duration(minutes: 2));
    final last = TrainingSet(name, 40, 9, now, workout: 'live');
    final logged = [last, before, first];
    await log.save(logged);
    await log.saveCorrection(
      logged,
      SetCorrection.edit(last, 42, 9).apply(logged, now),
    );
    final rows = await log.read();
    final next = removeTodayExercise(
      rows,
      rows.where((s) => s.exercise == name).toList(),
      now,
    );
    await log.saveCorrection(rows, next);
    expect((await log.read()).single.note, '握距');
  });

  test('可用 Workout 对象保存场次备注，不误改其他场次', () async {
    final other = TrainingSet(name, 30, 10, day, workout: 'other');
    final current = TrainingSet(
      name,
      40,
      8,
      day.add(const Duration(minutes: 1)),
      workout: 'current',
    );
    await log.save([other, current]);
    final visit = Workout.group([other, current]).first;
    final changed = await log.saveWorkoutNote(visit, '主场记录');
    expect(changed.first.note, '主场记录');
    expect(changed.last.note, isEmpty);
  });
}
