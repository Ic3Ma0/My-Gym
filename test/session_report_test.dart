import 'package:forty_five_lb/workout_duration.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/brand_theme.dart';
import 'package:forty_five_lb/report_card.dart';
import 'package:forty_five_lb/session_report.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/workout_summary.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const options = GymOptions();
  List<TrainingSet> visit(int hour, double kg, List<int> reps) {
    final start = DateTime(2026, 12, 13, hour);
    return [
      for (final (i, n) in reps.indexed)
        TrainingSet(
          '平板杠铃卧推',
          kg,
          n,
          start.add(Duration(minutes: i)),
          workout: start.toIso8601String(),
          finished: start.add(const Duration(minutes: 20)),
        ),
    ];
  }

  final before = visit(9, 60, [10, 10, 8]);
  final after = visit(12, 60, [12, 10, 10]);
  final later = visit(17, 75, [8, 8, 8]);
  test('同日多场独立比较，回看时排除未来训练', () {
    final report = LiftReport.build(
      after,
      [...later, ...after, ...before],
      options,
      single: true,
    ).single;
    expect(report.change, 4);
    expect(report.best, isFalse);
    expect(loadVolume(after), 1920);
    expect(
      sessionTarget(after, options, report.next!.kg, 3),
      '60 kg · 3 组 · 争取合计 33 次',
    );
    expect(
      LiftReport.build(
        later,
        [...after, ...later],
        options,
        single: true,
      ).single.best,
      isTrue,
    );
    expect(
      LiftReport.build(before, before, options, single: true).single.best,
      isFalse,
    );
  });
  test('换重、加组和多场合计不报次数突破', () {
    expect(repChange(before, later), isNull);
    expect(repChange(before, after.take(2).toList()), isNull);
    expect(repChange(after, before), -4);
    expect(
      repChange([
        visit(8, 20, [8]).single,
        ...before,
      ], after),
      4,
    );
    final combined = LiftReport.build(
      [...after, ...later],
      before,
      options,
      single: false,
    ).single;
    expect(combined.change, isNull);
    expect(combined.next, isNull);
  });
  testWidgets('分享图使用纯黑背景、白色主数字和原标志', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: buildBrandTheme(),
        home: Scaffold(
          body: ReportCard(
            date: later.first.time,
            timing: WorkoutDuration(Workout.group(later)),
            reports: LiftReport.build(later, after, options, single: true),
            sets: later,
            options: options,
            figure: DemoFigure.female,
            export: true,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.image(brandLogo), findsOneWidget);
    expect(t.widget<Text>(find.text('75')).style?.color, bodyWhite);
    expect(
      find.ancestor(
        of: find.text('75'),
        matching: find.byWidgetPredicate(
          (w) => w is ColoredBox && w.color == inkBlack,
        ),
      ),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('小屏成绩单显示同重量提升及下一场目标', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: WorkoutSummary(
          visits: Workout.group(after),
          rows: [...before, ...after],
          figure: DemoFigure.male,
          options: options,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('My Gym'), findsOneWidget);
    expect(
      find.image(const AssetImage('assets/brand/one-more-set.png')),
      findsOneWidget,
    );
    expect(find.textContaining('45 LB'), findsNothing);
    expect(find.text('+4'), findsOneWidget);
    expect(find.textContaining('28 → 32 次'), findsOneWidget);
    expect(find.textContaining('争取合计 33 次'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('窄屏大字号下新高、动作明细和底部按钮均可访问', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(1.8),
          ),
          child: WorkoutSummary(
            visits: Workout.group(later),
            rows: [...after, ...later],
            figure: DemoFigure.female,
            options: options,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('个人重量新高'), findsOneWidget);
    expect(find.text('75'), findsOneWidget);
    await t.ensureVisible(find.text('动作明细'));
    await t.pumpAndSettle();
    expect(find.text('动作明细').hitTestable(), findsOneWidget);
    expect(find.text('完成').hitTestable(), findsOneWidget);
    expect(find.text('分享训练卡').hitTestable(), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
