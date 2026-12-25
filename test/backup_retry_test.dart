import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/data_backup.dart';
import 'package:forty_five_lb/training_log.dart';

class _Retry extends BackupStore {
  _Retry(super.log, super.root, this.publish);
  final Future<void> Function() publish;

  @override
  Future<GymBackup> snapshot() async {
    final result = await super.snapshot();
    if (await File('${root.path}/restore.pending').exists()) {
      expect(
        await File('${root.path}/lock-sets/L.json.archived').exists(),
        isTrue,
      );
      await publish();
    }
    return result;
  }
}

void main() {
  late Directory root;
  File file(String name) => File('${root.path}/$name');
  BackupStore open() => BackupStore(TrainingLog(directory: root), root);
  final time = DateTime.utc(2023, 7, 4, 0, 24);
  TrainingSet event({int delay = 0, double kg = 24, String id = 'L'}) =>
      TrainingSet(
        '深蹲',
        kg,
        9,
        time.add(Duration(seconds: delay)),
        workout: 'D',
        eventId: id,
      );
  const path = 'lock-sets/L.json';
  Future<void> publish(TrainingSet row) async {
    final temp = file('lock-sets/${row.eventId}.tmp');
    await temp.writeAsString(jsonEncode(row), flush: true);
    await temp.rename(file('lock-sets/${row.eventId}.json').path);
  }

  late GymBackup empty, before;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('backup-retry-');
    await file(path).parent.create();
    empty = await open().snapshot();
    await open().log.save([
      TrainingSet(
        '深蹲',
        18,
        8,
        time.subtract(const Duration(minutes: 1)),
        workout: 'D',
        note: '原备注',
      ),
    ]);
    await publish(event());
    before = await open().snapshot();
  });
  tearDown(() => root.delete(recursive: true));

  for (final (label, retry) in [
    ('相同', event()),
    ('晚三秒', event(delay: 3)),
    ('重量冲突', event(kg: 90)),
  ]) {
    test('归档后同 ID 原子重试 $label，原件、备注与后续恢复', () async {
      final racing = _Retry(open().log, root, () => publish(retry));
      final identical = jsonEncode(event()) == jsonEncode(retry);
      await expectLater(
        racing.apply(BackupPreview(before, empty), restore: true),
        throwsA(
          identical
              ? isA<StateError>().having(
                  (e) => e.message,
                  'message',
                  contains('重新预览'),
                )
              : isA<RestoredEventConflict>(),
        ),
      );
      expect(await file('restore.pending').exists(), isFalse);
      expect(await open().hasPrevious(), isFalse);
      expect(await file(path).readAsString(), jsonEncode(retry));
      expect(await file('$path.archived').readAsString(), jsonEncode(event()));
      await open().recover();
      await open().recover();
      expect((await open().snapshot()).encode(), before.encode());
      final rows = await open().log.read();
      // An identical retry stays pending. Ordinary reads place notes
      // before appending pending events, unlike the backup snapshot.
      expect(
        rows.map((r) => (r.kg, r.note)),
        identical ? [(24, ''), (18, '原备注')] : [(24, '原备注'), (18, '')],
      );
      expect(rows.first.time.isAtSameMomentAs(time), isTrue);

      await open().apply(
        BackupPreview(await open().snapshot(), empty),
        restore: true,
      );
      expect(await open().log.read(), isEmpty);
      expect((await open().previous()).encode(), before.encode());
      final archives = await file(path).parent
          .list(recursive: true)
          .where((e) => e is File)
          .cast<File>()
          .asyncMap((f) => f.readAsString())
          .toList();
      expect(archives, contains(jsonEncode(event())));
      expect(archives, contains(jsonEncode(retry)));
      await open().apply(
        BackupPreview(await open().snapshot(), await open().previous()),
        restore: true,
      );
      expect((await open().snapshot()).encode(), before.encode());
    });
  }

  test('冷启动从空占位文件继续回滚，归档原件逐字节还原', () async {
    const history = 'training-sets-v1.json';
    await file('restore.manifest').writeAsString(jsonEncode([history, path]));
    await file('restore.pending').writeAsString(before.encode());
    await file(path).rename(file('$path.archived').path);
    await file(path).create(exclusive: true);
    await open().recover();
    await open().recover();
    expect(await file(path).readAsString(), jsonEncode(event()));
    expect((await open().snapshot()).encode(), before.encode());
    expect(await file('restore.pending').exists(), isFalse);
  });

  test('旧事务冷启动，回滚写入中断保留事务，重入不重复，另一个新事件保留', () async {
    const history = 'training-sets-v1.json';
    await file('restore.manifest').writeAsString(jsonEncode([history, path]));
    await file('restore.pending').writeAsString(before.encode());
    await file(history).rename(file('$history.rollback').path);
    await file(history).writeAsString('[]');
    await file(path).rename(file('$path.archived').path);
    await publish(event(delay: 3));
    await publish(event(id: 'new', kg: 35, delay: 10));
    final block = await Directory(file('$history.importing').path).create();
    await expectLater(open().recover(), throwsA(isA<FileSystemException>()));
    expect(await file('restore.pending').readAsString(), before.encode());
    expect(await file('$path.archived').readAsString(), jsonEncode(event()));
    await block.rename('${block.path}.aside');
    await expectLater(open().recover(), throwsA(isA<RestoredEventConflict>()));
    await open().recover();
    expect(await file('restore.pending').exists(), isFalse);
    expect(await open().hasPrevious(), isFalse);
    final recovered = await open().snapshot();
    expect(recovered.rows.map((r) => (r.kg, r.note)), [
      (35, '原备注'),
      (24, ''),
      (18, ''),
    ]);
    expect(recovered.rows[1].time.isAtSameMomentAs(time), isTrue);
    expect(await file('lock-sets/new.json').exists(), isTrue);
  });
}
