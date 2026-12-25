import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/data_backup.dart';
import 'package:forty_five_lb/gym_equipment.dart';
import 'package:forty_five_lb/today_training_plan.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';

void main() {
  late Directory dir;
  late BackupStore store;
  late GymBackup empty;
  final day = DateTime(2023, 12, 1);
  final row = TrainingSet(
    '中文器械',
    20,
    9,
    day,
    workout: 'visit',
    exerciseId: 'custom-123',
    finished: day,
    targetSets: 4,
    note: ' =SUM(1,2)\n"备注"',
    supplemental: true,
  );
  File file(String name) => File('${dir.path}/$name');
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('gym-backup-');
    store = BackupStore(TrainingLog(directory: dir), dir);
    empty = await store.snapshot();
  });
  tearDown(() async => dir.delete(recursive: true));
  Future<GymBackup> fixture() async {
    await store.log.save([row]);
    await file('machine-123.img').writeAsBytes([1, 2, 3]);
    final gym = GymStore(directory: dir);
    await gym.saveExcluded({'哑铃'});
    await gym.saveOptions(
      const GymOptions(
        custom: {'中文器械': CustomMachine('胸部', 10, 'machine-123.img')},
        notes: {'中文器械': '@动作'},
        steps: {'中文器械': 2.5},
        pounds: true,
        lockLog: true,
        dayFocus: {1: TrainingFocus.back},
        floorSelection: {TrainingFocus.core},
      ),
    );
    await TodayTrainingPlan(directory: dir).save(day, {'中文器械'});
    await file('appearance.txt').writeAsString('dark');
    await file('demo-figure.txt').writeAsString('female');
    await file('bench-collapsed.txt').writeAsString('1');
    return store.snapshot();
  }

  test('手动顺序独立于安排，结束后的排序随备份恢复', () async {
    final plan = TodayTrainingPlan(directory: dir);
    await plan.save(
      day,
      {'推', '拉'},
      order: ['拉', '中文器械', '推'],
      removed: {'卧推'},
    );
    final reopened = await TodayTrainingPlan(directory: dir).layout(day);
    expect(reopened.names.toList(), ['推', '拉']);
    expect(reopened.sequence(['中文器械']).toList(), ['拉', '中文器械', '推']);
    expect(reopened.sequence([]).toList(), ['拉', '推']);
    expect((await plan.layout(DateTime(2023, 12, 2))).order, isEmpty);
    await store.log.save([row.ranked(1)]);
    final decoded = GymBackup.decode((await store.snapshot()).encode());
    expect(decoded.rows.single.corrected(10, 2).exerciseRank, 1);
    expect(decoded.plan!['order'], reopened.order);
    expect(decoded.plan!['removed'], ['卧推']);
  });

  test('跨目录完整恢复，重启一致，自动副本能恢复空状态，CSV 单位、转义、公式保护', () async {
    final backup = await fixture();
    final csv = backup.csv();
    expect(csv, startsWith('\ufeff时间'));
    expect(
      csv,
      contains('''"44.1","lb","9","' =SUM(1,2)
""备注""","'@动作"'''),
    );
    final target = await Directory('${dir.path}/target').create();
    final log = TrainingLog(directory: target);
    final other = BackupStore(log, target);
    await other.apply(
      BackupPreview(empty, GymBackup.decode(backup.encode())),
      restore: true,
    );
    final restored = await BackupStore(log, target).snapshot();
    expect(restored.encode(), backup.encode());
    expect(restored.rows.single.corrected(21, 8).exerciseId, 'custom-123');
    expect(await TodayTrainingPlan(directory: target).read(day), {'中文器械'});
    expect(
      await File(
        '${target.path}/${restored.options.custom.values.single.photo}',
      ).readAsBytes(),
      [1, 2, 3],
    );
    expect((await other.previous()).encode(), empty.encode());
    await other.apply(
      BackupPreview(restored, await other.previous()),
      restore: true,
    );
    expect((await other.snapshot()).encode(), empty.encode());
    expect((await other.previous()).encode(), backup.encode());
  });
  test('安全合并不覆盖偏好，重复导入幂等，修正过的同组保留本地', () async {
    final backup = await fixture();
    await store.apply(BackupPreview(backup, empty), restore: true);
    final p = BackupPreview(empty, backup);
    expect(p.added, 1);
    await store.apply(p, restore: false);
    final merged = await store.snapshot();
    expect(merged.options.pounds, isFalse);
    expect(merged.options.custom, contains('中文器械'));
    final again = BackupPreview(merged, backup);
    expect(again.duplicates, 1);
    await store.apply(again, restore: false);
    expect(await store.log.read(), hasLength(1));
    await store.log.save([row.corrected(21, 10)]);
    final conflict = BackupPreview(await store.snapshot(), backup);
    expect(conflict.conflicts, 1);
    await store.apply(conflict, restore: false);
    expect((await store.log.read()).single.kg, 21);
  });
  test('损坏、未知版本、外部路径及缺字段拒绝，用户文件不变', () async {
    final original = (await fixture()).encode();
    expect(
      () => GymBackup.decode(original.substring(1)),
      throwsFormatException,
    );
    expect(
      () =>
          GymBackup.decode(original.replaceFirst('"version":1', '"version":3')),
      throwsFormatException,
    );
    expect(
      () => GymBackup.decode(original.replaceFirst('备注', '改')),
      throwsFormatException,
    );
    for (final mutate in <void Function(Json)>[
      (d) => d['options']['custom']['中文器械']['photo'] = '../outside',
      (d) => d.remove('plan'),
      (d) => d['sets'][0]['reps'] = -1,
    ]) {
      final doc = jsonDecode(original);
      mutate(doc['data']);
      doc['sha256'] = sha256
          .convert(utf8.encode(jsonEncode(doc['data'])))
          .toString();
      expect(() => GymBackup.decode(jsonEncode(doc)), throwsFormatException);
    }
    expect((await store.snapshot()).encode(), original);
    expect(await store.hasPrevious(), isFalse);
  });
  test('确认前新增锁屏事件使预览失效，完整恢复和找回不复活或重复事件', () async {
    final original = await fixture();
    await Directory('${dir.path}/lock-sets').create();
    final lock = TrainingSet(
      '深蹲',
      20,
      5,
      day.subtract(const Duration(hours: 1)),
      eventId: 'abc',
    );
    await file('lock-sets/abc.json').writeAsString(jsonEncode(lock));
    await expectLater(
      store.apply(BackupPreview(original, empty), restore: true),
      throwsStateError,
    );
    final combined = await store.snapshot();
    expect(combined.rows, hasLength(2));
    await store.apply(BackupPreview(combined, empty), restore: true);
    expect(await store.log.read(), isEmpty);
    await store.apply(
      BackupPreview(empty, await store.previous()),
      restore: true,
    );
    expect((await store.snapshot()).encode(), combined.encode());
  });
  test('进行中拒绝覆盖，写入失败回滚，启动恢复可重复', () async {
    await store.log.save([
      TrainingSet('深蹲', 10, 4, DateTime.now(), workout: 'active'),
    ]);
    await expectLater(
      store.apply(BackupPreview(await store.snapshot(), empty), restore: true),
      throwsStateError,
    );
    final backup = await fixture();
    await Directory('${dir.path}/appearance.txt.importing').create();
    await expectLater(
      store.apply(BackupPreview(backup, empty), restore: true),
      throwsA(isA<FileSystemException>()),
    );
    expect((await store.snapshot()).encode(), backup.encode());
    expect(await store.hasPrevious(), isFalse);
    final names = dir
        .listSync()
        .whereType<File>()
        .map((e) => e.uri.pathSegments.last)
        .toList();
    await file('restore.manifest').writeAsString(jsonEncode(names));
    await file('restore.pending').writeAsString(backup.encode());
    await file('training-sets-v1.json')
        .rename(file('training-sets-v1.json.rollback').path);
    await file('training-sets-v1.json').writeAsString('[]');
    await store.recover();
    await store.recover();
    expect((await store.snapshot()).encode(), backup.encode());
  });
  // Exported by unmodified 8958397 with 55 kg saved and 65 kg in lock-sets.
  final legacy = File('test/fixtures/backup_pending_1_0_13.json');
  test('1.0.13 原始文件完整恢复，跨场同名备注独立，重开与重复导入一致', () async {
    final source = await legacy.readAsString();
    final raw = jsonDecode(source)['data']['sets'] as List;
    expect(raw[1].remove('note'), 'memo');
    raw[0]['note'] = 'memo';
    for (var i = 0; i < 2; i++) {
      final incoming = GymBackup.decode(source);
      expect(incoming.rows.map((r) => r.toJson()), raw);
      final opened = BackupStore(TrainingLog(directory: dir), dir);
      await opened.apply(
        BackupPreview(await opened.snapshot(), incoming),
        restore: true,
      );
      final reopened = TrainingLog(directory: dir);
      expect((await reopened.read()).map((r) => r.toJson()), raw);
      expect((await opened.previous()).rows, isEmpty);
    }
  });

  test('未合入的多组随 JSON 往返，原日志、收件箱、安排和偏好保留，失败可回滚', () async {
    final original = await fixture();
    final history = file('training-sets-v1.json');
    final before = await history.readAsBytes();
    await file('lock-sets/a.json').parent.create();
    for (final (id, kg) in [('a', 55), ('b', 65)]) {
      await file('lock-sets/$id.json').writeAsString(
        jsonEncode(
          TrainingSet(
            '中文器械',
            kg.toDouble(),
            7,
            day.add(Duration(minutes: kg)),
            workout: 'visit',
            eventId: id,
            exerciseId: row.exerciseId,
          ),
        ),
      );
    }
    final pending = await store.snapshot();
    final encoded = pending.encode();
    expect(await history.readAsBytes(), before);
    expect(pending.rows.map((r) => (r.kg, r.note, r.eventId)), [
      (65, row.note, 'b'),
      (55, '', 'a'),
      (20, '', null),
    ]);
    expect(pending.rows.last.toJson(), row.noted('').toJson());
    final target = await Directory('${dir.path}/target').create();
    final other = BackupStore(TrainingLog(directory: target), target);
    await other.apply(
      BackupPreview(await other.snapshot(), GymBackup.decode(encoded)),
      restore: true,
    );
    final reopened = await BackupStore(
      TrainingLog(directory: target),
      target,
    ).snapshot();
    expect(reopened.encode(), encoded);
    expect(reopened.plan, original.plan);
    expect(reopened.options.toJson(), original.options.toJson());

    await Directory('${dir.path}/appearance.txt.importing').create();
    await expectLater(
      store.apply(BackupPreview(pending, empty), restore: true),
      throwsA(isA<FileSystemException>()),
    );
    expect(await history.readAsBytes(), before);
    expect((await store.snapshot()).encode(), encoded);
    for (final id in ['a', 'b']) {
      expect(await file('lock-sets/$id.json').exists(), isTrue);
    }
    expect(await store.hasPrevious(), isFalse);
  });

  test('旧文件校验先于备注迁移，重算摘要也拒绝冲突、重复事件和非锁屏错位', () async {
    final source = await legacy.readAsString();
    expect(
      () => GymBackup.decode(source.replaceFirst('memo', 'edited')),
      throwsFormatException,
    );
    for (final mutate in <void Function(List)>[
      (rows) => rows[0]['note'] = 'other',
      (rows) => rows[0]['eventId'] = 'native',
      (rows) => rows[0].remove('eventId'),
      (rows) => rows[0]['extra'] = true,
      (rows) => rows[0]['reps'] = 0,
    ]) {
      final doc = jsonDecode(source);
      mutate(doc['data']['sets']);
      doc['sha256'] = sha256
          .convert(utf8.encode(jsonEncode(doc['data'])))
          .toString();
      expect(() => GymBackup.decode(jsonEncode(doc)), throwsFormatException);
    }
    expect(await dir.list().isEmpty, isTrue);
  });

  test('预览后同 ID 收件被日志去重也必须重新确认', () async {
    final backup = GymBackup.decode(await legacy.readAsString());
    await store.log.save(backup.rows);
    final local = await store.snapshot();
    final event = file('lock-sets/later.json');
    await event.parent.create();
    await event.writeAsString(jsonEncode(backup.rows.first.corrected(90, 2)));
    await expectLater(
      store.apply(BackupPreview(local, empty), restore: true),
      throwsStateError,
    );
    expect(await event.exists(), isTrue);
    expect(await store.hasPrevious(), isFalse);
  });

  test('写入后到达的锁屏组与导入 ID 重叠也回滚并保留两份收件', () async {
    await fixture();
    final incoming = GymBackup.decode(await legacy.readAsString());
    final old = file('lock-sets/local.json');
    await old.parent.create();
    await old.writeAsString(
      jsonEncode(TrainingSet('卧推', 40, 8, day, eventId: 'local')),
    );
    final local = await store.snapshot();
    final late = incoming.rows.first.corrected(90, 2).noted('');
    final racing = _LateEventStore(store.log, dir, late);
    await expectLater(
      racing.apply(BackupPreview(local, incoming), restore: true),
      throwsStateError,
    );
    expect(await old.exists(), isTrue);
    expect(
      jsonDecode(await file('lock-sets/later.json').readAsString()),
      late.toJson(),
    );
    expect((await store.log.read()).map((r) => r.kg), [90, 20, 40]);
    expect(await store.hasPrevious(), isFalse);
    expect(await file('restore.pending').exists(), isFalse);
  });
}

class _LateEventStore extends BackupStore {
  _LateEventStore(super.log, super.root, this.event);
  final TrainingSet event;

  @override
  Future<GymBackup> snapshot() async {
    if (await File('${root.path}/restore.pending').exists()) {
      await File('${root.path}/lock-sets/${event.eventId}.json')
          .writeAsString(jsonEncode(event));
    }
    return super.snapshot();
  }
}
