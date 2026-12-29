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
  Future<MemoryLog> launch(
    WidgetTester t,
    List<(double, int)> history, {
    ThemeMode mode = ThemeMode.light,
    bool pounds = false,
  }) async {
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
        initialMode: mode,
        log: log,
        gymStore: MemoryGym()
          ..options = GymOptions(
            pounds: pounds,
            floorSelection: const {TrainingFocus.chest},
          ),
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Floor'));
    await t.pumpAndSettle();
    await t.ensureVisible(card);
    await t.pumpAndSettle();
    return log;
  }

  testWidgets('无历史只显示名称，点缩略图直接训练', (t) async {
    await launch(t, []);
    expect(t.widgetList<Text>(labels).map((w) => w.data), [name, '5 种']);
    expect(
      find.descendant(of: card, matching: find.byType(Image)),
      findsOneWidget,
    );
    expect(t.getSize(card).height, lessThan(95));
    expect(find.byTooltip(RegExp('器械占用')), findsNothing);
    expect(find.byIcon(Icons.more_horiz), findsNothing);
    await t.tap(find.descendant(of: card, matching: find.byType(Image)));
    await t.pumpAndSettle();
    expect(find.textContaining('暂时被占用'), findsNothing);
    expect(find.bySemanticsLabel('本场已完成 0 组，目标 3 组'), findsOneWidget);
  });

  testWidgets('常用和其他可练动作无占用菜单，仍按健身房排除训练凳', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 1100));
    addTearDown(() => t.binding.setSurfaceSize(null));
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final gym = MemoryGym()..excluded = {'训练凳'};
    final now = DateTime.now();
    final log = MemoryLog()
      ..rows = [
        TrainingSet(name, 20, 8, now, workout: 'today'),
        TrainingSet('杠铃深蹲', 30, 8, now, workout: 'today'),
      ];
    await t.pumpWidget(
      TrainingApp(
        initialMode: ThemeMode.dark,
        log: log,
        gymStore: gym,
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Floor'));
    await t.pumpAndSettle();
    expect(find.text('常用动作'), findsOneWidget);
    expect(find.textContaining('其他可练动作'), findsOneWidget);
    expect(find.text(name), findsNothing);
    expect(find.text('杠铃深蹲'), findsOneWidget);
    expect(find.byType(PopupMenuButton<String>), findsNothing);
    expect(find.byIcon(Icons.more_horiz), findsNothing);
    expect(find.byTooltip(RegExp('器械占用')), findsNothing);
    expect(find.text('已练 2 组 · 2 个动作'), findsOneWidget);
    expect(gym.excluded, {'训练凳'});
    expect(log.rows, hasLength(2));
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('同重记录紧凑展示，点动作仍可查看目标并速记 $mode', (t) async {
      final log = await launch(t, [(45, 8), (45, 9), (45, 9)], mode: mode);
      expect(t.widgetList<Text>(labels).map((w) => w.data), [
        name,
        '上次重量',
        '45 kg',
        '5 种',
      ]);
      await t.tap(find.text(name));
      await t.binding.setSurfaceSize(const Size(320, 740));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpAndSettle();
      expect(find.byTooltip('增加目标组数'), findsNothing);
      Finder goal(int done, int total) =>
          find.bySemanticsLabel('本场已完成 $done 组，目标 $total 组');
      Finder record(int n) => find.bySemanticsLabel(RegExp('记下第 $n 组 · 45 kg'));
      Future<void> tap(Finder control) async {
        await t.ensureVisible(control);
        await t.pumpAndSettle();
        await t.tap(control);
        await t.pumpAndSettle();
      }

      void checkGoal(int done, int total) {
        expect(goal(done, total), findsOneWidget);
        expect(find.byType(BottomSheet), findsNothing);
        expect(find.textContaining('确定 ·'), findsNothing);
      }

      await tap(goal(0, 3));
      checkGoal(0, 3);
      await t.drag(goal(0, 3), const Offset(-80, 0));
      await t.pumpAndSettle();
      checkGoal(0, 1);
      await tap(record(1));
      if (find.byTooltip('跳过休息').evaluate().isNotEmpty) {
        await tap(find.byTooltip('跳过休息'));
      }
      checkGoal(1, 1);
      final saved = log.rows;
      expect(saved, hasLength(4));
      expect(saved.first.exercise, name);
      expect(saved.first.kg, 45);
      expect(saved.first.finished, isNull);
      await tap(find.text('加练一组'));
      checkGoal(1, 2);
      await t.ensureVisible(goal(1, 2));
      await t.pumpAndSettle();
      final swipe = await t.startGesture(t.getCenter(goal(1, 2)));
      await swipe.moveBy(const Offset(40, 0));
      await t.pump();
      checkGoal(1, 3);
      await swipe.up();
      await t.pumpAndSettle();
      checkGoal(1, 3);
      await t.drag(goal(1, 3), const Offset(-40, 0));
      await t.pumpAndSettle();
      checkGoal(1, 2);
      expect(log.rows, same(saved));
      expect(record(2), findsOneWidget);
    });
  }

  testWidgets('变重记录只展示末组重量', (t) async {
    await launch(t, [(90, 8), (80, 8)]);
    expect(t.widgetList<Text>(labels).map((w) => w.data), [
      name,
      '上次重量',
      '80 kg',
      '5 种',
    ]);
  });

  testWidgets('窄屏大字多组显示完整重量，标签和数值同排', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 740));
    addTearDown(() => t.binding.setSurfaceSize(null));
    t.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await launch(t, List.filled(8, (127.5, 12)));
    expect(t.widgetList<Text>(labels).map((w) => w.data), [
      name,
      '上次重量',
      '127.5 kg',
      '5 种',
    ]);
    expect(
      t.getCenter(find.text('上次重量')).dy,
      closeTo(t.getCenter(find.text('127.5 kg')).dy, 1),
    );
  });

  testWidgets('上次重量沿用磅制', (t) async {
    await launch(t, [(20, 8)], pounds: true);
    expect(t.widgetList<Text>(labels).map((w) => w.data), [
      name,
      '上次重量',
      '44.1 lb',
      '5 种',
    ]);
  });

  testWidgets('无负重保留原语义，不显示组次', (t) async {
    await launch(t, [(0, 8)]);
    expect(t.widgetList<Text>(labels).map((w) => w.data), [
      name,
      '上次重量',
      '无负重',
      '5 种',
    ]);
  });
}
