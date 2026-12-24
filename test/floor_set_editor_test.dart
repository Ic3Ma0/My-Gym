import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_set_editor.dart';
import 'package:forty_five_lb/floor_progress_bar.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/rest_notification.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_overview.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

const curl = '杠铃弯举', row = '杠铃俯身划船';
List<TrainingSet> sample(DateTime now) => [
  for (final (i, name) in [
    '坐姿器械推胸',
    ...List.filled(4, '平板杠铃卧推'),
    ...List.filled(3, '上斜杠铃卧推'),
    curl,
    curl,
    row,
  ].indexed)
    TrainingSet(
      name,
      i == 0
          ? 25
          : i < 8
          ? 60
          : 20,
      i == 0 ? 10 : 8,
      now.subtract(Duration(microseconds: i)),
      workout: i < 9 ? 'current' : 'early',
      finished: i == 9 ? now : null,
    ),
];

class FailingLog extends MemoryLog {
  @override
  Future<void> save(List<TrainingSet> sets) async =>
      throw FileSystemException();
}

void main() {
  final day = DateTime(2026, 12, 17, 20, 42);
  test('12月17日五动作11组 → 三动作8组，跨日同名隔离、末组结束标记、重启', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final log = TrainingLog(directory: dir);
    final old = TrainingSet(curl, 30, 9, DateTime(2026, 12, 16));
    await log.save([...sample(day), old]);
    var rows = await log.read();
    for (final name in [curl, row]) {
      final data = TrainingOverview(rows, day);
      final targets = data.todayExercises[name]!;
      expect(
        () => removeTodayExercise(rows, targets, DateTime(2026, 12, 18)),
        throwsStateError,
      );
      final next = removeTodayExercise(rows, targets, day);
      rows = await log.saveCorrection(rows, next);
      if (name == curl) {
        expect(rows.firstWhere((s) => s.exercise == row).finished, day);
      }
    }
    final saved = await TrainingLog(directory: dir).read();
    final data = TrainingOverview(saved, day);
    expect(saved.last.toJson(), old.toJson());
    expect(data.todayExercises.map((k, v) => MapEntry(k, v.length)), {
      '坐姿器械推胸': 1,
      '平板杠铃卧推': 4,
      '上斜杠铃卧推': 3,
    });
    expect(data.todaySetsByFocus[TrainingFocus.chest], 8);
    expect(data.setsPerDay[data.today], 8);
    expect(Workout.active(saved, day)!.sets.last.exercise, '坐姿器械推胸');
  });

  test('并发修改与删除只有首次生效，不能覆盖已落盘的原生事件', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final log = TrainingLog(directory: dir);
    final rows = sample(day);
    await log.save(rows);
    final next = [rows.first.corrected(30, 7), ...rows.skip(1)];
    final first = log.saveCorrection(rows, next);
    await expectLater(TrainingLog(directory: dir).save([]), throwsStateError);
    await expectLater(log.saveCorrection(rows, []), throwsStateError);
    await first;
    expect((await log.read()).first.reps, 7);
    await log.save([
      ...next,
      TrainingSet(
        curl,
        10,
        8,
        day.subtract(const Duration(minutes: 2)),
        eventId: 'lock',
      ),
    ]);
    await expectLater(log.saveCorrection(next, []), throwsStateError);
    expect((await log.read()).last.eventId, 'lock');
  });

  test('只停止删除组对应的休息', () async {
    final now = DateTime.now();
    final rows = sample(now);
    await RestNotification.request('start', {
      'workout': 'current',
      'source': restSource(rows.first),
      'exercise': rows.first.exercise,
      'start': now.millisecondsSinceEpoch,
      'seconds': 90,
    });
    await cancelRemovedRest(rows.skip(1));
    expect(
      (await RestNotification.request('read'))?.exercise,
      rows.first.exercise,
    );
    await cancelRemovedRest([rows.first]);
    expect(await RestNotification.request('read'), isNull);
  });

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> launch(
    WidgetTester t,
    MemoryLog log, {
    bool dark = false,
  }) async {
    await t.binding.setSurfaceSize(
      dark ? const Size(320, 740) : const Size(390, 844),
    );
    addTearDown(() => t.binding.setSurfaceSize(null));
    if (dark) {
      t.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    }
    await t.pumpWidget(
      TrainingApp(
        log: log,
        initialMode: dark ? ThemeMode.dark : ThemeMode.light,
        gymStore: MemoryGym(),
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.text('Floor'));
    await tap(t, find.byType(FloorProgressBar));
  }

  Finder inCard(String name) =>
      find.descendant(of: find.byType(FloorEditor), matching: find.text(name));
  Future<void> swipe(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.drag(f, const Offset(-120, 0));
    await t.pumpAndSettle();
  }

  testWidgets('左滑后点击仅移除本场，保留同日此前场次并同步统计', (t) async {
    final log = MemoryLog()..rows = sample(DateTime.now());
    await launch(t, log);
    expect(find.text('5 个动作', findRichText: true), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && w.textSpan?.toPlainText() == '11 组',
      ),
      findsOneWidget,
    );
    expect(find.text('从今天移除'), findsNothing);
    await t.longPress(inCard(curl));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(log.rows, hasLength(11));
    await swipe(t, inCard(curl));
    expect(log.rows, hasLength(11));
    await tap(t, find.text('移除'));
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('撤销'), findsNothing);
    expect(log.rows, hasLength(10));
    expect(log.rows.where((r) => r.exercise == curl).single.workout, 'early');
    expect(inCard(curl), findsOneWidget);
    await swipe(t, inCard(row));
    expect(find.text('移除'), findsNothing);
    expect(inCard(row), findsOneWidget);
    await swipe(t, inCard('坐姿器械推胸'));
    await tap(t, find.text('移除'));
    expect(inCard('坐姿器械推胸'), findsNothing);
    expect(find.text('4 个动作', findRichText: true), findsOneWidget);
    expect(find.text('9 组', findRichText: true), findsOneWidget);
    expect(find.text('已练 9 组 · 4 个动作'), findsOneWidget);
  });
  testWidgets('深色窄屏大字编辑重量次数，直接删除、最后一组与返回', (t) async {
    final log = MemoryLog()..rows = [sample(DateTime.now()).first];
    await launch(t, log, dark: true);
    await tap(t, find.byTooltip('减少次数'));
    await tap(t, find.byTooltip('增加重量'));
    expect(log.rows.single.reps, 9);
    expect(log.rows.single.kg, greaterThan(25));
    await tap(t, find.byTooltip('删除坐姿器械推胸第1组'));
    expect(log.rows, isEmpty);
    expect(find.byType(FloorProgressBar), findsNothing);
    expect(find.textContaining('撤回'), findsNothing);
    await tap(t, find.text('返回动作列表'));
    expect(log.rows, isEmpty);
  });
  testWidgets('写入失败保留原记录', (t) async {
    final log = FailingLog()..rows = sample(DateTime.now());
    await launch(t, log);
    await swipe(t, inCard(curl));

    await tap(t, find.text('移除'));
    expect(find.textContaining('未能保存'), findsOneWidget);
    expect(log.rows, hasLength(11));
  });
}
