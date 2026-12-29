import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/home_dashboard.dart';
import 'package:forty_five_lb/home_overview.dart';
import 'package:forty_five_lb/home_target.dart';
import 'package:forty_five_lb/lift_progress.dart';
import 'package:forty_five_lb/session_report.dart';
import 'package:forty_five_lb/set_completion_feedback.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_overview.dart';
import 'package:forty_five_lb/week/history_day.dart';
import 'package:forty_five_lb/week/report.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'progress_visit_test.dart' show hit, mount;

const machine = '辅助引体向上';
const options = GymOptions();
final today = DateTime(2026, 12, 26);
final now = today.add(const Duration(hours: 14));

TrainingSet assist(
  int daysAgo,
  double kg, {
  int index = 0,
  int reps = 8,
  bool active = false,
}) {
  final day = today.subtract(Duration(days: daysAgo));
  return TrainingSet(
    machine,
    kg,
    reps,
    day.add(Duration(hours: 13, minutes: index)),
    workout: day.toIso8601String(),
    finished: active ? null : day.add(const Duration(hours: 13, minutes: 40)),
    targetSets: 3,
  );
}

void main() {
  test('辅助变少刷新记录，组内回升、追平及增加辅助不算突破或负重容量', () {
    final prior = [assist(2, 35), assist(2, 30, index: 1)];
    final current = [assist(0, 25), assist(0, 40, index: 1)];
    final all = [...prior, ...current];
    expect(weightBest(prior.last, [prior.first]), isNull);
    expect(weightBest(current.first, prior), (previous: 30.0, visit: 2));
    for (final kg in [25.0, 30.0, 40.0]) {
      expect(weightBest(assist(0, kg, index: 2), all), isNull);
    }
    final home = HomeOverview(all, now, TrainingOverview(all, now));
    expect(home.peaksByExercise[machine], [30, 25]);
    expect(home.records.single, (peak: current.first, previous: 30.0));
    expect(home.totalVolume, 0);
    expect(home.metrics.volume, 0);
    expect(home.sessions, 2);
    final week = ReportHistory(all, now, options, DemoFigure.male);
    expect(week.bests[today], {machine: 25});
    expect(week.recordSummary(today), '辅助 25 kg 新低');
    expect(week.visits.first.bests(all), {machine});
    final report = LiftReport.build(current, all, options, single: true).single;
    expect(report.best, isTrue);
    expect(report.peak, 25);
    expect(setLine(current, options), '辅助 25 kg × 8  ·  辅助 40 kg × 8');
    expect(current.first.summary, '辅助 25 kg × 8 次');
    expect(
      setResult(25, 8, options, false, '次', machine),
      current.first.summary,
    );
    expect(loadVolume([...all, TrainingSet('杠铃深蹲', 50, 8, now)]), 400);
  });

  test('达标减少辅助，不足增加辅助，最低一档保留原值，等重按次数比较', () {
    final rows = [
      for (var i = 0; i < 3; i++) assist(1, 30, index: i, reps: 12),
    ];
    final next = loadAdvice(machine, rows, options);
    expect(next.kg, 25);
    expect(next.status, '可减少辅助');
    expect(openingHint(next, 30, 25, options), contains('减少辅助'));
    for (final kg in [2.0, 5.0]) {
      final minimal = loadAdvice(
        machine,
        rows.map((r) => r.corrected(kg, 12)).toList(),
        options,
      );
      expect(minimal.kg, kg);
      expect(minimal.status, '可尝试自重');
      expect(openingHint(minimal, kg, kg, options), contains('可尝试自重'));
    }
    expect(
      loadAdvice(machine, [
        assist(1, 30, reps: 4),
        assist(0, 30, reps: 4),
      ], options).kg,
      35,
    );
    expect(repChange([assist(2, 30)], [assist(0, 30, reps: 10)]), 2);
    expect(repChange([assist(2, 30)], [assist(0, 25)]), isNull);
  });

  test('首次及旧 0 记录后的新场次仍用正配重，不改写历史或同名自定义', () {
    const beginner = GymOptions(experience: '刚开始');
    const name = '负重引体向上';
    for (final row in [
      assist(1, 0),
      TrainingSet(name, 0, 4, now, exerciseId: 'builtin.503'),
    ]) {
      expect(loadAdvice(row.exercise, [], beginner).kg, greaterThan(0));
      expect(loadAdvice(row.exercise, [row], beginner).kg, greaterThan(0));
      expect(TrainingSet.fromJson(row.toJson()).kg, 0);
    }
    final rough = [
      for (final i in [1, 2])
        TrainingSet(
          name,
          5,
          4,
          today.subtract(Duration(days: i)),
          exerciseId: 'builtin.503',
        ),
    ];
    expect(loadAdvice(name, rough, beginner).kg, 5);
    expect(loadAdvice(name, rough, beginner).status, '可尝试自重');
    const custom = GymOptions(custom: {name: CustomMachine('背部', 0, '')});
    expect(loadAdvice(name, [], custom).kg, 0);
    expect(setResult(10, 8, custom, false, '次', name), '10 kg × 8 次');
  });

  test('旧零辅助保留组数和次数，不占用新纪录，同日辅助与普通突破分别统计', () {
    final missing = assist(1, 0);
    final prior = assist(2, 30);
    final updated = assist(0, 25);
    final rows = [prior, missing, updated];
    expect(weightBest(missing, [prior]), isNull);
    expect(weightBest(updated, [missing]), isNull);
    expect(weightBest(updated, [prior, missing])?.previous, 30);
    final home = HomeOverview(rows, now, TrainingOverview(rows, now));
    expect(home.sessions, 3);
    expect(home.records.single, (peak: updated, previous: 30.0));
    final week = ReportHistory(
      [
        ...rows,
        TrainingSet('杠铃深蹲', 40, 8, prior.time),
        TrainingSet('杠铃深蹲', 50, 8, updated.time),
      ],
      now,
      options,
      DemoFigure.male,
    );
    expect(week.days[trainingDay(missing.time)]!.single.reps, 8);
    expect(week.bests[trainingDay(missing.time)], isNull);
    expect(week.recordSummary(today), '2 项突破');
    final report = LiftReport.build(
      [updated],
      rows,
      options,
      single: true,
    ).single;
    expect(report.best, isTrue);
  });

  test('旧自重负重可编辑，新增自重只记次，负重变式与自定义同名互不串用', () {
    final old = TrainingSet('引体向上', 5, 8, now);
    expect(TrainingSet.fromJson(old.toJson()).summary, '5 kg × 8 次');
    expect(old.supportsLoad, isTrue);
    expect(old.corrected(0, 8).supportsLoad, isFalse);
    expect(old.corrected(0, 8).summary, '自重 × 8 次');
    expect(loadAdvice(old.exercise, [old], options).kg, 0);
    final weighted = TrainingSet(
      '负重引体向上',
      10,
      8,
      now,
      exerciseId: 'builtin.503',
    );
    expect(weighted.summary, '负重 10 kg × 8 次');
    expect(loadVolume([weighted]), 80);
    expect(TrainingSet(weighted.exercise, 10, 8, now).summary, '10 kg × 8 次');
    for (final id in ['builtin.504', 'builtin.505']) {
      final e = options.choices([]).singleWhere((e) => e.stableId == id);
      final row = TrainingSet(e.name, 0, 8, now, exerciseId: id);
      expect(row.assisted, isFalse);
      expect(row.supportsLoad, isFalse);
      expect(row.summary, '自重 × 8 次');
    }
  });

  testWidgets('Progress 仅把减少辅助列入进步，使用辅助重量且不估算 1RM', (t) async {
    await mount(t, [assist(1, 30), assist(0, 25)]);
    await hit(t, find.text('只看进步'));
    expect(find.text('辅助减少 5 kg'), findsOneWidget);
    await hit(t, find.text(machine));
    expect(find.text('辅助重量'), findsOneWidget);
    expect(find.text('预估 1RM'), findsNothing);
    expect(find.text('较上场 辅助减少 5 kg'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Progress 增加辅助不标进步', (t) async {
    await mount(t, [assist(1, 25), assist(0, 30)]);
    expect(find.text('辅助增加 5 kg'), findsOneWidget);
    await hit(t, find.text('只看进步'));
    expect(find.text(machine), findsNothing);
  });

  testWidgets('Home 按最后辅助配重计算进度，达标后建议减辅助', (t) async {
    Future<void> show(int reps) async {
      final rows = [
        assist(0, 35),
        for (var i = 1; i <= 3; i++) assist(0, 30, index: i, reps: reps),
      ];
      final data = TrainingOverview(rows, now);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: HomeDashboard(
                header: const Text('My Gym'),
                home: HomeOverview(rows, now, data),
                rows: rows,
                data: data,
                figure: DemoFigure.male,
                onTrain: () {},
                onWeek: () {},
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    await show(10);
    expect(find.text('减少辅助进度 30/36'), findsOneWidget);
    expect(find.text('下次 辅助 30 kg · 3 组 · 争取合计 31 次'), findsOneWidget);
    await show(12);
    expect(find.text('已达标 · 可减少辅助'), findsOneWidget);
    expect(find.text('下次 辅助 25 kg · 3 组 · 每组 8–12 次'), findsOneWidget);
  });

  testWidgets('Week 辅助和额外负重编辑不允许减到 0，旧 0 可单独改次', (t) async {
    final rows = [
      assist(0, 5),
      TrainingSet('负重引体向上', 5, 8, now, exerciseId: 'builtin.503'),
      assist(0, 0, index: 1),
    ];
    List<TrainingSet>? saved;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: HistoryDay(
              day: today,
              history: ReportHistory(rows, now, options, DemoFigure.male),
              source: rows,
              amount: options.weight,
              commit: (values, {deletion}) async {
                saved = values;
              },
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    for (final (name, title, prefix) in [
      (machine, '辅助重量', '辅助'),
      ('负重引体向上', '额外负重', '负重'),
    ]) {
      await hit(t, find.text(name));
      final minus = find.ancestor(
        of: find.byTooltip('减少$title').first,
        matching: find.byType(IconButton),
      );
      expect(t.widget<IconButton>(minus).onPressed, isNull);
      await hit(t, find.text('$prefix 5 kg', findRichText: true));
      await t.enterText(find.byType(TextFormField), '0');
      await hit(t, find.text('保存'));
      expect(find.text('$title必须大于 0'), findsOneWidget);
      await hit(t, find.text('取消'));
      expect(saved, isNull);
    }
    await hit(t, find.byTooltip('增加次数').at(1));
    expect(saved!.singleWhere((s) => s.kg == 0).reps, 9);
  });

  testWidgets('Home 达标建议减少辅助，实做取本场最小值', (t) async {
    final prior = [
      for (var i = 0; i < 3; i++) assist(1, 30, index: i, reps: 12),
    ];
    Future<void> show(List<TrainingSet> current) async {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeTarget(
              rows: [...prior, ...current],
              options: options,
              now: now,
              compact: true,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    await show([assist(0, 40, active: true)]);
    expect(find.text('辅助 25 kg'), findsOneWidget);
    expect(find.text('已达标 · 可减少辅助'), findsOneWidget);
    await show([
      assist(0, 20, active: true),
      assist(0, 40, index: 1, active: true),
    ]);
    expect(find.text('辅助 20 kg'), findsOneWidget);
    expect(find.text('本场已达 · 结束后更新'), findsOneWidget);
    await show([for (var i = 0; i < 3; i++) assist(0, 5, index: i, reps: 12)]);
    expect(find.text('辅助 5 kg'), findsOneWidget);
    expect(find.text('可尝试自重'), findsOneWidget);
    expect(find.textContaining('辅助 0 kg'), findsNothing);
  });
}
