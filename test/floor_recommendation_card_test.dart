import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

void main() {
  const name = '平板杠铃卧推';
  final card = find.byKey(const ValueKey(name));
  final labels = find.descendant(of: card, matching: find.byType(Text));
  Future<void> launch(WidgetTester t, List<(double, int)> history) async {
    final day = DateTime.now().subtract(const Duration(days: 2));
    final log = MemoryLog()
      ..rows = [
        for (final (i, set) in history.reversed.indexed)
          TrainingSet(
            name,
            set.$1,
            set.$2,
            day.subtract(Duration(seconds: i)),
            workout: day.toUtc().toIso8601String(),
            finished: day,
          ),
      ];
    await t.pumpWidget(
      TrainingApp(
        log: log,
        gymStore: MemoryGym()
          ..options = const GymOptions(floorSelection: {TrainingFocus.chest}),
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Floor'));
    await t.pumpAndSettle();
    await t.ensureVisible(card);
    await t.pumpAndSettle();
  }

  testWidgets('无历史只显示名称，保留缩略图和占用菜单', (t) async {
    await launch(t, []);
    expect(t.widget<Text>(labels).data, name);
    expect(
      find.descendant(of: card, matching: find.byType(Image)),
      findsOneWidget,
    );
    expect(t.getSize(card).height, lessThan(95));
    await t.tap(find.byTooltip('器械占用 · $name'));
    await t.pumpAndSettle();
    expect(find.text('训练凳 暂时被占用'), findsOneWidget);
  });

  testWidgets('同重记录紧凑展示，点动作仍可查看目标并速记', (t) async {
    await launch(t, [(45, 8), (45, 9), (45, 9)]);
    expect(t.widgetList<Text>(labels).map((w) => w.data), [
      name,
      '上次 45 kg × 8/9/9',
    ]);
    await t.tap(find.text(name));
    await t.pumpAndSettle();
    expect(find.byTooltip('增加目标组数'), findsNothing);
    await t.tap(find.bySemanticsLabel(RegExp('本场已完成 [0-9]+ 组，目标 3 组')));
    await t.pumpAndSettle();
    expect(find.text('确定 · 3 组'), findsOneWidget);
    await t.tap(find.text('取消'));
    await t.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 45 kg')),
      findsOneWidget,
    );
  });

  testWidgets('变重记录明确展示末组', (t) async {
    await launch(t, [(90, 8), (80, 8)]);
    expect(t.widgetList<Text>(labels).map((w) => w.data), [
      name,
      '上次末组 80 kg × 8',
    ]);
  });

  testWidgets('窄屏大字多组优先简化，记录保持单行', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 740));
    addTearDown(() => t.binding.setSurfaceSize(null));
    t.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await launch(t, List.filled(8, (127.5, 12)));
    expect(labels, findsNWidgets(2));
    final line = t.widget<Text>(labels.last);
    expect(line.maxLines, 1);
    expect(line.data, anyOf('上次末组 127.5 kg × 12', '上次 8 组'));
  });
}
