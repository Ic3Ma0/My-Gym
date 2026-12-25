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
    testWidgets('Floor A 双区、返回与连续确认 dark=$dark', (t) async {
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
      expect(buttons, findsNWidgets(2));
      final left = t.getRect(buttons.first), right = t.getRect(buttons.last);
      expect(left.right, right.left);
      expect(right.height, greaterThanOrEqualTo(44));
      expect(
        right.bottom,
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
      expect(t.getBottomLeft(draft).dy, lessThanOrEqualTo(left.top));
      await t.tapAt(left.centerRight - const Offset(1, 0));
      await t.pumpAndSettle();
      expect(find.byTooltip('训练$other'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, '结束训练'), findsOneWidget);
      expect(find.text('确认结束'), findsNothing);
      await t.tap(find.byTooltip('关闭'));
      await t.pumpAndSettle();
      for (final action in ['继续训练', '返回', '箭头', '关闭', '确认结束']) {
        await t.tapAt(right.centerLeft + const Offset(1, 0));
        await t.tapAt(right.center);
        await t.pumpAndSettle();
        expect(find.byType(FloorEditor), findsOneWidget);
        expect(find.text('本场成绩单'), findsOneWidget);
        expect(
          t.getTopLeft(find.byType(BackButton)).dy,
          greaterThanOrEqualTo(safe.top),
        );
        expect(find.text('2 组 · 1 个动作'), findsOneWidget);
        expect(find.text('确认结束').hitTestable(), findsOneWidget);
        expect(
          t.getBottomLeft(find.text('确认结束')).dy,
          lessThanOrEqualTo(size.height - safe.bottom),
        );
        if (action == '返回') {
          await t.binding.handlePopRoute();
        } else if (action == '箭头') {
          await t.tap(find.byType(BackButton));
        } else if (action == '关闭') {
          await t.tap(find.byType(CloseButton));
        } else {
          final point = t.getCenter(find.text(action));
          await t.tapAt(point);
          if (action == '确认结束') await t.tapAt(point);
        }
        await t.pumpAndSettle();
        if (action != '确认结束') {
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
