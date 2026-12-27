import 'memory_training_stores.dart';

import 'package:forty_five_lb/system_workout.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/report_card.dart';
import 'package:forty_five_lb/session_report.dart';
import 'package:forty_five_lb/workout_duration.dart';
import 'package:forty_five_lb/home_dashboard.dart';
import 'package:forty_five_lb/gym_equipment.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/data_backup.dart';
import 'package:forty_five_lb/exercise_catalog.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:forty_five_lb/muscle_map.dart';
import 'package:forty_five_lb/training_overview.dart';
import 'package:forty_five_lb/home_overview.dart';
import 'package:forty_five_lb/week/day.dart';
import 'package:forty_five_lb/week/report.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final day = DateTime(2026, 12, 20);
  const personal = {'平板支撑': CustomMachine('肩部', 10, '')};
  const both = GymOptions(
    custom: {...personal, '平板支撑（内置）': CustomMachine('背部', 5, '')},
  );
  for (final options in [const GymOptions(custom: personal), both]) {
    test('同名自建 ${options.custom.length} 项与内置分别进入今日部位、上次部位与肌群', () {
      final all = options.choices([]);
      expect(all.length, 680 + options.custom.length);
      final e = all.singleWhere((e) => e.stableId == 'builtin.544');
      expect(options.unitFor(e.name), '秒');
      final rows = [
        TrainingSet(e.name, 0, 30, day, exerciseId: e.stableId, finished: day),
        for (final name in options.custom.keys)
          TrainingSet(name, 10, 8, day, finished: day),
      ];
      final data = TrainingOverview(rows, day, options);
      final counts = {
        TrainingFocus.core: 1,
        TrainingFocus.shoulders: 1,
        if (options == both) TrainingFocus.back: 1,
      };
      expect(data.todaySetsByFocus, counts);
      expect(HomeOverview(rows, day, data).lastFocus, counts.keys.toSet());
      expect(data.coverage, {
        Muscle.abs: 1.0,
        Muscle.shoulders: 1.0,
        if (options == both) Muscle.back: 1.0,
      });
      expect(
        TrainingSet.fromJson(rows.first.corrected(0, 35).toJson()).unit,
        '秒',
      );
    });
  }
  test('腿部覆盖内收与屈髋且不冒充股四头，支持额外器械过滤', () {
    final e = catalogEntry('哑铃相扑深蹲')!;
    final data = TrainingOverview([
      TrainingSet(e.name, 5, 8, day, exerciseId: e.stableId),
    ], day);
    expect(data.todaySetsByFocus, {TrainingFocus.legs: 1});
    expect(data.ranked({}, {TrainingFocus.legs}), contains(e));
    expect(data.coverage[Muscle.quads], isNot(1));
    expect(data.coverage, isNotEmpty);
    expect(matchesExercise(catalogEntry('弹力带杠铃后蹲')!, '', null, '杠铃'), isTrue);
  });
  for (final mixed in [false, true]) {
    testWidgets('月历计时与次数分尺 mixed=$mixed', (t) async {
      final rows = [
        TrainingSet('平板支撑', 0, 300, day, exerciseId: 'builtin.544'),
        if (mixed) TrainingSet('杠铃深蹲', 40, 8, day),
      ];
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (c) => TextButton(
                onPressed: () => showTrainingDay(
                  c,
                  day,
                  ReportHistory(rows, day, const GymOptions(), DemoFigure.male),
                ),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('go'));
      await t.pumpAndSettle();
      expect(find.text('0 kg'), findsNothing);
      expect(find.text('300 秒', findRichText: true), findsOneWidget);
      if (mixed) {
        expect(find.text('8 次', findRichText: true), findsOneWidget);
        expect(find.text('40 kg'), findsOneWidget);
      }
      for (final r in rows) {
        expect(
          t.getSize(find.byKey(ValueKey(('reps', r.exercise, 0)))).height,
          36,
        );
      }
      await t.tap(find.text('平板支撑'));
      await t.pumpAndSettle();
      expect(find.text('300 秒', findRichText: true), findsNWidgets(2));
    });
  }
  test('ac571e1 原始备份含两种同名自建，往返保留逆序计划及纠错身份', () async {
    final encoded = File('test/fixtures/catalog_legacy.json')
        .readAsStringSync();
    final old = GymBackup.decode(encoded);
    expect(old.rows.length, 58);
    final d = await Directory.systemTemp.createTemp('gym-legacy');
    addTearDown(() => d.delete(recursive: true));
    final store = BackupStore(TrainingLog(directory: d), d);
    await store.apply(
      BackupPreview(await store.snapshot(), old),
      restore: true,
    );
    expect((await store.snapshot()).encode(), encoded);
    final e = old.options
        .choices([])
        .singleWhere((e) => e.stableId == 'builtin.544');
    final set = TrainingSet(
      e.name,
      0,
      30,
      day,
      exerciseId: e.stableId,
      finished: day,
    ).corrected(0, 35);
    await store.log.save([set, ...old.rows]);
    final backup = GymBackup.decode((await store.snapshot()).encode());
    expect(backup.plan, old.plan);
    expect(
      backup.rows.singleWhere((r) => r.exerciseId == 'builtin.544').summary,
      '35 秒',
    );
    expect(
      backup.rows
          .where((s) => both.custom.containsKey(s.exercise))
          .map((s) => s.unit),
      ['次', '次'],
    );
  });

  testWidgets('锁屏只为按次内置附带 ID，测量禁止快捷组', (t) async {
    final messages = <Map>[];
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(workoutChannel, (call) async {
      if (call.method == 'lock') messages.add(call.arguments as Map);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(workoutChannel, null));
    final collision = GymOptions(
      lockLog: true,
      custom: {...both.custom, '暂停杠铃深蹲': const CustomMachine('肩部', 11, '')},
    );
    for (final (name, options) in [
      ('暂停杠铃深蹲', GymOptions(custom: both.custom, lockLog: true)),
      ('暂停杠铃深蹲（内置）', collision),
      ('暂停杠铃深蹲', collision),
      ('平板支撑', collision),
      ('平板支撑（内置 2）', collision),
    ]) {
      await t.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: TrainingPage(
            log: MemoryLog(),
            options: options,
            initialExercise: name,
            figure: DemoFigure.male,
          ),
        ),
      );
      await t.pumpAndSettle();
      t
          .state<TrainingPageState>(find.byType(TrainingPage))
          .didChangeAppLifecycleState(AppLifecycleState.paused);
      await t.pump();
    }
    expect(messages.map((m) => m['exercise']), [
      '暂停杠铃深蹲',
      '暂停杠铃深蹲（内置）',
      '暂停杠铃深蹲',
      '平板支撑',
    ]);
    expect(messages.first['exerciseId'], 'builtin.058');
    expect(messages[1]['exerciseId'], 'builtin.058');
    expect(messages[2].containsKey('exerciseId'), isFalse);
    expect(messages.last.containsKey('exerciseId'), isFalse);
  });
  testWidgets('负重行走分享保留距离，Home 逐项解析新增器械图', (t) async {
    final e = catalogEntry('哑铃农夫行走')!;
    final rows = [TrainingSet(e.name, 12, 27, day, exerciseId: e.stableId)];
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ReportCard(
              date: day,
              timing: WorkoutDuration(Workout.group(rows)),
              reports: [LiftReport(rows, [], true, null)],
              sets: rows,
              options: const GymOptions(),
              figure: DemoFigure.male,
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('× 27 米'), findsOneWidget);
    final data = TrainingOverview(rows, day);
    final home = HomeDashboard(
      header: const SizedBox(),
      home: HomeOverview(rows, day, data),
      rows: rows,
      data: data,
      figure: DemoFigure.male,
      onTrain: null,
      onWeek: () {},
    );
    final c = t.element(find.byType(Scaffold));
    var count = 0;
    for (final item in expandedCatalog) {
      final key = equipmentImage(item);
      if (key == null || File('assets/equipment-clay/$key.png').existsSync()) {
        continue;
      }
      final art = home.equipment(c, item.name, 120) as Image;
      expect(File((art.image as AssetImage).assetName).existsSync(), isTrue);
      count++;
    }
    expect(count, 194);
  });
}
