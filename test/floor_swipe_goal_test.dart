import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/set_goal_picker.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';

void main() {
  testWidgets('平板卧推 70 kg × 8，滑动和快捷减组都保留四组实绩', (t) async {
    const name = '平板杠铃卧推';
    final log = MemoryLog()
      ..rows = [
        for (int i = 1; i <= 4; i++)
          TrainingSet(
            name,
            70,
            8,
            DateTime.now().subtract(Duration(minutes: i)),
            workout: 'current',
            targetSets: 4,
          ),
      ];
    final rows = log.rows;
    await t.pumpWidget(
      MaterialApp(
        home: TrainingPage(
          log: log,
          figure: DemoFigure.male,
          initialExercise: name,
        ),
      ),
    );
    await t.pumpAndSettle();
    final bar = find.byType(SetGoalPicker);
    Future<void> swipe(double dx, int target) async {
      await t.ensureVisible(bar);
      await t.pumpAndSettle();
      await t.drag(bar, Offset(dx, 0));
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel('本场已完成 4 组，目标 $target 组'), findsOneWidget);
      expect(log.rows, same(rows));
      expect(find.byType(BottomSheet), findsNothing);
    }

    await swipe(80, 6);
    await swipe(-8, 6);
    await swipe(-80, 4);
    await swipe(-120, 4);
    await swipe(80, 6);
    for (final n in [5, 4]) {
      await t.tap(find.byTooltip('减一组'));
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel('本场已完成 4 组，目标 $n 组'), findsOneWidget);
    }
    expect(find.text('下一个动作'), findsOneWidget);
    expect(find.text('加练一组'), findsOneWidget);
    expect(log.rows, same(rows));
    expect(log.rows.map((s) => s.targetSets), everyElement(4));
  });
}
