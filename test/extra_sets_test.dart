import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/training_log.dart';

import 'memory_training_stores.dart';
import 'floor_e_motion_test.dart' show deleteLatestSetAndClose;

const name = '引体向上';
const extra = '加练一组';

class _Log extends MemoryLog {
  bool fail = false;
  @override
  Future<void> save(List<TrainingSet> sets) async {
    if (fail) throw StateError('write failure');
    await super.save(sets);
  }
}

void main() {
  late _Log log;
  setUp(() => log = _Log());
  Future<void> open(
    WidgetTester t, {
    void Function(int?, bool)? onLeave,
  }) async {
    await t.pumpWidget(
      MaterialApp(
        home: TrainingPage(
          key: UniqueKey(),
          onLeave: onLeave,
          log: log,
          figure: DemoFigure.male,
          initialExercise: name,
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

  Future<void> goal(
    WidgetTester t,
    int from,
    int to, {
    bool cancel = false,
  }) async {
    final bar = find.bySemanticsLabel(RegExp('本场已完成 [0-9]+ 组，目标 $from 组'));
    final gesture = await t.startGesture(t.getCenter(bar));
    await gesture.moveBy(Offset((to - from) * 40.0, 0));
    await t.pump();
    if (cancel) {
      await gesture.cancel();
    } else {
      await gesture.up();
    }
    await t.pumpAndSettle();
  }

  testWidgets('计划3，实做4、5，防连点、失败重试及连续删除至未达标', (t) async {
    await open(t);
    for (int i = 0; i < 3; i++) {
      await tap(t, find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 自重 × 8 次')));
    }
    expect(find.bySemanticsLabel('本场已完成 3 组，目标 3 组'), findsOneWidget);
    expect(find.text('3/3 组'), findsNothing);
    expect(find.text('下一个动作').hitTestable(), findsOneWidget);
    await tap(t, find.byTooltip('增加重量'));
    await tap(t, find.byTooltip('增加次数'));
    log.fail = true;
    final add = t.getCenter(find.text(extra));
    await t.tapAt(add);
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await t.tapAt(add);
    await t.pumpAndSettle();
    expect(log.rows.length, 3);
    expect(find.textContaining('未能保存'), findsNothing);
    await tap(t, find.text('第 4 组'));
    expect(log.rows.length, 3);
    expect(find.textContaining('未能保存'), findsOneWidget);
    log.fail = false;
    final point = t.getCenter(find.text('第 4 组'));
    await t.tapAt(point);
    await t.pump(const Duration(milliseconds: 100));
    await t.tapAt(point);
    await t.pumpAndSettle();
    expect(log.rows.length, 4);
    expect(log.rows.first.summary, '5 kg × 9 次');
    expect(find.bySemanticsLabel('本场已完成 4 组，目标 4 组'), findsOneWidget);
    await tap(t, find.text(extra));
    expect(log.rows.length, 4);
    await tap(t, find.text('第 5 组'));
    expect(log.rows.length, 5);
    expect(log.rows.map((s) => s.targetSets), everyElement(3));
    expect(find.bySemanticsLabel('本场已完成 5 组，目标 5 组'), findsOneWidget);
    expect(find.textContaining('已练 1 项 · 5 组'), findsNothing);
    for (final count in [4, 3, 2]) {
      await t.tap(find.text('今日训练'));
      await t.pumpAndSettle();
      await deleteLatestSetAndClose(t);
      expect(find.bySemanticsLabel('本场已完成 $count 组，目标 5 组'), findsOneWidget);
    }
    expect(find.text(extra), findsNothing);
    expect(log.rows.length, 2);
  });
  testWidgets('取消不改目标；目标调整只改变计划，换动作后能继续', (t) async {
    int? destination;
    await open(
      t,
      onLeave: (tab, finished) {
        expect(finished, isFalse);
        destination = tab;
      },
    );
    await tap(t, find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 自重 × 8 次')));
    final saved = log.rows.single;
    await goal(t, 3, 12, cancel: true);
    expect(
      find.bySemanticsLabel(RegExp('本场已完成 [0-9]+ 组，目标 3 组')),
      findsOneWidget,
    );
    await goal(t, 3, 1);
    expect(find.text(extra), findsOneWidget);
    await tap(t, find.bySemanticsLabel('本场已完成 1 组，目标 1 组'));
    expect(find.text('目标组数'), findsNothing);
    await tap(t, find.text(extra));
    await goal(t, 2, 12);
    expect(find.bySemanticsLabel('本场已完成 1 组，目标 12 组'), findsOneWidget);
    expect(log.rows, [saved]);
    expect(saved.targetSets, 3);
    await goal(t, 12, 1);
    await tap(t, find.text('下一个动作'));
    expect(find.byType(SnackBar), findsNothing);
    expect(destination, 0);
    await open(t);
    expect(
      find.bySemanticsLabel(RegExp('本场已完成 [0-9]+ 组，目标 1 组')),
      findsOneWidget,
    );
    expect(find.text(extra), findsOneWidget);
    expect(log.rows, [saved]);
  });
  testWidgets('加练不增加下一场目标，老记录不变', (t) async {
    final finish = DateTime.now().subtract(const Duration(days: 1));
    log.rows = [
      for (int i = 1; i <= 5; i++)
        TrainingSet(
          name,
          0,
          8,
          finish.subtract(Duration(minutes: i)),
          targetSets: 3,
          workout: 'old',
          finished: finish,
        ),
    ];
    await open(t);
    expect(
      find.bySemanticsLabel(RegExp('本场已完成 [0-9]+ 组，目标 3 组')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('本场已完成 0 组，目标 3 组'), findsOneWidget);
    expect(log.rows.length, 5);
  });
}
