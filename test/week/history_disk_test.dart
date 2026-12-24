import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/navigation_home.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';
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

  void event(String id, int hour) {
    final inbox = Directory('${dir.path}/lock-sets')..createSync();
    final set = TrainingSet(
      bench,
      55,
      8,
      DateTime(2026, 12, 22, hour),
      workout: 'am',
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
    Future<void> open() async {
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(
        MaterialApp(
          theme: GymDesign.theme(),
          home: NavigationHome(
            figure: DemoFigure.male,
            onSaveFigure: (_) async {},
            currentTime: () => DateTime(2026, 12, 24, 15),
            log: TrainingLog(directory: dir),
            gymStore: MemoryGym()..options = options,
          ),
        ),
      );
      await t.tap(find.text('Week'));
      await until(find.text('本周容量 · lb'));
      await t.tap(find.text('22'));
      await t.pumpAndSettle();
    }

    await open();
    expect(find.text(bench), findsNWidgets(2));
    await t.drag(find.text(bench).first, const Offset(-155, 0));
    await until(value('1 场'));
    final rows = await t.runAsync(() => log.read());
    expect(rows!.single.toJson(), evening.toJson());
    await open();
    await t.tap(find.byTooltip('增加重量'));
    await until(value('93.18 lb'));
    await t.tap(find.byTooltip('减少重量'));
    await until(value('88.18 lb'));
    expect((await t.runAsync(() => log.read()))!.single.kg, 40);
    await t.tap(value('88.18 lb'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '88.25');
    await t.tap(find.text('保存'));
    await until(value('88.25 lb'));
    await open();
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
}
