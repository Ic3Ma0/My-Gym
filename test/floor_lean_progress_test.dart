import 'package:forty_five_lb/today_training_plan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/set_completion_feedback.dart';
import 'package:forty_five_lb/set_goal_picker.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';
import 'floor_e_motion_test.dart' show deleteLatestSetAndClose;

class _Plan extends TodayTrainingPlan {
  @override
  Future<TodayArrangement> layout(DateTime day) async => TodayArrangement({});
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('$brightness 分段条边缘可调组数，从今日训练删除末组', (t) async {
      await t.binding.setSurfaceSize(const Size(320, 600));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final log = MemoryLog();
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: TextScaler.linear(1.6),
            ),
            child: child!,
          ),
          home: TrainingPage(
            log: log,
            plan: _Plan(),
            figure: DemoFigure.male,
            initialExercise: '杠铃弯举',
            options: const GymOptions(rest: 90),
          ),
        ),
      );
      await t.pumpAndSettle();
      final picker = find.byType(SetGoalPicker);
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      void check(int n) {
        expect(t.getSize(picker).height, greaterThanOrEqualTo(48));
        expect(t.getSize(picker).width, greaterThanOrEqualTo(270));
        final bars = find.descendant(
          of: find.byType(SetProgress),
          matching: find.byType(ClipRRect),
        );
        expect(find.text('目标 $n 组'), findsOneWidget);
        for (final label in ['减一组', '加一组']) {
          final button = find.ancestor(
            of: find.byTooltip(label),
            matching: find.byType(IconButton),
          );
          expect(t.getSize(button).shortestSide, greaterThanOrEqualTo(48));
        }
        expect(bars, findsNWidgets(n));
        for (int i = 1; i < n; i++) {
          expect(
            t.getSize(bars.at(i)).width,
            closeTo(t.getSize(bars.first).width, .01),
          );
        }
        for (final old in [
          '手臂 · 杠铃',
          '暂无上次成绩',
          '记下 ',
          '已练 ',
          '可提前记组',
          '第 1 组，共',
          '组间休息',
          '结束休息',
          '撤销',
          '已完成',
        ]) {
          expect(find.textContaining(old), findsNothing);
        }
      }

      check(3);
      await tap(find.text('第 1 组'));
      check(3);
      expect(find.byTooltip('减一组'), findsOneWidget);
      await tap(find.text('+15 秒'));
      await t.ensureVisible(picker);
      await t.tapAt(t.getRect(picker).centerRight - const Offset(4, 0));
      await t.pumpAndSettle();
      check(4);
      await t.tapAt(t.getRect(picker).centerLeft + const Offset(4, 0));
      await t.pumpAndSettle();
      check(3);
      expect(find.byType(BottomSheet), findsNothing);
      final bar = find.bySemanticsLabel(RegExp('本场已完成 .*，目标 .* 组'));
      await t.ensureVisible(bar);
      await t.pumpAndSettle();
      await t.drag(bar, Offset(360, 0));
      await t.pumpAndSettle();
      check(12);
      expect(find.text('跳过休息'), findsOneWidget);
      await t.pump(const Duration(seconds: 7));
      expect(find.byTooltip('撤销上一组'), findsNothing);
      await tap(find.text('今日训练'));
      await deleteLatestSetAndClose(t);
      expect(log.rows, isEmpty);
      expect(find.byTooltip('跳过休息'), findsNothing);
      expect(find.bySemanticsLabel('本场已完成 0 组，目标 12 组'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
