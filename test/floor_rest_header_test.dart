import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/exercise_guide.dart';
import 'package:forty_five_lb/exercise_variants.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_rest_panel.dart';
import 'package:forty_five_lb/floor_training_session.dart';
import 'package:forty_five_lb/set_goal_picker.dart';
import 'package:forty_five_lb/today_training_card.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';

void main() {
  const bench = '上斜杠铃卧推';
  late MemoryLog log;
  setUp(() => log = MemoryLog());

  Future<void> open(
    WidgetTester t, {
    String name = bench,
    GymOptions options = const GymOptions(),
    Brightness brightness = Brightness.light,
    DemoFigure figure = DemoFigure.male,
    double kg = 70,
    int reps = 8,
  }) async {
    await t.binding.setSurfaceSize(const Size(393, 852));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        theme: GymDesign.theme(brightness),
        home: TrainingPage(
          log: log,
          initialExercise: name,
          figure: figure,
          showNavigation: true,
          options: options,
          draft: FloorTrainingSession(
            log.rows.firstOrNull?.workout ??
                DateTime.now().toUtc().toIso8601String(),
            name,
            kg,
            reps,
            log.rows.isNotEmpty,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.tap(f);
    await t.pumpAndSettle();
  }

  final clock = find.byType(FloorRestPanel);
  final first = find.text('第 1 组');

  void checkRest(String name) {
    expect(clock, findsOneWidget);
    expect(find.text(name), findsNothing);
    expect(find.text('上一组'), findsNothing);
    expect(find.byType(ExercisePicture), findsNothing);
    expect(find.bySemanticsLabel('查看$name指导'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('上一组 ')), findsNothing);
    expect(find.byTooltip('跳过休息').hitTestable(), findsOneWidget);
  }

  for (final brightness in Brightness.values) {
    testWidgets('$brightness 休息无动作信息块，倒计时居中，记组和跳过不缩放录入区', (t) async {
      // The default test font has square digits and forces a width fallback.
      await t.runAsync(() async {
        final loader = FontLoader(
          'Barlow',
        )..addFont(rootBundle.load('assets/fonts/barlow/Barlow-ExtraBold.ttf'));
        await loader.load();
      });
      final figure = brightness == Brightness.dark
          ? DemoFigure.female
          : DemoFigure.male;
      await open(t, brightness: brightness, figure: figure);
      expect(find.text(bench), findsOneWidget);
      final guide = find.text('看指导');
      final top = t.getRect(guide);
      final nav = t.getRect(find.text('Floor'));
      final controls = [
        find.byType(SetGoalPicker),
        find.byKey(const ValueKey('weight')),
        find.byKey(const ValueKey('reps')),
        find.byType(TodayTrainingCard),
        find.widgetWithText(FilledButton, '第 1 组'),
      ];
      final before = controls.map(t.getRect).toList();
      await tap(t, first);
      checkRest(bench);
      expect(find.text('70 kg × 8 次'), findsNothing);
      expect(t.getRect(guide), top);
      expect(t.getRect(find.text('Floor')), nav);
      controls.last = find.widgetWithText(FilledButton, '第 2 组');
      for (final (i, control) in controls.indexed) {
        final rect = t.getRect(control);
        expect(rect.height, closeTo(before[i].height, .01));
        if (i != 0) expect(rect.top, closeTo(before[i].top, .01));
        expect(rect.left, greaterThanOrEqualTo(18 - .01));
        expect(rect.right, lessThanOrEqualTo(393 - 18 + .01));
      }
      final goal = t.getRect(controls.first);
      final timer = t.getRect(find.textContaining(RegExp(r'^\d\d:\d\d$')));
      final skip = t.getRect(find.widgetWithText(OutlinedButton, '跳过休息'));
      final gap = timer.top - goal.bottom;
      expect(gap, greaterThan(0));
      expect(goal.top - top.bottom, closeTo(gap, 24));
      expect(t.getTopLeft(find.text('次数')).dy - skip.bottom, closeTo(gap, 2));
      expect(timer.top, greaterThan(goal.bottom));
      expect(timer.height, inInclusiveRange(80, 94));
      expect(timer.width, inInclusiveRange(195, 245));
      expect(timer.center.dx, closeTo(goal.center.dx, .01));
      for (final (label, index) in [('重量 kg', 1), ('次数', 2)]) {
        final text = t.widget<Text>(find.text(label));
        expect(text.textAlign, TextAlign.center);
        expect(
          t.getCenter(find.text(label)).dx,
          closeTo(before[index].center.dx, .01),
        );
      }
      expect(skip.top, greaterThan(timer.bottom));
      expect(skip.height, closeTo(48, .1));
      for (final label in ['−15 秒', '+15 秒']) {
        final control = t.getRect(find.widgetWithText(OutlinedButton, label));
        expect(control.size, skip.size);
        expect(control.center.dy, skip.center.dy);
      }
      expect(skip.bottom, lessThan(t.getRect(find.text('次数')).top));
      final end = t.widget<FloorRestPanel>(clock).clock.end;
      await tap(t, find.byTooltip('增加重量'));
      await tap(t, find.byTooltip('减少次数'));
      checkRest(bench);
      expect(find.bySemanticsLabel('记下第 2 组 · 75 kg × 7 次'), findsOneWidget);
      await t.tap(guide);
      await t.pump();
      await t.pump(const Duration(milliseconds: 420));
      expect(find.text('动作指导'), findsOneWidget);
      final detail = t.widget<ExerciseGuide>(find.byType(ExerciseGuide));
      expect(detail.figure, figure);
      expect(detail.exercise.name, bench);
      await tap(t, find.byType(BackButton).hitTestable().last);
      expect(t.widget<FloorRestPanel>(clock).clock.end, end);
      checkRest(bench);
      expect(log.rows.single.kg, 70);
      await tap(t, find.text('第 2 组'));
      checkRest(bench);
      expect(find.text('75 kg × 7 次'), findsNothing);
      await tap(t, find.text('跳过休息'));
      expect(clock, findsNothing);
      expect(find.text(bench), findsOneWidget);
      controls.last = find.widgetWithText(FilledButton, '第 3 组');
      for (final (i, control) in controls.indexed) {
        expect(t.getRect(control).height, closeTo(before[i].height, .01));
      }
      expect(log.rows.map((row) => row.summary), [
        '75 kg × 7 次',
        '70 kg × 8 次',
      ]);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('休息时收小组数加减号和圆底，外沿仍可点击，计时和实绩不变', (t) async {
    await open(t);
    void checkButtons({required bool resting}) {
      for (final icon in [Icons.remove, Icons.add]) {
        final button = find.descendant(
          of: find.byType(SetGoalPicker),
          matching: find.widgetWithIcon(IconButton, icon),
        );
        final hit = t.getRect(button);
        final circle = t.getRect(
          find.descendant(of: button, matching: find.byType(Material)),
        );
        final symbol = t.getRect(
          find.descendant(of: button, matching: find.byIcon(icon)),
        );
        expect(hit.width, closeTo(48, .01));
        expect(hit.height, closeTo(hit.width, .01));
        expect(circle.width, closeTo(resting ? 32 : 48, .01));
        expect(symbol.width, closeTo(resting ? 16 : 24, .01));
        expect((circle.center - hit.center).distance, lessThan(.01));
        expect((symbol.center - hit.center).distance, lessThan(.01));
      }
    }

    checkButtons(resting: false);
    await tap(t, first);
    checkButtons(resting: true);
    final end = t.widget<FloorRestPanel>(clock).clock.end;
    final row = t.getRect(find.byType(SetGoalPicker));
    final add = row.centerRight - const Offset(4, 0);
    final subtract = row.centerLeft + const Offset(4, 0);
    for (final (point, goal) in [(add, 4), (subtract, 3), (add, 4)]) {
      await t.tapAt(point);
      await t.pumpAndSettle();
      expect(find.text('目标 $goal 组'), findsOneWidget);
      expect(t.widget<FloorRestPanel>(clock).clock.end, end);
      expect(log.rows.single.summary, '70 kg × 8 次');
    }
    await tap(t, find.text('第 2 组'));
    await tap(t, find.text('第 3 组'));
    expect(find.bySemanticsLabel('本场已完成 3 组，目标 4 组'), findsOneWidget);
    checkButtons(resting: true);
    await tap(t, find.text('跳过休息'));
    checkButtons(resting: false);
  });

  testWidgets('切换动作和恢复休息时不带出旧标题，撤销不影响前一组修正值', (t) async {
    await open(t);
    await tap(t, first);
    final state = t.state<TrainingPageState>(find.byType(TrainingPage));
    state.select('上斜哑铃卧推');
    await t.pumpAndSettle();
    checkRest('上斜哑铃卧推');
    expect(find.text(bench), findsNothing);
    state.select(bench);
    await t.pumpAndSettle();
    checkRest(bench);
    await t.pumpWidget(const SizedBox.shrink());
    log.rows = [log.rows.single.corrected(67.5, 9)];
    await open(t, kg: 80);
    checkRest(bench);
    expect(find.text('67.5 kg × 9 次'), findsNothing);
    expect(find.bySemanticsLabel('记下第 2 组 · 80 kg × 8 次'), findsOneWidget);
    await tap(t, find.text('第 2 组'));
    final reopened = t.state<TrainingPageState>(find.byType(TrainingPage));
    reopened.undo();
    await t.pumpAndSettle();
    expect(clock, findsNothing);
    expect(log.rows.single.kg, 67.5);
  });

  for (final (name, kg, label) in [
    ('上斜哑铃卧推', 20.0, '44.1 lb × 8 次'),
    ('引体向上', 0.0, '自重 × 8 次'),
    ('辅助引体向上', 25.0, '辅助 25 kg × 8 次'),
    ('负重引体向上', 10.0, '负重 10 kg × 8 次'),
    ('平板支撑', 0.0, '8 秒'),
  ]) {
    testWidgets('休息中记组按钮保留练法和单位 $name $label', (t) async {
      await open(
        t,
        name: name,
        kg: kg,
        options: GymOptions(pounds: name.contains('哑铃')),
      );
      await tap(t, first);
      checkRest(name);
      expect(find.bySemanticsLabel('记下第 2 组 · $label'), findsOneWidget);
      expect(find.text('看指导').hitTestable(), findsOneWidget);
      if (name.contains('哑铃')) expect(find.text('单只重量 lb'), findsOneWidget);
      expect(log.rows.single.kg, kg);
      expect(log.rows.single.reps, 8);
    });
  }

  testWidgets('同名自定义动作的休息页不借用内置动作图或单位', (t) async {
    const name = '平板支撑';
    await open(
      t,
      name: name,
      options: const GymOptions(custom: {name: CustomMachine('肩部', 10, '')}),
    );
    await tap(t, first);
    checkRest(name);
    expect(find.bySemanticsLabel('记下第 2 组 · 70 kg × 8 次'), findsOneWidget);
    expect(log.rows.single.summary, '70 kg × 8 次');
    expect(find.text('看指导'), findsNothing);
  });
}
