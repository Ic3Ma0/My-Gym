import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/navigation_home.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:forty_five_lb/week/history_undo.dart';
import 'package:material_ui/material_ui.dart';

import '../memory_training_stores.dart';

class _BlockedRename extends TrainingLog {
  _BlockedRename(Directory directory) : super(directory: directory);

  @override
  Future<void> stageEventRemoval(
    List<TrainingSet> original,
    Set<String> removed,
  ) async {
    await super.stageEventRemoval(original, removed);
    await Directory('${directory!.path}/training-sets-v1.json.tmp').create();
  }
}

// Inject events at actual durable boundaries, not after a frame count.
class _InterleavedLog extends TrainingLog {
  _InterleavedLog(Directory dir, this.afterWrite, {this.failCarrier = false})
    : super(directory: dir);
  final void Function(List<TrainingSet>) afterWrite;
  final bool failCarrier;

  @override
  Future<void> save(List<TrainingSet> sets) async {
    if (failCarrier &&
        sets.any((s) => s.eventId == 'late' && s.note.isNotEmpty)) {
      throw const FileSystemException('carrier write failed');
    }
    await super.save(sets);
    afterWrite(sets);
  }
}

void main() {
  const bench = '平板杠铃卧推';
  const options = GymOptions(pounds: true);
  final morning = DateTime(2026, 12, 22, 8);
  final evening = TrainingSet(
    bench,
    40,
    8,
    DateTime(2026, 12, 22, 18),
    workout: 'pm',
    note: '晚',
  );
  final old = TrainingSet(bench, 50, 8, morning, workout: 'am', note: '早');
  late Directory dir;
  late TrainingLog log;

  void event(String id, int hour, {String workout = 'am', double kg = 55}) {
    final inbox = Directory('${dir.path}/lock-sets')..createSync();
    final set = TrainingSet(
      bench,
      kg,
      8,
      DateTime(2026, 12, 22, hour),
      workout: workout,
      eventId: id,
    );
    File('${inbox.path}/$id.json').writeAsStringSync(jsonEncode(set.toJson()));
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('week-history-');
    log = TrainingLog(directory: dir);
    await log.save([evening, old]);
    event('native', 9);
  });
  tearDown(() => dir.delete(recursive: true));

  testWidgets('左滑仅删除早场，晚场磅制步进往返和两位小数重开不漂移', (t) async {
    // Advance fake frames until real file I/O has completed.
    Future<void> until(Finder f) async {
      for (var i = 0; i < 250 && f.evaluate().isEmpty; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 3)),
        );
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(f, findsOneWidget);
      await t.pumpAndSettle();
    }

    Finder value(String text) => find.text(text, findRichText: true);
    Future<void> open([GymOptions prefs = options]) async {
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(
        MaterialApp(
          theme: GymDesign.theme(),
          home: NavigationHome(
            figure: DemoFigure.male,
            onSaveFigure: (_) async {},
            currentTime: () => DateTime(2026, 12, 24, 15),
            log: TrainingLog(directory: dir),
            gymStore: MemoryGym()..options = prefs,
          ),
        ),
      );
      await t.tap(find.text('Week'));
      await until(find.text('自然周容量 · lb'));
      await t.tap(find.text('22'));
      await t.pumpAndSettle();
    }

    await open();
    expect(find.text(bench), findsNWidgets(2));
    await t.drag(find.text(bench).first, const Offset(-155, 0));
    await until(value('1 场'));
    final rows = await t.runAsync(() => log.read());
    expect(rows!.single.toJson(), evening.toJson());
    // Step sizes are in kg, as in quick logging. Only the label uses lb.
    const custom = GymOptions(pounds: true, steps: {bench: 2.25});
    for (final (prefs, kg, label) in [
      (options, 45.0, '99.21 lb'),
      (custom, 42.25, '93.15 lb'),
    ]) {
      await open(prefs);
      await t.tap(find.text(bench));
      await t.pumpAndSettle();
      expect(value('88.18 lb'), findsOneWidget);
      await t.tap(find.byTooltip('增加重量'));
      await until(value(label));
      expect((await t.runAsync(() => log.read()))!.single.kg, kg);
      await open(prefs);
      await t.tap(find.text(bench));
      await t.pumpAndSettle();
      expect(value(label), findsOneWidget);
      await t.tap(find.byTooltip('减少重量'));
      await until(value('88.18 lb'));
      expect((await t.runAsync(() => log.read()))!.single.kg, 40);
    }
    await t.tap(value('88.18 lb'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '88.25');
    await t.tap(find.text('保存'));
    await until(value('88.25 lb'));
    await open();
    await t.tap(find.text(bench));
    await t.pumpAndSettle();
    await t.tap(value('88.25 lb'));
    await t.pumpAndSettle();
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      '88.25',
    );
    expect(
      (await t.runAsync(() => log.read()))!.single.kg,
      options.toKg(88.25),
    );
  });

  test('末次写入失败仍能重读原组和备注，旧快照不能覆盖更新', () async {
    final original = await log.read();
    await expectLater(
      _BlockedRename(dir).saveCorrection(original, [original.first]),
      throwsA(isA<FileSystemException>()),
    );
    final rows = await TrainingLog(directory: dir).read();
    expect(rows.map((s) => s.kg), [40, 55, 50]);
    expect(rows[1].note, '早');
    await Directory('${dir.path}/training-sets-v1.json.tmp').delete();
    await log.saveNote('am', '新备注');
    await expectLater(
      log.saveCorrection(original, [original.first]),
      throwsStateError,
    );
    expect((await log.read())[1].note, '新备注');
  });

  test('打开后到达的同场事件保留并继承备注，另一场不受影响', () async {
    final original = await log.read();
    event('later', 10);
    final saved = await log.saveCorrection(original, [original.first]);
    final rows = await TrainingLog(directory: dir).read();
    expect(saved.map((s) => s.toJson()), rows.map((s) => s.toJson()));
    expect(rows.first.toJson(), evening.toJson());
    expect(rows.last.eventId, 'later');
    expect(rows.last.note, '早');
    expect(rows, hasLength(2));
  });

  test('首阶段写入后收到同场组，最终写入又到两组，重开一致且不重复', () async {
    final original = await log.read();
    final writer = _InterleavedLog(dir, (sets) {
      if (sets.any((s) => s.eventId == 'native')) {
        event('later', 10, kg: 65);
      } else {
        event('another', 11, kg: 75);
        event('other', 19, workout: 'pm', kg: 85);
      }
    });
    final saved = await writer.saveCorrection(original, [original.first]);
    expect(saved.map((s) => s.kg), [85, 40, 75, 65]);
    expect(saved.map((s) => s.note), ['', '晚', '', '早']);
    final reopened = await TrainingLog(directory: dir).read();
    expect(reopened.map((s) => s.toJson()), saved.map((s) => s.toJson()));
    // Arrivals after completion are read by the next snapshot.
    event('after', 12, kg: 95);
    final fresh = await log.read();
    expect(fresh.map((s) => s.kg), [85, 40, 95, 75, 65]);
    expect(fresh.where((s) => s.note == '早'), hasLength(1));
    expect(fresh.where((s) => s.note == '晚'), hasLength(1));
  });

  for (final fail in [false, true]) {
    test('最后一次写入后才出现唯一继承组，补写期间继续到达 fail=$fail', () async {
      final original = await log.read();
      final writer = _InterleavedLog(dir, (sets) {
        if (sets.length == 1) event('late', 10, kg: 65);
        if (sets.any((s) => s.eventId == 'late')) event('burst', 11, kg: 75);
      }, failCarrier: fail);
      final next = [original.first];
      if (fail) {
        await expectLater(
          writer.saveCorrection(original, next),
          throwsA(isA<FileSystemException>()),
        );
        final restored = await TrainingLog(directory: dir).read();
        expect(restored.map((s) => s.kg), [40, 65, 55, 50]);
        expect(restored.where((s) => s.note == '早'), hasLength(1));
      }
      final saved = await (fail ? log : writer).saveCorrection(original, next);
      expect(saved.map((s) => s.kg), fail ? [40, 65] : [40, 75, 65]);
      expect(saved.last.note, '早');
      expect(saved.first.toJson(), evening.toJson());
      expect(
        (await TrainingLog(directory: dir).read()).map((s) => s.toJson()),
        saved.map((s) => s.toJson()),
      );
    });
  }

  test('写不出恢复副本则不提交删除', () async {
    final original = await log.read();
    await Directory('${dir.path}/training-sets-v1.json.correction.before')
        .create();
    await expectLater(
      log.saveCorrection(original, [original.first]),
      throwsA(isA<FileSystemException>()),
    );
    final rows = await log.read();
    expect(rows.map((s) => s.kg), [40, 55, 50]);
    expect(rows.where((s) => s.note == '早'), hasLength(1));
  });

  for (final unavailable in [false, true]) {
    test('持续阻断补写，副本暂时不可读=$unavailable，恢复、重复读取和重试', () async {
      final original = await log.read();
      final base = '${dir.path}/training-sets-v1.json';
      final journal = File('$base.correction');
      final copy = File('$base.correction.before');
      final tmp = Directory('$base.tmp');
      final writer = _InterleavedLog(dir, (sets) {
        if (sets.length != 1) return;
        expect(journal.existsSync(), isTrue);
        expect(copy.readAsStringSync(), contains('native'));
        tmp.createSync();
        if (unavailable) copy.renameSync('$base.offline');
        event('late', 10, kg: 65);
        event('other', 19, kg: 85, workout: 'pm');
      });
      await expectLater(
        writer.saveCorrection(original, [original.first]),
        throwsA(isA<FileSystemException>()),
      );
      expect(journal.existsSync(), unavailable);
      if (unavailable) {
        await expectLater(log.read(), throwsA(isA<FileSystemException>()));
        await expectLater(log.save([]), throwsA(isA<FileSystemException>()));
        await File('$base.offline').rename(copy.path);
      }
      final readers = await Future.wait([
        TrainingLog(directory: dir).read(),
        TrainingLog(directory: dir).read(),
      ]);
      for (final restored in [...readers, await log.read()]) {
        expect(restored.map((r) => r.kg), [85, 40, 65, 55, 50]);
        expect(restored.where((r) => r.note == '早'), hasLength(1));
        expect(restored[1].toJson(), evening.toJson());
        expect(journal.existsSync(), isFalse);
      }
      await tmp.delete();
      final saved = await log.saveCorrection(original, [original.first]);
      expect(saved.map((r) => r.kg), [85, 40, 65]);
      expect(saved.last.note, '早');
      // A stale backup without a live transaction is not a rollback request.
      await copy.writeAsString(
        jsonEncode(original.map((r) => r.toJson()).toList()),
      );
      event('native', 9);
      final fresh = await TrainingLog(directory: dir).read();
      expect(fresh.map((r) => r.toJson()), saved.map((r) => r.toJson()));
    });
  }

  test('主文件已被其他写入修改，不能用旧副本覆盖', () async {
    final original = await log.read();
    final file = File('${dir.path}/training-sets-v1.json');
    final changed = jsonEncode([evening.noted('并发更新').toJson()]);
    final writer = _InterleavedLog(dir, (sets) {
      if (sets.length == 1) file.writeAsStringSync(changed, flush: true);
    });
    await expectLater(
      writer.saveCorrection(original, [original.first]),
      throwsStateError,
    );
    await expectLater(log.read(), throwsStateError);
    expect(await file.readAsString(), changed);
    expect(
      File('${file.path}.correction.before').readAsStringSync(),
      contains('native'),
    );
  });
  test('撤销后重启只恢复一次，保留删除和撤销期间到达的原生组及备注', () async {
    final original = await log.read();
    final deletion = HistoryDeletion(original, original.skip(1).toList(), null);
    event('same', 10);
    final saved = await log.saveCorrection(original, deletion.apply(original));
    expect(saved.last.note, '早');
    expect(saved.last.eventId, 'same');
    event('more', 11);
    final restored = await log.saveCorrection(saved, deletion.restore(saved));
    expect(restored.map((s) => s.kg), [40, 55, 55, 55, 50]);
    expect(restored.map((s) => s.eventId), [
      null,
      'more',
      'same',
      'native',
      null,
    ]);
    expect(restored.where((s) => s.note == '早'), hasLength(1));
    final reopened = await TrainingLog(directory: dir).read();
    // read() places notes on the newest persisted set before reading the inbox.
    expect(reopened.where((s) => s.note == '早').single.eventId, 'same');
    expect(reopened.map((s) => s.eventId), restored.map((s) => s.eventId));
    expect(reopened.first.toJson(), evening.toJson());
    expect(reopened[3].time, original[1].time);
  });

  test('删除后重启不回填，撤销落盘失败保持已删除状态，可在原窗口重试', () async {
    final original = await log.read();
    final deletion = HistoryDeletion(original, original.skip(1).toList(), null);
    final saved = await log.saveCorrection(original, deletion.apply(original));
    final reopened = TrainingLog(directory: dir);
    expect((await reopened.read()).single.toJson(), evening.toJson());
    final tmp = await Directory('${dir.path}/training-sets-v1.json.tmp')
        .create();
    await expectLater(
      log.saveCorrection(saved, deletion.restore(saved)),
      throwsA(isA<FileSystemException>()),
    );
    expect((await reopened.read()).single.toJson(), evening.toJson());
    await tmp.delete();
    final restored = await log.saveCorrection(saved, deletion.restore(saved));
    expect(restored.map((s) => s.toJson()), original.map((s) => s.toJson()));
    // The restored inbox set now lives in the file and carries the visit note.
    expect(
      (await reopened.read()).map((s) => s.toJson()),
      [evening, original[1].noted('早'), old.noted('')].map((s) => s.toJson()),
    );
  });
  for (final partial in ['all', 'native', 'ordinary']) {
    test('外部写回 $partial 后重开，保留修改且重复撤销只补缺失组', () async {
      final original = await log.read();
      final deletion = HistoryDeletion(
        original,
        original.skip(1).toList(),
        null,
      );
      final saved = await log.saveCorrection(
        original,
        deletion.apply(original),
      );
      final other = TrainingLog(directory: dir);
      final extra = TrainingSet(bench, 72, 5, morning, workout: 'another');
      await other.save([
        evening,
        if (partial != 'ordinary') original[1].corrected(66, 7).noted('改过'),
        if (partial != 'native') old.corrected(52, 6).noted(''),
        extra,
      ]);
      await expectLater(
        log.saveCorrection(saved, deletion.restore(saved)),
        throwsStateError,
      );
      for (var i = 0; i < 2; i++) {
        final latest = await other.read();
        await log.saveCorrection(latest, deletion.restore(latest));
        final result = await TrainingLog(directory: dir).read();
        expect(result, hasLength(4));
        expect(
          result.where((s) => s.eventId == 'native').single.kg,
          partial == 'ordinary' ? 55 : 66,
        );
        expect(
          result.singleWhere((s) => s.workout == 'am' && s.eventId == null).kg,
          partial == 'native' ? 50 : 52,
        );
        expect(
          result.singleWhere((s) => s.workout == 'another').toJson(),
          extra.toJson(),
        );
        if (partial != 'ordinary') {
          expect(result.where((s) => s.note == '改过'), hasLength(1));
        }
      }
    });
  }

  test('普通组同一时间同重同次数，删除前存在的重复项不抵消撤销', () async {
    final twin = old.noted('');
    await log.save([evening, old, twin, TrainingSet.fromJson(twin.toJson())]);
    final original = await log.read();
    final deletion = HistoryDeletion(original, original.sublist(3), null);
    final saved = await log.saveCorrection(original, deletion.apply(original));
    expect(saved, hasLength(3));
    await log.save([...saved, twin.corrected(51, 9)]);
    final fresh = await log.read();
    await log.saveCorrection(fresh, deletion.restore(fresh));
    final rows = await TrainingLog(directory: dir).read();
    expect(rows.map((s) => s.kg), [40, 55, 50, 51, 50]);
    expect(
      deletion.restore(rows).map((s) => s.toJson()),
      rows.map((s) => s.toJson()),
    );
  });

  for (final note in ['', '新备注']) {
    test('删除后外部改备注为「$note」，重开后撤销尊重最新值', () async {
      final initial = await log.saveNote('am', '早');
      final deletion = HistoryDeletion(initial, [initial[1]], 1);
      final saved = await log.saveCorrection(initial, deletion.apply(initial));
      expect(saved.last.note, '早');
      final other = TrainingLog(directory: dir);
      await other.saveNote('am', note);
      await expectLater(
        log.saveCorrection(saved, deletion.restore(saved)),
        throwsStateError,
      );
      final fresh = await other.read();
      await log.saveCorrection(fresh, deletion.restore(fresh));
      final rows = await other.read();
      expect(rows.map((s) => s.note), ['晚', note, '']);
      expect(rows.map((s) => s.kg), [40, 55, 50]);
    });
  }

  test('撤销与同 ID 收件箱新版本冲突，旧内容不能覆盖新值', () async {
    final original = await log.read();
    event('conflict', 10, kg: 77);
    final stale = TrainingSet(
      bench,
      65,
      8,
      morning,
      workout: 'am',
      eventId: 'conflict',
    );
    await expectLater(
      log.saveCorrection(original, [stale, ...original]),
      throwsStateError,
    );
    expect(
      (await log.read()).singleWhere((s) => s.eventId == 'conflict').kg,
      77,
    );
  });

  test('事件循环未派发定时器时按实际耗时独立过期，跨日互不干扰', () {
    var elapsed = Duration.zero;
    final undo = HistoryUndo(elapsed: () => elapsed);
    addTearDown(undo.dispose);
    final a = HistoryDeletion([old], [old], 0);
    final b = HistoryDeletion([evening], [evening], 0);
    final tomorrow = TrainingSet(
      bench,
      10,
      1,
      morning.add(const Duration(days: 1)),
    );
    final c = HistoryDeletion([tomorrow], [tomorrow], 0);
    undo.remember(a);
    elapsed = const Duration(milliseconds: 1000);
    undo.remember(c);
    elapsed = const Duration(milliseconds: 4999);
    expect(undo.latest(a.day), a);
    undo.remember(b);
    undo.forget(b);
    expect(undo.latest(a.day), a);
    elapsed = const Duration(milliseconds: 5000);
    expect(undo.latest(a.day), isNull);
    expect(undo.latest(c.day), c);
    elapsed = const Duration(milliseconds: 6400);
    expect(undo.latest(c.day), isNull);
  });

  test('删除期间到达的新组继承备注后被清空，撤销仍保留空值', () async {
    final original = await log.read();
    final deletion = HistoryDeletion(original, original.skip(1).toList(), null);
    event('carrier', 10);
    final saved = await log.saveCorrection(original, deletion.apply(original));
    expect(saved.last.note, '早');
    final undo = HistoryUndo();
    addTearDown(undo.dispose);
    undo.remember(deletion, saved: saved);
    await TrainingLog(directory: dir).saveNote('am', '');
    final fresh = await log.read();
    await log.saveCorrection(fresh, undo.latest(deletion.day)!.restore(fresh));
    final rows = await log.read();
    expect(rows.map((s) => s.note), ['晚', '', '', '']);
    expect(rows.last.toJson(), old.noted('').toJson());
  });
}
