import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_focus_picker.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/muscle_map.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_overview.dart';
import 'package:forty_five_lb/workout.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

void main() {
  Finder pickerButton(String label) => find.descendant(
    of: find.byType(FloorFocusPicker),
    matching: find.widgetWithText(TextButton, label),
  );

  void expectCount(String name, int count) {
    expect(
      find.descendant(of: pickerButton(name), matching: find.text('$count 组')),
      findsOneWidget,
    );
  }

  test('一次复合训练只记一组，Week 和 Floor 共用协同肌群覆盖', () {
    final now = DateTime(2026, 11, 30, 12);
    final d = TrainingOverview([TrainingSet('平板杠铃卧推', 30, 10, now)], now);
    expect(d.setsPerDay[d.today], 1);
    expect(d.coverage[Muscle.chest], 1);
    expect(d.coverage[Muscle.triceps], .5);
    expect(d.coverage[Muscle.biceps], isNull);
    expect(
      d.ranked({'哑铃'}, null, muscle: Muscle.biceps).map((e) => e.name),
      isNot(contains('哑铃弯举')),
    );
    final configured = GymOptions.fromJson({
      'days': [1, 2, 3, 4],
      'dayFocus': {'1': '下肢', '2': '上肢', '3': '背', '4': '全身'},
    });
    expect(
      GymOptions.fromJson(configured.toJson()).focusOn(1),
      TrainingFocus.legs,
    );
    expect(configured.focusOn(2), isNull);
    expect(
      GymOptions.fromJson(configured.toJson()).focusOn(3),
      TrainingFocus.back,
    );
    expect(configured.focusOn(4), isNull);
    final ranked = d.ranked({}, {TrainingFocus.legs});
    expect(ranked.map(exerciseFocus).toSet(), {TrainingFocus.legs});
    expect(
      ranked
          .where((e) => primaryMuscle(e) == null)
          .map((e) => e.details!.primaryMuscle)
          .toSet(),
      {'内收肌群', '髋屈肌群'},
    );
    final legs = ranked.map(primaryMuscle).whereType<Muscle>().toSet();
    expect(legs, {Muscle.quads, Muscle.hamstrings, Muscle.calves});
    expect(GymOptions.fromJson({}).focusOn(1), isNull);
  });
  testWidgets('多选草稿可取消，胸和三头各有推荐，重启后保留组合和主练组数', (t) async {
    final gym = MemoryGym()
      ..options = const GymOptions(floorSelection: {TrainingFocus.chest});
    final log = MemoryLog()
      ..rows = [TrainingSet('平板杠铃卧推', 40, 8, DateTime.now())];
    Future<void> launch() async {
      await t.pumpWidget(
        TrainingApp(
          gymStore: gym,
          log: log,
          figureStore: MemoryFigureStore(DemoFigure.male),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Floor'));
      await t.pumpAndSettle();
    }

    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    final day = log.rows.single.time;
    await log.todayPlan.save(day, {'杠铃深蹲'}, order: ['平板杠铃卧推', '杠铃深蹲']);
    final plan = await log.todayPlan.layout(day);
    final recorded = log.rows.single;
    final original = gym.options;
    await launch();
    await tap(find.byTooltip('训练部位'));
    await tap(pickerButton('背部'));
    await tap(find.widgetWithText(OutlinedButton, '清空'));
    expect(find.widgetWithText(OutlinedButton, '清空'), findsNothing);
    expect(
      t
          .widget<FilledButton>(find.widgetWithText(FilledButton, '应用选择'))
          .onPressed,
      isNull,
    );
    await tap(find.byTooltip('关闭'));
    expect(gym.options, same(original));
    expect(find.text('胸部'), findsOneWidget);
    await tap(find.byTooltip('训练部位'));
    expectCount('胸部', 1);
    expectCount('三头', 0);
    await tap(pickerButton('三头'));
    await tap(find.text('应用选择（2）'));
    expect(find.byTooltip('训练部位'), findsOneWidget);
    expect(gym.options.floorSelection, {
      TrainingFocus.chest,
      TrainingFocus.triceps,
    });
    expect(log.rows.single, same(recorded));
    expect((await log.todayPlan.layout(day)).matches(plan), isTrue);
    final triceps = find.text('绳索下压');
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('绳索下压')),
        matching: triceps,
      ),
      findsOneWidget,
    );
    await tap(triceps);
    await tap(find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 5 kg × 8 次')));
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pumpWidget(const SizedBox());
    await launch();
    expect(find.text('已练 2 组 · 2 个动作'), findsOneWidget);
    await tap(find.byTooltip('训练部位'));
    expectCount('胸部', 1);
    expectCount('三头', 1);
    expect(find.text('应用选择（2）'), findsOneWidget);
    final saved = gym.options;
    await tap(find.widgetWithText(OutlinedButton, '清空'));
    await t.tapAt(const Offset(10, 10));
    await t.pumpAndSettle();
    expect(find.byType(FloorFocusPicker), findsNothing);
    expect(gym.options, same(saved));
    await tap(find.byTooltip('训练部位'));
    expect(find.text('应用选择（2）'), findsOneWidget);
  });
  testWidgets('无临时占用入口，点击 Week 肌群能进入可用动作并完成目标组', (t) async {
    final log = MemoryLog();
    final gym = MemoryGym()
      ..options = const GymOptions(floorSelection: {TrainingFocus.chest});
    await t.pumpWidget(
      TrainingApp(
        log: log,
        gymStore: gym,
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    Future<void> tap(Finder f) async {
      if (f.evaluate().isEmpty) {
        await t.scrollUntilVisible(
          f,
          170,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      if (f.hitTestable().evaluate().isEmpty) {
        await t.dragUntilVisible(
          f.hitTestable(),
          find.byType(Scrollable).first,
          const Offset(0, -160),
        );
        await t.pumpAndSettle();
      }
      await t.tap(f);
      await t.pumpAndSettle();
    }

    Future<void> switchFocus(String oldFocus, String newFocus) async {
      await tap(find.byTooltip('训练部位'));
      await tap(pickerButton(oldFocus));
      await tap(pickerButton(newFocus));
      await tap(find.text('应用选择（1）'));
    }

    await tap(find.text('Floor'));
    await switchFocus('胸部', '背部');
    expect(find.text('杠铃俯身划船'), findsOneWidget);
    expect(find.text('平板杠铃卧推'), findsNothing);
    await switchFocus('背部', '腿部');
    expect(find.text('杠铃深蹲'), findsOneWidget);
    expect(find.text('杠铃俯身划船'), findsNothing);
    await switchFocus('腿部', '胸部');
    expect(find.byTooltip(RegExp('器械占用')), findsNothing);
    expect(find.textContaining('占用中'), findsNothing);
    expect(gym.excluded, isEmpty);
    expect(find.text('平板杠铃卧推'), findsOneWidget);
    await tap(find.text('Week'));
    await tap(find.text('腿'));
    await tap(find.text('股四头肌'));
    expect(find.text('主练 · 股四头肌'), findsOneWidget);
    expect(find.text('平板杠铃卧推'), findsNothing);
    await tap(find.text('坐姿腿屈伸'));
    final bar = find.bySemanticsLabel(RegExp('本场已完成 .*，目标 .* 组'));
    await t.ensureVisible(bar);
    await t.pumpAndSettle();
    await t.drag(bar, Offset(-80, 0));
    await t.pumpAndSettle();
    await tap(find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 5 kg × 8 次')));
    await tap(find.text('下一个动作'));
    expect(find.byType(SnackBar), findsNothing);
    expect(log.rows.single.exercise, '坐姿腿屈伸');
    await tap(find.byTooltip('训练部位'));
    expectCount('腿部', 1);
  });
}
