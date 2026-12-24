import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_progress_bar.dart';
import 'package:forty_five_lb/floor_swipe_row.dart';
import 'package:forty_five_lb/today_training_plan.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';

const a = '平板杠铃卧推', b = '杠铃深蹲', c = '卷腹';

class _Plan extends TodayTrainingPlan {
  TodayArrangement stored = const TodayArrangement({a, b, c}, [b, a, c]);
  Completer<void>? reading, writing;
  bool failRead = false, failRollback = false;
  @override
  Future<TodayArrangement> layout(DateTime day) async {
    await reading?.future;
    if (failRead) throw StateError('read');
    return stored;
  }

  @override
  Future<void> save(
    DateTime day,
    Set<String> names, {
    List<String> order = const [],
    Set<String> removed = const {},
  }) async {
    await writing?.future;
    if (failRollback && names.contains(a)) throw StateError('restore');
    stored = TodayArrangement({...names}, [...order], {...removed});
  }
}

class _Log extends MemoryLog {
  bool fail = false;
  @override
  Future<void> save(List<TrainingSet> sets) async {
    if (fail) throw StateError('log');
    await super.save(sets);
  }
}

void main() {
  final now = DateTime(2026, 12, 24, 15);
  late _Plan plan;
  late _Log log;
  setUp(() {
    plan = _Plan();
    log = _Log()
      ..rows = [
        TrainingSet(b, 30, 8, now, workout: 'visit'),
        TrainingSet(
          a,
          20,
          8,
          now.subtract(const Duration(minutes: 1)),
          workout: 'visit',
        ),
      ];
  });
  Future<void> open(WidgetTester t) async {
    await t.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showFloorEditor(
                ctx,
                FloorEditor(
                  rows: log.rows,
                  now: now,
                  currentTime: () => now,
                  current: a,
                  currentId: 'visit',
                  log: log,
                  store: plan,
                  options: const GymOptions(),
                  figure: DemoFigure.male,
                  onSaved: (_) {},
                  onSelect: (_) {},
                ),
              ),
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('打开'));
    await t.pumpAndSettle();
  }

  Future<void> swipe(WidgetTester t, String name) async {
    await t.drag(find.byTooltip('训练$name'), const Offset(-120, 0));
    await t.pumpAndSettle();
  }

  testWidgets('1 记录与补偿写入都失败，存储恢复后重试并重开仍为 ABC', (t) async {
    await open(t);
    log.fail = plan.failRollback = true;
    await swipe(t, a);
    expect(log.rows, hasLength(2));
    expect(find.textContaining('未能保存'), findsOneWidget);
    log.fail = plan.failRollback = false;
    expect(find.text('重试安排'), findsOneWidget);
    await t.tap(find.text('重试安排'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    await open(t);
    expect(plan.stored.names.toList(), [a, b, c]);
    expect(plan.stored.removed, isEmpty);
    expect(plan.stored.order, [b, a, c]);
    expect(find.byKey(const ValueKey('当前动作-$a')), findsOneWidget);
    await swipe(t, c);
    expect(plan.stored.names.toList(), [a, b]);
  });

  testWidgets('1b 补偿失败后关闭重试，持续失败时保留原安排并防止下一次删除', (t) async {
    await open(t);
    log.fail = plan.failRollback = true;
    await swipe(t, a);
    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    expect(find.byType(FloorEditor), findsOneWidget);
    expect(find.byKey(const ValueKey('当前动作-$a')), findsOneWidget);
    log.fail = false;
    await swipe(t, b);
    expect(log.rows, hasLength(2));
    plan.failRollback = false;
    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    expect(find.byType(FloorEditor), findsNothing);
    expect(plan.stored.names.toList(), [a, b, c]);
    expect(plan.stored.removed, isEmpty);
  });

  testWidgets('1c 补偿失败后面板被重新创建，先恢复快照再接收修改', (t) async {
    await open(t);
    log.fail = plan.failRollback = true;
    await swipe(t, a);
    log.fail = plan.failRollback = false;
    await open(t);
    expect(plan.stored.names.toList(), [a, b, c]);
    expect(plan.stored.removed, isEmpty);
    await swipe(t, b);
    expect(plan.stored.names.toList(), [a, c]);
    expect(log.rows.single.exercise, a);
  });

  testWidgets('2 读取手排未完成时点结束，等待 BA 后写入成绩单和历史', (t) async {
    plan.reading = Completer<void>();
    await open(t);
    await t.tap(find.text('结束训练'));
    await t.pumpAndSettle();
    final premature = log.rows.first.finished;
    plan.reading!.complete();
    await t.pumpAndSettle();
    expect(log.rows.map((r) => r.exerciseRank), [0, 1]);
    expect(premature, isNull);
    expect(log.rows.first.finished, now);
    expect(
      t.getTopLeft(find.text(b)).dy,
      lessThan(t.getTopLeft(find.text(a)).dy),
    );
    final history = log.rows
        .map((r) => TrainingSet.fromJson(r.toJson()))
        .toList();
    expect(displayExercises(history).toList(), [b, a]);
  });

  testWidgets('3 安排读取失败禁止删除本场和结束，重试后可移除 B 且重开不复现', (t) async {
    plan.failRead = true;
    await open(t);
    await swipe(t, b);
    await swipe(t, a);
    expect(log.rows, hasLength(2));
    expect(find.text('重试安排'), findsOneWidget);
    await t.tap(find.text('结束训练'));
    await t.pumpAndSettle();
    expect(log.rows.first.finished, isNull);
    plan.failRead = false;
    await t.tap(find.text('重试安排'));
    await t.pumpAndSettle();
    await swipe(t, b);
    expect(log.rows.single.exercise, a);
    expect(plan.stored.names, {a, c});
    await open(t);
    expect(find.byTooltip('训练$b'), findsNothing);
  });

  testWidgets('4 C 保存期间划 A 单组，行回到原位且之后仍可正常滑删', (t) async {
    await open(t);
    final line = find.byType(FloorSwipeRow).first;
    final icon = find.byTooltip('删除平板杠铃卧推第1组');
    final x = t.getCenter(icon).dx;
    plan.writing = Completer<void>();
    await swipe(t, c);
    await t.drag(line, const Offset(-125, 0));
    await t.pumpAndSettle();
    plan.writing!.complete();
    await t.pumpAndSettle();
    expect(log.rows, hasLength(2));
    expect(t.getCenter(icon).dx, closeTo(x, .01));
    expect(plan.stored.names, {a, b});
    await t.drag(line, const Offset(-125, 0));
    await t.pumpAndSettle();
    expect(log.rows.single.exercise, b);
  });
}
