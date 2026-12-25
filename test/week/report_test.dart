import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/muscle_map.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_overview.dart';
import 'package:forty_five_lb/week/report.dart';
import 'package:forty_five_lb/week_view.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final now = DateTime(2025, 1, 2, 15);
  final today = trainingDay(now);
  const bench = '平板杠铃卧推';
  const options = GymOptions();
  final initial = TrainingSet(
    bench,
    20,
    8,
    DateTime(2024, 12, 29),
    workout: 'before',
  );
  final sets = [
    for (int i = 0; i < 8; i++)
      TrainingSet(
        bench,
        i == 4 ? 25 : 15,
        10 - i,
        DateTime(2025, 1, 2, 10, i),
        workout: 'session',
      ),
  ];
  ReportHistory report(List<TrainingSet> rows) =>
      ReportHistory(rows, now, options, DemoFigure.male);
  test('首场不发奖杯，换重破纪录后修改和撤销重算，不重复统计协同', () {
    expect(report(sets).bests, isEmpty);
    final h = report([initial, ...sets]);
    expect(h.bests[today]![bench], 25);
    expect(h.days[today], hasLength(8));
    expect(h.minutes(today, 1), '约7');
    expect(h.focus(today).exercise, bench);
    final m = WeekMuscles(h.days[today]!, options);
    expect(m.sorted.first.focus, TrainingFocus.chest);
    expect(m.counts[Muscle.chest], 8);
    expect(m.groups[TrainingFocus.triceps]!.secondary, 4);
    expect(m.groups[TrainingFocus.shoulders]!.primary, 0);
    final edited = [initial, ...sets]..[5] = sets[4].corrected(20, 6);
    expect(report(edited).bests, isEmpty);
    edited.removeAt(5);
    expect(report(edited).days[today], hasLength(7));
    expect(sets[4].kg, 25);
  });
  for (final brightness in Brightness.values) {
    testWidgets('$brightness 八组换重与次数，窄屏大字减少动画，翻周、重算和月历', (t) async {
      await t.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => t.binding.setSurfaceSize(null));
      Future<void> mount(List<TrainingSet> rows) async {
        await t.pumpWidget(
          MaterialApp(
            theme: GymDesign.theme(brightness),
            builder: (_, c) => MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(1.8),
                disableAnimations: true,
              ),
              child: c!,
            ),
            home: Scaffold(
              body: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  WeekView(
                    rows: rows,
                    data: TrainingOverview(rows, now),
                    figure: DemoFigure.male,
                    options: options,
                    onTrainMuscle: (_) => fail('误触'),
                  ),
                ],
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await mount([initial, ...sets]);
      expect(find.byIcon(Icons.emoji_events_rounded), findsOneWidget);
      await tap(find.bySemanticsLabel('2025 年 1 月 2 日，训练日，重量新高'));
      expect(find.text('8 组'), findsNWidgets(2));
      expect(find.text('15 kg', findRichText: true), findsNothing);
      await tap(find.text(bench));
      expect(find.text('15 kg', findRichText: true), findsNWidgets(7));
      expect(find.text('25 kg', findRichText: true), findsOneWidget);
      Rect bar(int i) => t.getRect(find.byKey(ValueKey(('reps', bench, i))));
      expect(bar(0).top, lessThan(t.getBottomLeft(find.text(bench)).dy));
      expect(bar(0).height / bar(5).height, closeTo(2, .01));
      expect(bar(7).right, lessThan(320));
      await tap(find.text(bench));
      expect(find.text('25 kg', findRichText: true), findsNothing);
      await tap(find.text(bench));
      expect(find.text('6 次', findRichText: true), findsOneWidget);
      await tap(find.text('关闭'));
      await tap(find.byTooltip('上一周'));
      expect(find.text('2024 年 12 月'), findsOneWidget);
      expect(find.text('1 天'), findsOneWidget);
      expect(find.bySemanticsLabel('1 组 · 1 个训练日'), findsOneWidget);
      await t.dragFrom(const Offset(200, 150), const Offset(-135, 0));
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel('8 组 · 1 个训练日'), findsOneWidget);
      await mount(sets.take(4).toList());
      expect(find.byIcon(Icons.emoji_events_rounded), findsNothing);
      expect(find.bySemanticsLabel('4 组 · 1 个训练日'), findsOneWidget);
      expect(find.text('2025 年 1 月'), findsOneWidget);
      expect(find.text('1 天'), findsOneWidget);
      await tap(find.text('查看月历'));
      await tap(find.byTooltip('上个月'));
      expect(find.text('2024 年 12 月'), findsOneWidget);
      await tap(find.byTooltip('下个月'));
      expect(find.text('训练 1 天 · 4 组'), findsOneWidget);
      expect(find.text('4 组 · 约3 分钟'), findsOneWidget);
      await tap(find.textContaining('查看这周'));
      expect(find.text('12/30   –   1/5').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
