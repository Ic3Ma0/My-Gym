import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/data_backup.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_progress_bar.dart';
import 'package:forty_five_lb/today_set_editor.dart';
import 'package:forty_five_lb/routine_page.dart';
import 'package:forty_five_lb/today_training_plan.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:forty_five_lb/workout_routine.dart';

import 'memory_training_stores.dart';

const a = '平板杠铃卧推', b = '宽握高位下拉', c = '坐姿绳索划船';
final routine = WorkoutRoutine('背部训练', {b: 5, c: 2});
final initial = TodayArrangement(
  const {},
  const [],
  const {},
  RoutineState(library: [routine]),
);

class _Plan extends TodayTrainingPlan {
  TodayArrangement value = initial;
  bool fail = false;
  @override
  Future<TodayArrangement> layout(DateTime day) async => value;
  @override
  Future<void> replace(
    DateTime day,
    TodayArrangement before,
    TodayArrangement after,
  ) async {
    if (fail) throw StateError('disk');
    if (!value.matches(before)) throw const PlanConflict();
    value = after;
  }
}

void main() {
  test('旧安排兼容，跨日只保留模板，恢复 JSON 保留顺序组数，过期提交不覆盖', () async {
    final dir = await Directory.systemTemp.createTemp('mygym-routines-');
    addTearDown(() => dir.delete(recursive: true));
    final today = DateTime(2026, 12, 30);
    final log = TrainingLog(directory: dir);
    final store = log.todayPlan;
    await store.save(today, {a});
    final old = await store.layout(today);
    final next = old.use(routine, visible: [a], logged: {}, replace: true);
    await store.replace(today, old, next);
    await expectLater(
      store.replace(today, old, initial),
      throwsA(isA<PlanConflict>()),
    );
    await store.save(today, next.names, order: [c, b]);
    final reloaded = await log.todayPlan.layout(today);
    expect(reloaded.order, [c, b]);
    expect(reloaded.routines.active!.exercises, {b: 5, c: 2});
    expect(reloaded.routines.library.single.exercises.keys, [b, c]);
    final backup = await BackupStore(log, dir).snapshot();
    final restored = GymBackup.decode(backup.encode());
    expect(
      RoutineState.fromJson(restored.plan!).matches(reloaded.routines),
      isTrue,
    );
    final tomorrow = today.add(const Duration(days: 1));
    await store.save(tomorrow, {a});
    final fresh = await store.layout(tomorrow);
    expect(fresh.routines.active, isNull);
    expect(fresh.routines.library.single.exercises.keys, [b, c]);
    expect(fresh.names, {a});
    expect(await log.read(), isEmpty);
  });
  test('追加跳过重复，替换只换待练。编辑、删除模板不影响当天快照', () {
    final current = TodayArrangement({a, b}, [a, b]);
    final appended = current.use(
      routine,
      visible: [a, b],
      logged: {a},
      replace: false,
    );
    expect(appended.order, [a, b, c]);
    final replaced = current.use(
      routine,
      visible: [b, a],
      logged: {a},
      replace: true,
    );
    expect(replaced.order, [a, b, c]);
    expect(replaced.routines.active!.exercises, {b: 5, c: 2});
    final state = replaced.routines
        .recent(WorkoutRoutine('背部训练', {c: 1}))
        .without('背部训练');
    expect(state.library, isEmpty);
    expect(state.active!.exercises, {b: 5, c: 2});
    expect(() => WorkoutRoutine('非法', {a: 13}), throwsFormatException);
    expect(
      () => RoutineState.fromJson({
        'routines': [routine.toJson(), routine.toJson()],
      }),
      throwsFormatException,
    );
  });
  late _Plan store;
  late MemoryLog log;
  setUp(() {
    store = _Plan();
    log = MemoryLog();
  });
  Future<void> open(WidgetTester t, {bool small = false}) async {
    await t.binding.setSurfaceSize(
      small ? const Size(320, 640) : const Size(390, 844),
    );
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        theme: GymDesign.theme(small ? Brightness.dark : Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(small ? 1.5 : 1),
            disableAnimations: small,
          ),
          child: child!,
        ),
        home: TrainingPage(
          log: log,
          plan: store,
          figure: DemoFigure.male,
          initialExercise: a,
          showNavigation: true,
        ),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, '今日训练');
  }

  testWidgets('今日没有动作时只能新建，不能保存空安排', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: RoutineShelf(
            library: [],
            figure: DemoFigure.male,
            options: GymOptions(),
            hasToday: false,
          ),
        ),
      ),
    );
    expect(find.text('新建').hitTestable(), findsOneWidget);
    expect(find.text('保存今日安排'), findsNothing);
    expect(find.text('存为计划'), findsNothing);
  });

  testWidgets('从今天保存、改名、编辑目标、复制、搜索、删除，不写实绩', (t) async {
    await open(t);
    expect(find.text('存为计划'), findsNothing);
    expect(find.text('保存今日安排'), findsNothing);
    expect(find.textContaining('个动作的顺序和目标组数'), findsNothing);
    await tap(t, '计划');
    final create = find.widgetWithText(TextButton, '新建计划');
    final save = find.widgetWithText(TextButton, '保存今日安排');
    expect(t.getCenter(create).dy, closeTo(t.getCenter(save).dy, 1));
    expect(t.getRect(save).top, lessThan(t.getRect(find.text('最近计划')).top));
    expect(t.getSize(save).height, greaterThanOrEqualTo(48));
    await hit(t, save);
    expect(find.text('存为计划'), findsOneWidget);
    await t.enterText(find.byType(TextField), '上肢日');
    await hit(t, find.byTooltip('增加平板杠铃卧推目标组数'));
    store.fail = true;
    await tap(t, '保存计划');
    expect(find.textContaining('计划未保存'), findsOneWidget);
    store.fail = false;
    await tap(t, '保存计划');
    expect(store.value.routines.library.first.exercises, {a: 4});
    await hit(t, find.byTooltip('编辑上肢日'));
    await tap(t, '选择动作');
    await t.enterText(find.byType(TextField), '坐姿绳索划船');
    await t.pumpAndSettle();
    await hit(t, find.text(c, findRichText: true).first);
    await tap(t, '保存安排');
    await hit(t, find.byTooltip('上移坐姿绳索划船'));
    await tap(t, '保存修改');
    expect(store.value.routines.library.first.exercises.keys, [c, a]);
    await tap(t, '上肢日');
    await tap(t, '另存一份');
    await tap(t, '保存计划');
    await tap(t, '上肢日 副本');
    await tap(t, '删除计划');
    await tap(t, '删除计划');
    expect(store.value.routines.library.length, 2);
    expect(log.rows, isEmpty);
  });
  testWidgets('替换待练、撤销、重新使用后进入训练，第一组写入计划的目标组数', (t) async {
    await open(t);
    Future<void> use() async {
      await tap(t, '计划');
      await tap(t, '使用');
      await tap(t, '替换待练动作');
    }

    await use();
    expect(store.value.order, [b, c]);
    await tap(t, '撤销');
    expect(store.value.matches(initial), isTrue);
    await use();
    await hit(t, find.byTooltip('训练$b'));
    expect(find.bySemanticsLabel('本场已完成 0 组，目标 5 组'), findsOneWidget);
    await hit(t, find.bySemanticsLabel(RegExp('记下第 1 组')));
    expect(log.rows.single.targetSets, 5);
    expect(log.rows.single.exercise, b);
  });
  testWidgets('Floor 草稿套用计划、撤销、重开并补记第一组同步目标', (t) async {
    final now = DateTime.now();
    final id = now.toUtc().toIso8601String();
    final targets = SessionTargets.forVisit(log, id);
    targets.goals[b] = 3;
    store.value = TodayArrangement({b}, [b], {}, initial.routines);
    Future<void> panel() async {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FloorEditor(
              key: UniqueKey(),
              rows: log.rows,
              now: now,
              log: log,
              store: store,
              currentId: id,
              options: const GymOptions(),
              figure: DemoFigure.male,
              onSaved: (_) {},
              onSelect: (_) {},
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    Future<void> use() async {
      await tap(t, '计划');
      await tap(t, '使用');
      await tap(t, '替换待练动作');
    }

    await panel();
    await use();
    expect(targets.goals[b], 5);
    await tap(t, '撤销');
    expect(targets.goals[b], 3);
    await use();
    await panel();
    await hit(t, find.byTooltip('补记一组').first);
    expect(t.widget<TodaySetEditor>(find.byType(TodaySetEditor)).goal, 5);
    await tap(t, '补记一组');
    expect(log.rows.single.exercise, b);
    expect(log.rows.single.targetSets, 5);
  });

  testWidgets('炭灰小屏大字，计划库从空白新建、跨动作选择和追加', (t) async {
    await open(t, small: true);
    await tap(t, '计划');
    expect(find.text('保存今日安排').hitTestable(), findsOneWidget);
    expect(
      t.getRect(find.text('新建计划')).overlaps(t.getRect(find.text('保存今日安排'))),
      isFalse,
    );
    await tap(t, '全部计划');
    await tap(t, '新建计划');
    await t.enterText(find.byType(TextField), '上肢');
    await tap(t, '选择动作');
    await t.enterText(find.byType(TextField), c);
    await t.pumpAndSettle();
    await hit(t, find.text(c, findRichText: true).first);
    await tap(t, '保存安排');
    await tap(t, '保存计划');
    expect(store.value.routines.library.first.exercises, {c: 3});
    await hit(t, find.text('使用').first);
    await tap(t, '追加 1 个新动作');
    expect(store.value.order, [a, c]);
    expect(t.takeException(), isNull);
  });
}

Future<void> tap(WidgetTester t, String label) => hit(t, find.text(label).last);
Future<void> hit(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}
