import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_exercise_progress.dart';
import 'package:forty_five_lb/floor_progress_bar.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/today_training_plan.dart';
import 'package:forty_five_lb/workout.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

void main() {
  const name = '平板杠铃卧推';
  late final progress = find.bySemanticsLabel(RegExp('^$name，今日已练'));
  final tag = find.byType(FloorLastSet);
  Future<void> tap(WidgetTester t, Finder item) async {
    await t.ensureVisible(item);
    await t.pumpAndSettle();
    await t.tap(item);
    await t.pumpAndSettle();
  }

  Future<MemoryLog> launch(
    WidgetTester t, {
    bool dark = false,
    bool finished = false,
    int count = 3,
  }) async {
    final now = DateTime.now();
    final log = MemoryLog()
      ..rows = [
        TrainingSet(
          '高位下拉',
          20,
          10,
          now,
          workout: 'today',
          finished: finished ? now : null,
        ),
        for (var i = 0; i < count; i++)
          TrainingSet(
            name,
            i == 0 ? 70 : 65,
            i == 0 ? 6 : 10,
            now,
            workout: 'today',
            targetSets: 4,
          ),
      ];
    await t.pumpWidget(
      TrainingApp(
        initialMode: dark ? ThemeMode.dark : ThemeMode.light,
        log: log,
        gymStore: MemoryGym()
          ..options = GymOptions(
            pounds: dark,
            floorSelection: const {TrainingFocus.chest},
          ),
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.text('Floor'));
    await t.ensureVisible(progress);
    await t.pumpAndSettle();
    return log;
  }

  final bars = find.descendant(
    of: find.byType(FloorExerciseProgress),
    matching: find.byType(DecoratedBox),
  );
  testWidgets('首组前切换动作分别保留目标，记组后同步柱条和今日训练', (t) async {
    final log = MemoryLog();
    await t.pumpWidget(
      TrainingApp(
        log: log,
        gymStore: MemoryGym()
          ..options = const GymOptions(floorSelection: {TrainingFocus.chest}),
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.text('Floor'));
    await tap(t, find.text(name));
    expect(find.text('目标 3 组'), findsOneWidget);
    await tap(t, find.byTooltip('减一组'));
    expect(find.text('目标 2 组'), findsOneWidget);
    await tap(t, find.byTooltip('减一组'));
    expect(find.text('目标 1 组'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.text('上斜哑铃卧推'));
    expect(find.text('目标 3 组'), findsOneWidget);
    await tap(t, find.byTooltip('加一组'));
    expect(find.text('目标 4 组'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView).first, const Offset(0, 900));
    await t.pumpAndSettle();
    await tap(t, find.text(name));
    expect(find.text('目标 1 组'), findsOneWidget);
    expect(log.rows, isEmpty);
    await tap(t, find.byTooltip('加一组'));
    await tap(t, find.text('第 1 组'));
    await tap(t, find.byTooltip('减一组'));
    expect(find.text('下一个动作'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(bars, findsOneWidget);
    await tap(t, progress);
    expect(find.bySemanticsLabel('$name，今日已练 1 组，待练 0 组'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await tap(t, find.text(name));
    expect(find.text('目标 1 组'), findsOneWidget);
    expect(log.rows.single.targetSets, 2);
    expect(log.rows.single.finished, isNull);
  });

  testWidgets('三黑一灰等高，末组标签，点进度优先显示该动作，编辑及复制后同步', (t) async {
    final log = await launch(t);
    expect(find.bySemanticsLabel(RegExp('末组 70 kg，6 次')), findsOneWidget);
    expect(bars, findsNWidgets(4));
    final c = Theme.of(t.element(progress)).colorScheme;
    expect(
      t
          .widgetList<DecoratedBox>(bars)
          .map((b) => (b.decoration as BoxDecoration).color),
      [c.onSurface, c.onSurface, c.onSurface, c.outlineVariant],
    );
    for (var i = 0; i < 4; i++) {
      expect(t.getSize(bars.at(i)), const Size(6, 20));
      expect(
        t.getTopLeft(bars.at(i)).dx - t.getTopLeft(bars.first).dx,
        9.0 * i,
      );
    }
    await tap(t, bars.first);
    Finder group(String text) => find.descendant(
      of: find.byType(FloorEditor),
      matching: find.text(text),
    );
    expect(
      t.getTopLeft(group(name)).dy,
      lessThan(t.getTopLeft(group('高位下拉')).dy),
    );
    await tap(t, find.byTooltip('增加次数').at(2));
    await tap(t, find.byTooltip('再来一组').first);
    await tap(t, find.byTooltip('关闭'));
    expect(log.rows, hasLength(5));
    expect(find.bySemanticsLabel(RegExp('末组 70 kg，7 次')), findsOneWidget);
    expect(
      find.bySemanticsLabel('$name，今日已练 4 组，待练 0 组，查看今日训练'),
      findsOneWidget,
    );
    await tap(t, find.text('4 组'));
    await tap(t, find.byTooltip('删除$name第4组'));
    await tap(t, find.byTooltip('关闭'));
    expect(
      find.bySemanticsLabel('$name，今日已练 3 组，待练 1 组，查看今日训练'),
      findsOneWidget,
    );
    expect(find.byTooltip(RegExp('器械占用')), findsNothing);
    final thumbnail = find.descendant(
      of: find.byKey(const ValueKey(name)),
      matching: find.byType(Image),
    );
    await tap(t, thumbnail);
    expect(find.textContaining('暂时被占用'), findsNothing);
    expect(find.bySemanticsLabel('本场已完成 3 组，目标 4 组'), findsOneWidget);
    expect(log.rows, hasLength(4));
  });

  testWidgets('结束不补灰柱，小屏大字深色多组与磅单位', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 740));
    addTearDown(() => t.binding.setSurfaceSize(null));
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await launch(t, dark: true, finished: true, count: 18);
    expect(bars, findsNWidgets(18));
    expect(find.bySemanticsLabel(RegExp('末组 154.3 lb，6 次')), findsOneWidget);
    expect(tag, findsOneWidget);
  });

  testWidgets('结束时未达标不留虚拟待练', (t) async {
    await launch(t, finished: true);
    expect(bars, findsNWidgets(3));
  });

  testWidgets('当天多场只计算本场待练，加练目标优先，未练动作无标签', (t) async {
    final now = DateTime.now();
    final log = MemoryLog()
      ..rows = [
        TrainingSet(name, 0, 12, now, workout: 'new', targetSets: 1),
        TrainingSet(
          name,
          42.5,
          8,
          now,
          workout: 'old',
          targetSets: 4,
          finished: now,
        ),
      ];
    SessionTargets.forVisit(log, 'new').extras[name] = 2;
    await t.pumpWidget(
      TrainingApp(
        log: log,
        gymStore: MemoryGym(),
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.text('Floor'));
    expect(tag, findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('末组 自重，12 次')), findsOneWidget);
    expect(
      find.bySemanticsLabel('$name，今日已练 2 组，待练 1 组，查看今日训练'),
      findsOneWidget,
    );
    await tap(t, find.text(name));
    expect(find.bySemanticsLabel('本场已完成 1 组，目标 2 组'), findsOneWidget);
    expect(log.rows, hasLength(2));
  });
}
