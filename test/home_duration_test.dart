import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('Home 按入口区分近七天、当天与每场的秒数 $mode', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 568);
      t.view.padding = const FakeViewPadding(top: 20, bottom: 16);
      t.view.viewPadding = t.view.padding;
      addTearDown(t.view.reset);
      final now = DateTime.now();
      final day = DateTime(now.year, now.month, now.day - 1);
      final older = DateTime(now.year, now.month, now.day - 2, 9);
      TrainingSet visit(int hour, int seconds, {int daysAgo = 1}) {
        final start = DateTime(now.year, now.month, now.day - daysAgo, hour);
        return TrainingSet(
          '平板杠铃卧推',
          40,
          8,
          start,
          workout: start.toIso8601String(),
          finished: start.add(Duration(seconds: seconds)),
        );
      }

      final rows = [
        visit(15, 23),
        visit(9, 3661),
        for (final seconds in [605, 0])
          TrainingSet('平板杠铃卧推', 40, 8, older.add(Duration(seconds: seconds))),
        visit(9, 47, daysAgo: 6),
        visit(9, 55, daysAgo: 7),
      ];
      final log = MemoryLog()..rows = [...rows];
      await t.pumpWidget(
        TrainingApp(
          initialMode: mode,
          log: log,
          figureStore: MemoryFigureStore(DemoFigure.male),
          gymStore: MemoryGym(),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(String label) async {
        await t.tap(find.text(label));
        await t.pumpAndSettle();
      }

      void home() {
        expect(find.text('1 小时 13 分').hitTestable(), findsOneWidget);
        expect(find.textContaining('16s'), findsNothing);
      }

      home();
      await tap('${older.day}');
      expect(find.text('10m 5s').hitTestable(), findsOneWidget);
      expect(find.text('时长（估算）'), findsOneWidget);
      await tap('完成');
      home();
      await tap('${day.day}');
      expect(find.text('1h 1m 24s').hitTestable(), findsOneWidget);
      expect(find.text('第 1 场 · 1h 1m 1s'), findsOneWidget);
      expect(find.text('第 2 场 · 23s'), findsOneWidget);
      await tap('完成');
      home();
      await tap('近 6 周');
      await tap('查看一周训练');
      expect(find.text('一周训练'), findsOneWidget);
      const total = '近 7 天时长（估算） 1h 12m 16s';
      expect(find.text(total).hitTestable(), findsOneWidget);
      await t.tap(find.byTooltip('上一周'));
      await t.pumpAndSettle();
      expect(find.text(total), findsNothing);
      await t.tap(find.byTooltip('下一周'));
      await t.pumpAndSettle();
      expect(find.text(total).hitTestable(), findsOneWidget);
      await tap('Home');
      home();
      await tap('Week');
      expect(find.text(total), findsNothing);
      await tap('Home');
      home();
      expect(log.rows, rows);
    });
  }
}
