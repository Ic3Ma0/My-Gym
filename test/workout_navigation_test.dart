import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout_navigation.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

void main() {
  const labels = ['Floor', 'Week', 'Progress', 'Home'];
  const titles = ['今日训练', '一周训练', '训练进展', 'My Gym'];
  final bar = find.byType(NavigationBar);
  Future<void> tap(WidgetTester t, String label) async {
    await t.tap(find.text(label));
    await t.pumpAndSettle();
  }

  void check(WidgetTester t, int index) {
    expect(t.widget<NavigationBar>(bar).selectedIndex, index);
    expect(find.text(titles[index]), findsOneWidget);
    expect(find.byTooltip('个人中心'), index == 3 ? findsOneWidget : findsNothing);
    expect(find.textContaining('继续 ·'), findsNothing);
  }

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('窄屏大字四项等宽，位置、标题和高亮一致 $mode', (t) async {
      await t.binding.setSurfaceSize(const Size(320, 680));
      addTearDown(() => t.binding.setSurfaceSize(null));
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpWidget(
        TrainingApp(
          initialMode: mode,
          gymStore: MemoryGym(),
          log: MemoryLog(),
          figureStore: MemoryFigureStore(DemoFigure.male),
        ),
      );
      await t.pumpAndSettle();
      check(t, 3);
      for (final (index, label) in labels.indexed) {
        await tap(t, label);
        check(t, index);
        final bounds = t.getRect(bar);
        final width = bounds.width / 4;
        final highlight = find
            .descendant(
              of: find.byType(WorkoutNavigation),
              matching: find.byType(PositionedDirectional),
            )
            .first;
        expect(
          t.getCenter(highlight).dx,
          closeTo(t.getCenter(find.text(label)).dx, .5),
        );
        for (final (i, name) in labels.indexed) {
          final dest = find.widgetWithText(NavigationDestination, name);
          expect(t.getSize(dest).width, closeTo(width, .5));
          final semantics = t.getSemantics(dest);
          expect(semantics.label, contains(name));
          expect(
            semantics,
            isSemantics(isSelected: index == i, hasTapAction: true),
          );
          final item = t.widget<NavigationDestination>(dest);
          final icon = index == i ? item.selectedIcon ?? item.icon : item.icon;
          final rect = t.getRect(find.text(name));
          expect(
            t.getCenter(find.byWidget(icon)).dx,
            closeTo(rect.center.dx, .5),
          );
          expect(rect.center.dx, closeTo(bounds.left + (i + .5) * width, .5));
          expect(rect.width, lessThanOrEqualTo(width));
          expect(rect.height, lessThan(26));
        }
        expect(t.takeException(), isNull);
      }
    });
  }

  testWidgets('训练页第三项到进展，历史动作返回原页，第四项回首页并继续草稿', (t) async {
    const name = '高位下拉';
    final now = DateTime.now();
    final row = TrainingSet(
      name,
      25,
      9,
      now,
      workout: now.toUtc().toIso8601String(),
    );
    final log = MemoryLog()..rows = [row];
    await t.pumpWidget(
      TrainingApp(
        gymStore: MemoryGym(),
        log: log,
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, '继续训练');
    expect(
      t
          .widgetList<NavigationDestination>(find.byType(NavigationDestination))
          .map((d) => d.label),
      labels,
    );
    await t.tap(find.byTooltip('增加重量'));
    await t.pumpAndSettle();
    final draft = find.bySemanticsLabel(RegExp('记下第 2 组 · 30 kg × 9 次'));
    expect(draft, findsOneWidget);
    await tap(t, 'Progress');
    check(t, 2);
    await tap(t, name);
    await tap(t, '记录这个动作');
    expect(draft, findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    check(t, 2);
    await tap(t, 'Home');
    check(t, 3);
    await tap(t, '继续训练');
    expect(draft, findsOneWidget);
    await tap(t, 'Home');
    check(t, 3);
    await tap(t, '近 7 天');
    check(t, 1);
    expect(log.rows, [row]);
  });
}
