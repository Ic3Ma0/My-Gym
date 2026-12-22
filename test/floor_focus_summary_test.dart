import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/workout.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('小屏大字多选保持单行且整行可打开 $mode', (t) async {
      await t.binding.setSurfaceSize(const Size(320, 760));
      addTearDown(() => t.binding.setSurfaceSize(null));
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final gym = MemoryGym()
        ..options = const GymOptions(
          floorSelection: {
            TrainingFocus.chest,
            TrainingFocus.back,
            TrainingFocus.legs,
            TrainingFocus.triceps,
          },
        );
      await t.pumpWidget(
        TrainingApp(
          initialMode: mode,
          gymStore: gym,
          log: MemoryLog(),
          figureStore: MemoryFigureStore(DemoFigure.male),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Floor'));
      await t.pumpAndSettle();
      final row = find.byTooltip('训练部位');
      expect(
        t.getCenter(find.widgetWithText(TextButton, '胸部')).dy,
        closeTo(t.getCenter(row).dy, 1),
      );
      expect(find.text('清空'), findsOneWidget);
      await t.tap(row);
      await t.pumpAndSettle();
      expect(find.text('应用选择 · 4 个部位'), findsOneWidget);
    });
  }
}
