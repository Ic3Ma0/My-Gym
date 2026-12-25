import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_progress_bar.dart';
import 'package:forty_five_lb/set_completion_feedback.dart';
import 'package:forty_five_lb/today_training_card.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout.dart';

import 'memory_training_stores.dart';

void main() {
  const name = '杠铃弯举';
  final entry = find.byType(TodayTrainingCard);
  final panel = find.byType(FloorEditor);
  final counter = find.descendant(
    of: entry,
    matching: find.textContaining('个动作'),
  );
  late MemoryLog log;
  late DateTime now;
  setUp(() {
    log = MemoryLog();
    now = DateTime(2026, 12, 22, 23, 59, 57);
  });

  Future<void> start(WidgetTester t, {bool dark = false}) async {
    await t.binding.setSurfaceSize(
      dark ? const Size(320, 640) : const Size(390, 844),
    );
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(dark ? 1.8 : 1),
            disableAnimations: dark,
          ),
          child: child!,
        ),
        home: TrainingPage(
          log: log,
          figure: DemoFigure.male,
          initialExercise: name,
          options: const GymOptions(rest: 0),
          showNavigation: true,
          currentTime: () => now,
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder target) async {
    await t.tap(target);
    await t.pumpAndSettle();
  }

  for (final dark in [false, true]) {
    testWidgets('整行与主操作对齐，零组不堆数字，点边缘与上滑打开面板 dark=$dark', (t) async {
      await start(t, dark: dark);
      final rect = t.getRect(entry);
      final main = t.getRect(find.byType(SetCompletionButton));
      expect(rect.height, 48);
      expect(rect.left, main.left);
      expect(rect.right, main.right);
      expect(rect.top, main.bottom);
      expect(counter, findsNothing);
      expect(
        find.descendant(
          of: entry,
          matching: find.byIcon(Icons.keyboard_arrow_up_rounded),
        ),
        findsOneWidget,
      );
      await t.tapAt(rect.centerRight - const Offset(3, 0));
      await t.pumpAndSettle();
      expect(panel, findsOneWidget);
      expect(log.rows, isEmpty);
      await tap(t, find.byTooltip('关闭'));
      await t.tapAt(rect.centerLeft + const Offset(3, 0));
      await t.pumpAndSettle();
      expect(panel, findsOneWidget);
      await tap(t, find.byTooltip('关闭'));
      await t.drag(entry, const Offset(-65, 0));
      await t.pumpAndSettle();
      expect(panel, findsNothing);
      expect(find.text('目标 2 组'), findsOneWidget);
      await tap(t, find.text('第 1 组'));
      expect(find.text('1 组 · 1 个动作'), findsOneWidget);
      expect(log.rows, hasLength(1));
      await t.drag(entry, const Offset(0, -80));
      await t.pumpAndSettle();
      expect(panel, findsOneWidget);
      await tap(t, find.byTooltip('再来一组'));
      await tap(t, find.byTooltip('关闭'));
      expect(find.text('2 组 · 1 个动作'), findsOneWidget);
      expect(find.text('下一个动作'), findsOneWidget);
      await tap(t, find.text('加练一组'));
      expect(find.text('2 组 · 1 个动作'), findsOneWidget);
      await tap(t, counter);
      await tap(t, find.byTooltip('删除$name第2组'));
      await tap(t, find.byTooltip('关闭'));
      expect(find.text('1 组 · 1 个动作'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('跨场合计，换动作、改次数与跨午夜保持当天口径', (t) async {
    const other = '高位下拉';
    final old = now.subtract(const Duration(hours: 2));
    log.rows = [
      TrainingSet(name, 20, 8, now, workout: 'current'),
      TrainingSet(other, 30, 8, old, workout: 'earlier', finished: old),
      TrainingSet(name, 10, 6, old, workout: 'earlier', finished: old),
      TrainingSet(
        other,
        10,
        6,
        old.subtract(const Duration(days: 1)),
        workout: 'yesterday',
        finished: old,
      ),
    ];
    await start(t);
    expect(find.text('3 组 · 2 个动作'), findsOneWidget);
    await tap(t, counter);
    expect(find.text('2 个动作', findRichText: true), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && w.textSpan?.toPlainText() == '3 组',
      ),
      findsOneWidget,
    );
    await tap(t, find.byTooltip('增加次数').last);
    await tap(t, find.byTooltip('训练$other'));
    expect(find.text('3 组 · 2 个动作'), findsOneWidget);
    expect(log.rows.first.reps, 9);
    now = now.add(const Duration(seconds: 4));
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();
    expect(counter, findsNothing);
    await tap(t, entry);
    expect(find.text('0 个动作', findRichText: true), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && w.textSpan?.toPlainText() == '0 组',
      ),
      findsOneWidget,
    );
    expect(log.rows, hasLength(4));
  });
}
