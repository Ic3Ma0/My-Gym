import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_theme.dart';
import 'package:forty_five_lb/navigation_home.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';
import 'floor_e_motion_test.dart' show deleteLatestSetAndClose;

void main() {
  const row = '杠铃俯身划船';
  const custom = '自定义划船';
  for (final brightness in Brightness.values) {
    testWidgets('训练工具栏仅保留指导，$brightness 窄屏大字休息期间可返回并继续记组', (t) async {
      await t.binding.setSurfaceSize(const Size(320, 760));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final history = TrainingSet(custom, 20, 7, DateTime(2025));
      final prior = TrainingSet(row, 40, 9, DateTime(2025, 2));
      final log = MemoryLog()..rows = [prior, history];
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.5)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: floorRoute(
                    (_) => TrainingPage(
                      log: log,
                      figure: DemoFigure.male,
                      initialExercise: row,
                      options: const GymOptions(
                        rest: 90,
                        steps: {row: 2.5},
                        notes: {row: '旧备注'},
                      ),
                    ),
                  ),
                ),
              ),
              child: const Text('进入'),
            ),
          ),
        ),
      );
      Future<void> tap(Finder target) async {
        await t.ensureVisible(target);
        await t.tap(target);
        await t.pumpAndSettle();
      }

      await tap(find.text('进入'));
      void checkBar() {
        expect(find.byTooltip('器械设置'), findsNothing);
        expect(find.bySemanticsLabel('器械设置'), findsNothing);
        expect(find.byIcon(Icons.more_horiz_rounded), findsNothing);
        final guide = find.widgetWithText(TextButton, '看指导');
        expect(guide.hitTestable(), findsOneWidget);
        expect(t.getRect(guide).right, greaterThan(300));
        expect(
          t.getCenter(guide).dy,
          closeTo(t.getCenter(find.byType(BackButton)).dy, 1),
        );
      }

      checkBar();
      await tap(find.byTooltip('增加重量'));
      final save = find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 42.5 kg'));
      await tap(save);
      final first = log.rows.first;
      expect(first.kg, 42.5);
      checkBar();
      await t.tap(find.text('看指导'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('动作指导'), findsOneWidget);
      await t.tap(find.byType(BackButton).hitTestable().last);
      await t.pumpAndSettle();
      await tap(find.byTooltip('跳过休息'));
      await tap(save);
      expect(log.rows, hasLength(4));
      await t.tap(find.text('今日训练'));
      await t.pumpAndSettle();
      await deleteLatestSetAndClose(t);
      expect(log.rows, [first, prior, history]);
    });
  }
  testWidgets('自定义动作沿用历史，无指导或器械设置', (t) async {
    final history = TrainingSet(
      custom,
      20,
      7,
      DateTime.now().subtract(const Duration(days: 1)),
    );
    final log = MemoryLog()..rows = [history];
    final gym = MemoryGym()
      ..options = const GymOptions(
        custom: {custom: CustomMachine('背部', 15, '')},
      );
    await t.pumpWidget(
      MaterialApp(
        home: NavigationHome(
          log: log,
          figure: DemoFigure.male,
          onSaveFigure: (_) async {},
          gymStore: gym,
        ),
      ),
    );
    await t.pumpAndSettle();
    for (final label in ['Floor', custom]) {
      await t.tap(find.text(label).hitTestable());
      await t.pumpAndSettle();
    }
    expect(
      find.bySemanticsLabel(RegExp('记下第 1 组 · 20 kg × 7 次')),
      findsOneWidget,
    );
    expect(find.text('看指导'), findsNothing);
    expect(find.byTooltip('器械设置'), findsNothing);
    expect(find.byIcon(Icons.more_horiz_rounded), findsNothing);
    expect(find.text('换动作'), findsNothing);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text(custom).hitTestable(), findsOneWidget);
    expect(gym.options.custom, contains(custom));
    expect(log.rows, [history]);
  });
}
