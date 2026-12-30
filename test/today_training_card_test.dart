import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/floor_progress_bar.dart';
import 'package:forty_five_lb/floor_set_card.dart';
import 'package:forty_five_lb/floor_swipe_row.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:forty_five_lb/today_training_plan.dart';
import 'package:forty_five_lb/training_log.dart';

import 'memory_training_stores.dart';
import 'floor_e_motion_test.dart' show deleteLatestSetAndClose;

class _Plan extends TodayTrainingPlan {
  Set<String> hidden = {};
  Set<String> names = {};
  bool fail = false;
  @override
  Future<TodayArrangement> layout(DateTime day) async =>
      TodayArrangement({...names}, const [], hidden);
  @override
  Future<void> save(
    DateTime day,
    Set<String> next, {
    List<String> order = const [],
    Set<String> removed = const {},
  }) async {
    if (fail) throw StateError('disk');
    hidden = removed;
    names = {...next};
  }
}

class _Log extends MemoryLog {
  bool fail = false;
  @override
  Future<void> save(List<TrainingSet> sets) async {
    if (fail) throw StateError('disk');
    await super.save(sets);
  }
}

const a = '平板杠铃卧推', b = '上斜杠铃卧推';
void main() {
  late _Plan plan;
  late _Log log;
  setUp(() {
    plan = _Plan();
    log = _Log();
  });
  Future<void> start(WidgetTester t, {double scale = 1}) async {
    await t.pumpWidget(
      MaterialApp(
        theme: GymDesign.theme(),
        builder: (ctx, child) => MediaQuery(
          data: MediaQuery.of(ctx)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: TrainingPage(
          log: log,
          plan: plan,
          figure: DemoFigure.male,
          initialExercise: a,
          showNavigation: true,
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String text) async {
    final target =
        (text.startsWith('记下 ')
                ? find.bySemanticsLabel(
                    RegExp('记下第 [0-9]+ 组 · ${text.substring(3)}'),
                  )
                : find.text(text))
            .last;
    await t.ensureVisible(target);
    await t.tap(target);
    await t.pumpAndSettle();
  }

  Future<void> swipe(WidgetTester t, String name) async {
    await t.drag(find.byTooltip('训练$name'), const Offset(-180, 3));
    await t.pumpAndSettle();
    expect(find.text('移除'), findsNothing);
  }

  void expectSilentRemoval() {
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.textContaining('已移除'), findsNothing);
    expect(find.text('撤销'), findsNothing);
    expect(find.text('移除'), findsNothing);
  }

  testWidgets('标题与单组共用阈值，短滑、取消和右滑回弹，到位松手才退场', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    plan.names = {a, b};
    await start(t);
    await tap(t, '今日训练');
    final header = find.byType(FloorSwipeHeader).first;
    final center = t.getCenter(header);
    final limit = t.getSize(header).width * .21;
    Finder background(Color color) => find.descendant(
      of: header,
      matching: find.byWidgetPredicate(
        (w) => w is ColoredBox && w.color == color,
      ),
    );
    for (final dx in [1 - limit, -limit - 1, 120.0]) {
      final finger = await t.startGesture(center);
      await finger.moveBy(Offset(dx, 0));
      await t.pump();
      if (dx < 0) {
        expect(
          background(
            dx.abs() >= limit
                ? const Color(0xffc73332)
                : const Color(0x1ce94639),
          ),
          findsOneWidget,
        );
      }
      if (dx < -limit) {
        await finger.cancel();
      } else {
        await finger.up();
      }
      await t.pumpAndSettle();
      expect(plan.names, {a, b});
      expect(plan.hidden, isEmpty);
      expect(t.getCenter(header), center);
      expectSilentRemoval();
    }
    final finger = await t.startGesture(center);
    await finger.moveBy(Offset(-limit - 1, 0));
    await t.pump();
    expect(plan.hidden, isEmpty);
    final y = t.getTopLeft(find.byTooltip('训练$b')).dy;
    await finger.up();
    await t.pump();
    await t.pump(const Duration(milliseconds: 170));
    expect(t.getTopLeft(find.byTooltip('训练$b')).dy, lessThan(y));
    expect(find.byTooltip('训练$a'), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.byTooltip('训练$a'), findsNothing);
    expect(plan.hidden, {a});
  });

  testWidgets('展开时单组左滑仅减一组，右滑标题不复制，加组后划标题才整卡移除', (t) async {
    plan.names = {a, b};
    await start(t);
    await tap(t, '记下 20 kg × 8 次');
    await tap(t, '今日训练');
    await t.tap(find.byTooltip('再来一组'));
    await t.pumpAndSettle();
    expect(log.rows, hasLength(2));
    await t.drag(find.byType(FloorSwipeRow).first, const Offset(-125, 0));
    await t.pumpAndSettle();
    expect(log.rows, hasLength(1));
    expect(plan.names, {a, b});
    await t.drag(find.byType(FloorSwipeHeader).first, const Offset(120, 0));
    await t.pumpAndSettle();
    expect(log.rows, hasLength(1));
    await t.tap(find.byTooltip('再来一组'));
    await t.pumpAndSettle();
    expect(log.rows, hasLength(2));
    await swipe(t, a);
    expect(log.rows, isEmpty);
    expect(plan.names, {b});
    expectSilentRemoval();
  });

  testWidgets('当前唯一零组左滑松手直接移除、重开不复现、可重新添加', (t) async {
    await start(t);
    await tap(t, '今日训练');
    expect(plan.hidden, isEmpty);
    await swipe(t, a);
    expect(find.byType(FloorSetCard), findsNothing);
    expectSilentRemoval();
    expect(plan.hidden, {a});
    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    await tap(t, '今日训练');
    expect(find.byType(FloorSetCard), findsNothing);
    await tap(t, '动作');
    await tap(t, a);
    await tap(t, '保存安排');
    expect(plan.hidden, isEmpty);
    expect(find.byType(FloorSetCard), findsOneWidget);
    expect(log.rows, isEmpty);
  });

  testWidgets('减少动画时移除临时动作，主动再记后恢复高亮并保持选中', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await start(t);
    await tap(t, '今日训练');
    await swipe(t, a);
    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    await tap(t, '记下 20 kg × 8 次');
    plan.names = {b};
    await tap(t, '今日训练');
    expect(find.byKey(const ValueKey('当前动作-$a')), findsOneWidget);
    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    expect(log.rows.single.exercise, a);
    expect(find.text(a), findsNothing);
    await tap(t, '跳过休息');
    expect(find.text(a), findsOneWidget);
  });

  testWidgets('已排零组移除失败不消失，成功后切到下一动作', (t) async {
    plan.names = {a, b};
    await start(t);
    await tap(t, '今日训练');
    plan.fail = true;
    await swipe(t, b);
    expect(find.byType(FloorSetCard), findsNWidgets(2));
    expect(find.textContaining('安排未能保存'), findsOneWidget);
    plan.fail = false;
    await swipe(t, a);
    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    expect(find.text(b), findsOneWidget);
    await tap(t, '今日训练');
    expect(find.byTooltip('训练$a'), findsNothing);
    expect(plan.names, {b});
  });

  testWidgets('本场有组左滑松手写入、失败回滚，成功后重开不复现', (t) async {
    plan.names = {a, b};
    await start(t);
    await tap(t, '记下 20 kg × 8 次');
    await tap(t, '今日训练');
    final original = log.rows.single;
    final gesture = await t.startGesture(
      t.getCenter(find.byType(FloorSwipeHeader).first),
    );
    await gesture.moveBy(const Offset(-100, 0));
    await t.pump();
    expect(log.rows.single, same(original));
    expect(plan.names, {a, b});
    log.fail = true;
    await gesture.up();
    await t.pumpAndSettle();
    expect(find.textContaining('未能保存'), findsOneWidget);
    expect(log.rows.single, same(original));
    expect(plan.names, {a, b});
    expect(plan.hidden, isEmpty);
    expect(find.byTooltip('训练$a'), findsOneWidget);
    log.fail = false;
    await swipe(t, a);
    expectSilentRemoval();
    expect(log.rows, isEmpty);
    expect(find.byTooltip('训练$a'), findsNothing);
    expect(find.text('0 个动作', findRichText: true), findsOneWidget);
    expect(plan.names, {b});
    expect(plan.hidden, {a});
    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    await tap(t, '今日训练');
    expect(find.byTooltip('训练$a'), findsNothing);
    expect(find.byTooltip('训练$b'), findsOneWidget);
    expectSilentRemoval();
  });

  for (final dark in [false, true]) {
    testWidgets('今日训练 A 版三项同排，零值、千分位和大额磅数 dark=$dark', (t) async {
      final width = dark ? 320.0 : 390.0;
      await t.binding.setSurfaceSize(Size(width, 640));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final now = DateTime(2026, 12, 24, 12);
      Future<void> check(List<TrainingSet> rows, List<String> labels) async {
        await t.pumpWidget(
          MaterialApp(
            theme: GymDesign.theme(dark ? Brightness.dark : Brightness.light),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(dark ? 1.8 : 1)),
              child: child!,
            ),
            home: Scaffold(
              body: FloorEditor(
                key: UniqueKey(),
                rows: rows,
                now: now,
                log: log,
                store: plan,
                insight: '训练提示',
                options: GymOptions(pounds: dark),
                figure: DemoFigure.male,
                onSaved: (_) {},
                onSelect: (_) {},
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.byIcon(Icons.info_outline), findsNothing);
        expect(find.text('动作'), findsOneWidget);
        expect(find.byTooltip('关闭'), findsOneWidget);
        final metrics = [
          for (final label in labels)
            find.byWidgetPredicate(
              (w) => w is Text && w.textSpan?.toPlainText() == label,
            ),
        ];
        final rects = metrics.map((f) {
          final span = t.widget<Text>(f).textSpan! as TextSpan;
          expect(
            span.style!.fontSize,
            greaterThan(span.children!.single.style!.fontSize!),
          );
          expect(span.style!.fontWeight, FontWeight.w800);
          final box = t.renderObject<RenderBox>(f);
          return Rect.fromPoints(
            box.localToGlobal(Offset.zero),
            box.localToGlobal(box.size.bottomRight(Offset.zero)),
          );
        }).toList();
        expect(rects.first.left, closeTo(width * .06, 1));
        expect(rects.last.right, closeTo(width * .94, 1));
        expect(rects.first.right, lessThan(rects[1].left));
        expect(rects[1].right, lessThan(rects.last.left));
        for (final r in rects) {
          expect(r.top, closeTo(rects.first.top, 1));
        }
        expect(t.takeException(), isNull);
      }

      await check([], ['0 个动作', '0 组', dark ? '0 lb' : '0 kg']);
      if (dark) {
        await check(
          [TrainingSet(a, 1234.567, 1000, now)],
          ['1 个动作', '1 组', '2,721,754.3 lb'],
        );
      } else {
        await check(
          [
            for (int i = 0; i < 11; i++)
              TrainingSet('动作${i % 5}', i == 0 ? 95 : 40, i == 0 ? 1 : 10, now),
          ],
          ['5 个动作', '11 组', '4,095 kg'],
        );
      }
    });
  }

  testWidgets('小屏深色大字，排序可滚动，保存失败回退，退出保留展开及加组', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    plan.names = {a, b, '高位下拉', '卷腹', '绳索下压', '引体向上', '杠铃弯举', '坐姿腿屈伸'};
    final now = DateTime.now();
    log.rows = [TrainingSet(a, 20, 8, now, workout: 'visit')];
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(1.6),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: TrainingPage(
          log: log,
          plan: plan,
          figure: DemoFigure.male,
          initialExercise: a,
        ),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, '今日训练');
    expect(find.byTooltip('调整顺序'), findsNothing);
    final list = find.byType(ReorderableListView);
    final edge = t.getRect(list).centerRight - const Offset(22, 0);
    await t.dragFrom(edge, const Offset(0, -460));
    await t.pumpAndSettle();
    expect(find.text('坐姿腿屈伸').hitTestable(), findsOneWidget);
    await t.dragFrom(edge, const Offset(0, 500));
    await t.pumpAndSettle();
    plan.fail = true;
    await t.timedDrag(
      find.text(a).last,
      const Offset(0, 100),
      const Duration(milliseconds: 500),
    );
    await t.pumpAndSettle();
    expect(find.text('顺序未能保存，请重试'), findsOneWidget);
    expect(
      t.getTopLeft(find.text(a).last).dy,
      lessThan(t.getTopLeft(find.text(b)).dy),
    );
    expect(find.byTooltip('增加次数'), findsWidgets);
    await t.tap(find.byTooltip('再来一组'));
    await t.pumpAndSettle();
    expect(log.rows.map((s) => s.exercise), [a, a]);
  });

  testWidgets('记组后编辑原组，实时更新训练量，改回不重复记组', (t) async {
    await start(t);
    await tap(t, '记下 20 kg × 8 次');
    await tap(t, '今日训练');
    await t.tap(find.byTooltip('增加次数').last);
    await t.pumpAndSettle();
    expect(log.rows.single.reps, 9);
    expect(find.text('180 kg', findRichText: true), findsOneWidget);
    await t.tap(find.byTooltip('减少次数').last);
    await t.pumpAndSettle();
    expect(log.rows.single.reps, 8);
    expect(find.text('160 kg', findRichText: true), findsOneWidget);
    expect(find.textContaining('点次数修改'), findsNothing);
    expect(log.rows, hasLength(1));
  });

  testWidgets('预排多项，临时添加，按行切换，变重、删除末组、超目标继续记', (t) async {
    await start(t);
    expect(find.text('已练 0 项 · 0 组 · —'), findsNothing);
    await t.drag(find.text('今日训练'), const Offset(0, -75));
    await t.pumpAndSettle();
    await tap(t, '动作');
    await t.tap(find.bySemanticsLabel(RegExp('杠铃卧推，')));
    await t.pumpAndSettle();
    await tap(t, b);
    await tap(t, '完成');
    expect(find.text('已选 2 项'), findsOneWidget);
    await tap(t, '保存安排');
    expect(find.text('0 个动作', findRichText: true), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && w.textSpan?.toPlainText() == '0 组',
      ),
      findsOneWidget,
    );
    expect(plan.names, {a, b});
    expect(log.rows, isEmpty);
    for (final name in [a, b]) {
      expect(find.bySemanticsLabel('$name，今日已练 0 组，待练 3 组'), findsOneWidget);
    }
    await tap(t, b);
    await tap(t, '记下 20 kg × 8 次');
    expect(log.rows.single.exercise, b);
    await tap(t, '今日训练');
    await tap(t, '动作');
    await tap(t, '平板哑铃卧推');
    expect(find.text('已选 3 项'), findsOneWidget);
    await tap(t, '保存安排');
    await tap(t, a);
    expect(find.text('第 1 组'), findsOneWidget);
    await tap(t, '记下 20 kg × 8 次');
    await tap(t, '今日训练');
    await t.tap(find.byTooltip('训练$b'));
    await t.pumpAndSettle();
    expect(find.text('第 2 组'), findsOneWidget);
    await t.tap(find.byTooltip('增加重量'));
    await t.pumpAndSettle();
    for (int i = 0; i < 2; i++) {
      await tap(t, '记下 25 kg × 8 次');
    }
    await tap(t, '加练一组');
    expect(find.bySemanticsLabel('本场已完成 3 组，目标 4 组'), findsOneWidget);
    expect(log.rows.length, 4);
    await tap(t, '记下 25 kg × 8 次');
    expect(find.bySemanticsLabel('本场已完成 4 组，目标 4 组'), findsOneWidget);
    await tap(t, '今日训练');
    expect(find.text('4 组').hitTestable(), findsOneWidget);
    expect(find.bySemanticsLabel('$b，今日已练 4 组，待练 0 组'), findsOneWidget);
    expect(find.bySemanticsLabel('20 kg'), findsOneWidget);
    await tap(t, a);
    expect(find.bySemanticsLabel('25 kg'), findsNWidgets(3));
    expect(find.bySemanticsLabel('20 kg'), findsNWidgets(2));
    await t.ensureVisible(find.byTooltip('训练$b'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('训练$b'));
    await t.pumpAndSettle();
    await t.tap(find.text('今日训练'));
    await t.pumpAndSettle();
    await deleteLatestSetAndClose(t);
    expect(log.rows.length, 4);
    expect(find.textContaining('已练 2 项 · 4 组'), findsNothing);
  });
  testWidgets('同日上一场不影响本场组号，失败不计，窄屏大字仍可操作', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final now = DateTime.now();
    log.rows = [TrainingSet(a, 20, 8, now, workout: 'done', finished: now)];
    log.fail = true;
    await start(t, scale: 1.5);
    expect(find.text('第 1 组'), findsOneWidget);
    await tap(t, '记下 20 kg × 8 次');
    expect(find.textContaining('未能保存'), findsOneWidget);
    expect(find.text('已练 1 项 · 1 组 · —'), findsNothing);
    await tap(t, '今日训练');
    expect(find.bySemanticsLabel('$a，今日已练 1 组，待练 3 组'), findsOneWidget);
    expect(
      find
          .descendant(of: find.byType(FloorSetCard), matching: find.text('1 组'))
          .hitTestable(),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('20 kg'), findsOneWidget);
    expect(log.rows.single.workout, 'done');
    plan.fail = true;
    await tap(t, '动作');
    await t.tap(find.bySemanticsLabel(RegExp('杠铃卧推，')));
    await t.pumpAndSettle();
    await tap(t, b);
    await tap(t, '完成');
    expect(find.text('已选 2 项'), findsOneWidget);
    await tap(t, '保存安排');
    expect(find.textContaining('安排未能保存'), findsOneWidget);
    expect(plan.names, isEmpty);
    expect(log.rows.length, 1);
    expect(t.takeException(), isNull);
  });
}
