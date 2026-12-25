import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_progress_bar.dart';
import 'package:forty_five_lb/today_training_card.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout_navigation.dart';
import 'package:forty_five_lb/workout_summary.dart';

import 'memory_training_stores.dart';

class _Log extends MemoryLog {
  int writes = 0;
  @override
  Future<void> save(List<TrainingSet> sets) async {
    writes++;
    await super.save(sets);
  }
}

void main() {
  const bench = '平板杠铃卧推', other = '上斜哑铃卧推';
  final now = DateTime(2026, 12, 24, 15);
  for (final dark in [false, true]) {
    testWidgets('记组整条汇总、返回与连续结束 dark=$dark', (t) async {
      final size = dark ? const Size(320, 568) : const Size(393, 852);
      await t.binding.setSurfaceSize(size);
      addTearDown(() => t.binding.setSurfaceSize(null));
      final start = now.subtract(const Duration(minutes: 35));
      final id = start.toUtc().toIso8601String();
      final old = start.subtract(const Duration(hours: 1));
      final rows = [
        TrainingSet(bench, 65, 8, now, workout: id),
        TrainingSet(bench, 65, 8, start, workout: id),
        TrainingSet(
          other,
          20,
          10,
          old,
          workout: old.toUtc().toIso8601String(),
          finished: old,
        ),
        TrainingSet(other, 20, 10, old, workout: old.toUtc().toIso8601String()),
      ];
      final log = _Log()..rows = rows;
      await log.todayPlan.save(now, {other, bench}, order: [other, bench]);
      const safe = EdgeInsets.only(top: 24, bottom: 34);
      await t.pumpWidget(
        MaterialApp(
          theme: GymDesign.theme(dark ? Brightness.dark : Brightness.light),
          builder: (ctx, child) => MediaQuery(
            data: MediaQuery.of(ctx).copyWith(
              padding: safe,
              viewPadding: safe,
              disableAnimations: dark,
              textScaler: TextScaler.linear(dark ? 1.6 : 1),
            ),
            child: child!,
          ),
          home: TrainingPage(
            log: log,
            figure: DemoFigure.male,
            initialExercise: bench,
            currentTime: () => now,
            showNavigation: true,
          ),
        ),
      );
      await t.pumpAndSettle();
      final strip = find.byType(TodayTrainingCard);
      final buttons = find.descendant(
        of: strip,
        matching: find.byType(InkWell),
      );
      expect(buttons, findsOneWidget);
      expect(find.byIcon(Icons.monitor_heart_outlined), findsOneWidget);
      final rect = t.getRect(buttons);
      expect(rect.height, 48);
      expect(
        rect.bottom,
        lessThanOrEqualTo(t.getTopLeft(find.byType(WorkoutNavigation)).dy),
      );
      expect(
        t.getBottomLeft(find.text('Floor')).dy,
        lessThanOrEqualTo(size.height - safe.bottom),
      );
      expect(find.text('4 组 · 2 个动作'), findsOneWidget);
      await t.ensureVisible(find.byTooltip('增加重量'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('增加重量'));
      await t.pumpAndSettle();
      final draft = find.bySemanticsLabel(RegExp('记下第 3 组 · 70 kg × 8 次'));
      expect(draft, findsOneWidget);
      expect(t.getBottomLeft(draft).dy, lessThanOrEqualTo(rect.top));
      for (final action in ['左端', '右端', '上滑']) {
        expect(find.text('结束训练'), findsNothing);
        if (action == '上滑') {
          await t.drag(strip, const Offset(0, -80));
        } else {
          final point = action == '左端'
              ? rect.centerLeft + const Offset(2, 0)
              : rect.centerRight - const Offset(2, 0);
          await t.tapAt(point);
          await t.tapAt(point);
        }
        await t.pumpAndSettle();
        expect(find.byType(FloorEditor), findsOneWidget);
        expect(find.byTooltip('训练$other'), findsOneWidget);
        expect(find.text('本场成绩单'), findsNothing);
        expect(find.text('确认结束'), findsNothing);
        final finish = find.widgetWithText(FilledButton, '结束训练');
        expect(finish.hitTestable(), findsOneWidget);
        expect(
          t.getBottomLeft(finish).dy,
          lessThanOrEqualTo(size.height - safe.bottom),
        );
        if (action == '左端') {
          await t.binding.handlePopRoute();
        } else if (action == '右端') {
          await t.tap(find.byTooltip('关闭'));
        } else {
          await t.tap(finish);
          await t.tap(finish);
        }
        await t.pumpAndSettle();
        if (action != '上滑') {
          expect(log.writes, 0);
          expect(log.rows, rows);
          expect((await log.todayPlan.layout(now)).order, [other, bench]);
          expect(draft, findsOneWidget);
        }
      }
      expect(log.writes, 1);
      expect(log.rows.first.finished, now);
      expect(log.rows.skip(2), rows.skip(2));
      final report = t.widget<WorkoutSummary>(find.byType(WorkoutSummary));
      expect(report.visits.single.id, id);
      expect(report.visits.single.sets, hasLength(2));
      expect(find.text('训练完成'), findsOneWidget);
    });
  }
}
