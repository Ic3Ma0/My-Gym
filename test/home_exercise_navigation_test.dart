import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/navigation_home.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';

void main() {
  const bench = '平板杠铃卧推';
  final now = DateTime(2026, 12, 26, 12);
  Future<void> mount(WidgetTester t, MemoryLog log, {MemoryGym? gym}) async {
    await t.binding.setSurfaceSize(const Size(393, 851));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        theme: GymDesign.theme(),
        home: NavigationHome(
          currentTime: () => now,
          log: log,
          gymStore: gym ?? MemoryGym(),
          figure: DemoFigure.male,
          onSaveFigure: (_) async {},
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  final finished = TrainingSet(
    bench,
    20,
    8,
    DateTime(2026, 12, 26, 10),
    workout: 'am',
    finished: DateTime(2026, 12, 26, 11),
    targetSets: 3,
  );
  final page = find.byType(TrainingPage);

  testWidgets('Home 点挑战直接进入对应动作，返回再进保留未记组的草稿', (t) async {
    final log = MemoryLog()..rows = [finished];
    await mount(t, log);
    final challenge = find.textContaining('加重进度');
    await tap(t, challenge);
    final first = t.state<TrainingPageState>(page);
    expect(first.exercise, bench);
    expect(first.workoutId, isNot('am'));
    await tap(t, find.byTooltip('增加次数'));
    await tap(t, find.byTooltip('增加重量'));
    final draft = first.draft!;
    await tap(t, find.text('Home'));
    await tap(t, challenge);
    final reopened = t.state<TrainingPageState>(page).draft!;
    expect(
      (reopened.id, reopened.name, reopened.kg, reopened.reps),
      (draft.id, bench, draft.kg, draft.reps),
    );
    expect(log.rows, [finished]);
  });

  testWidgets('跨动作查看挑战保留原草稿，反复切换后只保存挑战的实际输入', (t) async {
    const dumbbell = '平板哑铃卧推';
    final log = MemoryLog()..rows = [finished];
    await mount(t, log);
    for (final label in ['开始训练', '沿用上次 · 胸', '应用选择（1）', dumbbell]) {
      await tap(t, find.text(label).first);
    }
    await tap(t, find.byTooltip('增加重量'));
    await tap(t, find.byTooltip('增加次数'));
    final id = t.state<TrainingPageState>(page).workoutId!;
    void verify(String name, double kg, int reps) {
      final state = t.state<TrainingPageState>(page);
      expect(
        (state.workoutId, state.exercise, state.kg, state.reps),
        (id, name, kg, reps),
      );
    }

    verify(dumbbell, 10, 9);
    for (var pass = 0; pass < 3; pass++) {
      await tap(t, find.text('Home'));
      await tap(t, find.textContaining('下次 20 kg'));
      if (pass == 2) {
        verify(bench, 25, 10);
        break;
      }
      verify(bench, 20, 8);
      if (pass == 1) {
        await tap(t, find.byTooltip('增加重量'));
        await tap(t, find.byTooltip('增加次数'));
        await tap(t, find.byTooltip('增加次数'));
      }
      await tap(t, find.text('Home'));
      await tap(t, find.text('Floor'));
      await tap(t, find.text(dumbbell).first);
      verify(dumbbell, 10, 9);
      expect(log.rows, [finished]);
    }
    await tap(t, find.bySemanticsLabel('记下第 1 组 · 25 kg × 10 次'));
    expect(log.rows, hasLength(2));
    final saved = log.rows.first;
    expect(
      (saved.workout, saved.exercise, saved.kg, saved.reps),
      (id, bench, 25, 10),
    );
    await tap(t, find.text('Home'));
    await tap(t, find.text('继续训练'));
    verify(bench, 25, 10);
    expect(log.rows, hasLength(2));
    expect(find.bySemanticsLabel('记下第 2 组 · 25 kg × 10 次'), findsOneWidget);

    // Removing the saved visit must not resurrect its pre-save challenge.
    await tap(t, find.text('Floor'));
    await tap(t, find.text('已练 2 组 · 1 个动作'));
    await tap(t, find.byTooltip('删除平板杠铃卧推第2组'));
    await tap(t, find.byTooltip('关闭'));
    await tap(t, find.text('Home'));
    await tap(t, find.textContaining('下次 20 kg'));
    final fresh = t.state<TrainingPageState>(page);
    expect((fresh.exercise, fresh.kg, fresh.reps), (bench, 20, 8));
    expect(log.rows, [finished]);
  });

  for (final custom in [false, true]) {
    final name = custom ? '自定义推胸机' : bench;
    testWidgets('Home 历史挑战按原名直达，保留器械排除和自定义设置 $name', (t) async {
      final gym = MemoryGym()
        ..excluded = {'杠铃架'}
        ..options = const GymOptions(
          custom: {'自定义推胸机': CustomMachine('胸部', 15, '')},
        );
      final row = TrainingSet(
        name,
        20,
        8,
        finished.time,
        workout: finished.workout,
        finished: finished.finished,
        targetSets: 3,
      );
      final log = MemoryLog()..rows = [row];
      await mount(t, log, gym: gym);
      await tap(t, find.textContaining('加重进度'));
      final state = t.state<TrainingPageState>(page);
      expect((state.exercise, state.kg, state.reps), (name, 20, 8));
      expect(state.workoutId, isNot(finished.workout));
      if (custom) expect(find.text('看指导'), findsNothing);
      await tap(t, find.text('Home'));
      expect(log.rows, [row]);
      expect(gym.excluded, {'杠铃架'});
      expect(gym.options.custom.keys, ['自定义推胸机']);
    });
  }

  testWidgets('进行中保留继续入口，返回本场最后动作及其草稿', (t) async {
    final last = TrainingSet(
      '高位下拉',
      35,
      7,
      DateTime(2026, 12, 26, 11, 30),
      workout: 'pm',
    );
    final log = MemoryLog()..rows = [last, finished];
    await mount(t, log);
    expect(find.textContaining('加重进度'), findsNothing);
    await tap(t, find.text('继续训练'));
    final state = t.state<TrainingPageState>(page);
    expect(state.workoutId, 'pm');
    expect(state.exercise, last.exercise);
    await tap(t, find.byTooltip('增加次数'));
    await tap(t, find.text('Home'));
    await tap(t, find.text('继续训练'));
    final draft = t.state<TrainingPageState>(page).draft!;
    expect((draft.id, draft.name, draft.reps), ('pm', last.exercise, 8));
    expect(log.rows, [last, finished]);
  });
}
