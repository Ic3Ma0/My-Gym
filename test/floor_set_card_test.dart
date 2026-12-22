import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_exercise_progress.dart';
import 'package:forty_five_lb/floor_progress_bar.dart';
import 'package:forty_five_lb/floor_set_card.dart';
import 'package:forty_five_lb/floor_swipe_row.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/training_log.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

void main() {
  testWidgets('收起加号沿用末组，柱条等高等距，逐组编辑与重新打开保持一致', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    const name = '平板杠铃卧推';
    final now = DateTime.now();
    final log = MemoryLog()
      ..rows = [
        for (final (kg, reps) in [(15.0, 5), (25.0, 5), (10.0, 10)])
          TrainingSet(name, kg, reps, now, workout: 'w', targetSets: 2),
      ];
    await t.pumpWidget(
      TrainingApp(
        log: log,
        gymStore: MemoryGym(),
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await tap(find.text('Floor'));
    await tap(find.byType(FloorProgressBar));
    final card = find.byType(FloorSetCard);
    final bars = find.descendant(of: card, matching: find.byType(FloorSetBars));
    final marks = find.descendant(
      of: bars,
      matching: find.byType(DecoratedBox),
    );
    final rows = find.byType(FloorSwipeRow);
    void total(int kg) =>
        expect(find.text('总训练量　$kg kg', findRichText: true), findsOneWidget);
    total(300);
    expect(marks, findsNWidgets(3));
    final rects = [for (var i = 0; i < 3; i++) t.getRect(marks.at(i))];
    expect(rects.map((r) => r.size).toSet(), {const Size(6, 20)});
    expect(rects[1].left - rects[0].right, 3);
    expect(rects[2].left - rects[1].right, 3);
    await tap(find.descendant(of: card, matching: find.text(name)));
    expect(rows, findsNothing);
    await tap(find.byTooltip('再来一组'));
    expect(rows, findsNWidgets(4));
    expect(marks, findsNWidgets(4));
    total(375);
    await tap(find.byTooltip('增加次数').at(1));
    expect(log.rows.map((r) => (r.kg, r.reps)), [
      (15.0, 5),
      (15.0, 5),
      (25.0, 6),
      (10.0, 10),
    ]);
    total(400);
    await tap(find.byTooltip('关闭'));
    await tap(find.byType(FloorProgressBar));
    expect(rows, findsNWidgets(4));
    total(400);
  });

  testWidgets('窄屏深色大字多组保留完整读屏名称，减少动画立即收起', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    const name = '单臂俯身哑铃划船（左右交替）';
    var open = true;
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              disableAnimations: true,
              textScaler: TextScaler.linear(1.6),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: StatefulBuilder(
                builder: (_, setState) => FloorSetCard(
                  name: name,
                  asset: null,
                  done: 12,
                  pending: 1,
                  current: true,
                  expanded: open,
                  toggle: () => setState(() => open = !open),
                  select: () {},
                  remove: null,
                  add: () {},
                  supplement: () {},
                  child: const Text('逐组编辑'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final title = find.bySemanticsLabel('$name，今日已练 12 组，待练 1 组');
    expect(title, findsOneWidget);
    expect(t.getSize(find.byTooltip('再来一组')).width, greaterThanOrEqualTo(48));
    expect(
      find.descendant(
        of: find.byType(FloorSetBars),
        matching: find.byType(DecoratedBox),
      ),
      findsNWidgets(13),
    );
    await t.tap(title);
    await t.pump();
    expect(find.text('逐组编辑'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
