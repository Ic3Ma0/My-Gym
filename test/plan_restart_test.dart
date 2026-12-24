import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/data_backup.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_progress_bar.dart';
import 'package:forty_five_lb/today_training_plan.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

const a = '平板杠铃卧推', b = '杠铃深蹲', c = '卷腹', d = '俯卧撑';
final day = DateTime(2026, 12, 24, 15);

class _FilePlan extends TodayTrainingPlan {
  _FilePlan(Directory root) : super(directory: root);
  bool fail = false;
  @override
  Future<void> save(
    DateTime day,
    Set<String> names, {
    List<String> order = const [],
    Set<String> removed = const {},
  }) async {
    if (fail && names.contains(a)) {
      throw const FileSystemException('compensation');
    }
    await super.save(day, names, order: order, removed: removed);
  }
}

class _Log extends TrainingLog {
  _Log(Directory root) : super(directory: root);
  bool fail = false, blockCleanup = false;
  @override
  Future<void> save(List<TrainingSet> sets) async {
    if (fail) throw const FileSystemException('log');
    await super.save(sets);
    if (blockCleanup) {
      await Directory('${directory!.path}/today-plan.json.tmp').create();
    }
  }
}

Future<void> verify(Directory dir, String state) async {
  final committed = state == 'success' || state == 'interrupted';
  final file = File('${dir.path}/today-plan.json');
  if (state == 'interrupted') {
    final staged = await file.readAsString();
    expect(staged, contains('pendingRemoval'));
    await expectLater(
      TrainingLog(directory: dir).todayPlan.layout(day),
      throwsA(isA<FileSystemException>()),
    );
    expect(await file.readAsString(), staged);
    await Directory('${dir.path}/today-plan.json.tmp').delete();
  }
  for (var i = 0; i < 2; i++) {
    final log = TrainingLog(directory: dir);
    final plan = await log.todayPlan.layout(day);
    final rows = await log.read();
    expect(rows.map((r) => r.exercise), committed ? [b] : [b, a]);
    expect(plan.names.toList(), switch (state) {
      'success' || 'interrupted' => [b, c],
      'conflict' => [b, c, d],
      _ => [a, b, c],
    });
    expect(plan.order, state == 'conflict' ? [d, c, b] : [b, a, c]);
    expect(plan.removed, committed ? {a} : <String>{});
    expect(await file.readAsString(), isNot(contains('pendingRemoval')));
  }
}

void main() {
  // Run twice with the same empty temporary GYM_RESTART_DIR and
  // --dart-define=GYM_RESTART_PHASE=write then =read to cross a process boundary.
  const states = ['failed', 'success', 'conflict', 'interrupted'];
  const path = String.fromEnvironment('GYM_RESTART_DIR');
  const phase = String.fromEnvironment('GYM_RESTART_PHASE');
  if (phase == 'read') {
    if (path.isEmpty) throw ArgumentError('Missing GYM_RESTART_DIR');
    test('新进程仅从磁盘恢复', () async {
      for (final state in states) {
        await verify(Directory('$path/$state'), state);
      }
    });
    return;
  }
  test('其他实例已提交对应记录删除，旧补偿不得复活安排', () async {
    final dir = await Directory.systemTemp.createTemp('gym-late-retry-');
    addTearDown(() => dir.delete(recursive: true));
    final log = TrainingLog(directory: dir);
    final store = log.todayPlan;
    final row = TrainingSet(a, 20, 8, day, workout: 'visit');
    await log.save([row]);
    await store.save(day, {a, b, c}, order: [b, a, c]);
    final change = PlanRemoval(
      await store.layout(day),
      const TodayArrangement({b, c}, [b, a, c], {a}),
      [row],
    );
    try {
      await change.write(store, day);
    } finally {
      await change.release();
    }
    await TrainingLog(directory: dir).save([]);
    await expectLater(
      change.write(store, day, rollback: true),
      throwsA(isA<PlanConflict>()),
    );
    expect((await store.layout(day)).matches(change.after), isTrue);
  });
  test('恢复写入失败保留磁盘凭据，备份重试不会导出内部字段', () async {
    final dir = await Directory.systemTemp.createTemp('gym-backup-retry-');
    addTearDown(() => dir.delete(recursive: true));
    final log = TrainingLog(directory: dir);
    final store = log.todayPlan;
    final row = TrainingSet(a, 20, 8, day, workout: 'visit');
    await log.save([row]);
    await store.save(day, {a, b, c}, order: [b, a, c]);
    final change = PlanRemoval(
      await store.layout(day),
      const TodayArrangement({b, c}, [b, a, c], {a}),
      [row],
    );
    try {
      await change.write(store, day);
    } finally {
      await change.release();
    }
    final block = await Directory('${dir.path}/today-plan.json.tmp').create();
    await expectLater(store.layout(day), throwsA(isA<FileSystemException>()));
    await block.delete();
    final backup = await BackupStore(log, dir).snapshot();
    expect(backup.plan, change.before.toJson(day));
    expect((await store.layout(day)).matches(change.before), isTrue);
  });
  for (final state in states) {
    testWidgets('真实文件移除及重开 $state', (t) async {
      late Directory dir;
      late _FilePlan plan;
      late _Log log;
      late List<TrainingSet> rows;
      await t.runAsync(() async {
        if (path.isNotEmpty) {
          expect(await Directory('$path/$state').exists(), isFalse);
        }
        dir = path.isEmpty
            ? await Directory.systemTemp.createTemp('gym-restart-')
            : await Directory('$path/$state').create();
        if (path.isEmpty) addTearDown(() => dir.delete(recursive: true));
        plan = _FilePlan(dir);
        log = _Log(dir);
        await plan.save(day, {a, b, c}, order: [b, a, c]);
        await log.save([
          TrainingSet(b, 30, 8, day, workout: 'visit'),
          TrainingSet(
            a,
            20,
            8,
            day.subtract(const Duration(minutes: 1)),
            workout: 'visit',
          ),
        ]);
        rows = await log.read();
        log.fail = plan.fail = state == 'failed' || state == 'conflict';
        log.blockCleanup = state == 'interrupted';
      });
      await t.runAsync(() async {
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: FloorEditor(
                rows: rows,
                now: day,
                currentTime: () => day,
                current: a,
                currentId: 'visit',
                log: log,
                store: plan,
                options: const GymOptions(),
                figure: DemoFigure.male,
                onSaved: (_) {},
                onSelect: (_) {},
              ),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await t.pumpAndSettle();
      expect(find.byTooltip('训练$c'), findsOneWidget);
      await t.runAsync(() async {
        await t.drag(find.byTooltip('训练$a'), const Offset(-120, 0));
        await Future<void>.delayed(const Duration(milliseconds: 500));
      });
      await t.pumpAndSettle();
      if (state == 'conflict') {
        await t.runAsync(() async {
          await TodayTrainingPlan(directory: dir)
              .save(day, {b, c, d}, order: [d, c, b]);
          log.fail = plan.fail = false;
          await t.tap(find.text('重试安排'));
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await t.pumpAndSettle();
        expect(find.byTooltip('训练$d'), findsOneWidget);
      }
      if (state == 'failed') expect(find.text('重试安排'), findsOneWidget);
      if (state == 'success') expect(find.byTooltip('训练$a'), findsNothing);
      if (phase != 'write') await t.runAsync(() => verify(dir, state));
    });
  }
}
