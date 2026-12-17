import 'package:forty_five_lb/today_training_plan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/set_completion_feedback.dart';
import 'package:forty_five_lb/set_goal_picker.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';

class _Plan extends TodayTrainingPlan {
  @override
  Future<Set<String>> read(DateTime day) async => {};
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('$brightness 分段条边缘可调组数，短时撤销消失后从今日训练撤销', (t) async {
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
          '目标 ',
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
      expect(find.byTooltip('撤销上一组'), findsOneWidget);
      await tap(find.text('暂停'));
      await t.ensureVisible(picker);
      await t.tapAt(t.getRect(picker).centerRight - const Offset(4, 0));
      await t.pumpAndSettle();
      await tap(find.byKey(const ValueKey('set-goal-12')));
      await tap(find.text('确定 · 12 组'));
      check(12);
      expect(find.text('继续'), findsOneWidget);
      await t.pump(const Duration(seconds: 7));
      expect(find.byTooltip('撤销上一组'), findsNothing);
      await tap(find.text('今日训练'));
      await tap(find.byTooltip('撤销上一组'));
      expect(log.rows, isEmpty);
      expect(find.byTooltip('跳过休息'), findsNothing);
      expect(find.bySemanticsLabel('本场已完成 0 组，目标 12 组'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
