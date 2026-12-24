import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/today_training_plan.dart';
import 'package:forty_five_lb/training_log.dart';

import 'memory_training_stores.dart';
import 'floor_e_motion_test.dart' show deleteLatestSetAndClose;

class _Plan extends TodayTrainingPlan {
  Set<String> names = {};
  bool fail = false;
  @override
  Future<TodayArrangement> layout(DateTime day) async =>
      TodayArrangement({...names});
  @override
  Future<void> save(
    DateTime day,
    Set<String> next, {
    List<String> order = const [],
  }) async {
    if (fail) throw StateError('disk');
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
    await t.dragFrom(edge, const Offset(0, -340));
    await t.pumpAndSettle();
    expect(find.text('坐姿腿屈伸').hitTestable(), findsOneWidget);
    await t.dragFrom(edge, const Offset(0, 450));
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
    expect(find.text('总训练量　180 kg', findRichText: true), findsOneWidget);
    await t.tap(find.byTooltip('减少次数').last);
    await t.pumpAndSettle();
    expect(log.rows.single.reps, 8);
    expect(find.text('总训练量　160 kg', findRichText: true), findsOneWidget);
    expect(find.textContaining('点次数修改'), findsNothing);
    expect(log.rows, hasLength(1));
  });

  testWidgets('预排多项，临时添加，按行切换，变重、删除末组、超目标继续记', (t) async {
    await start(t);
    expect(find.text('已练 0 项 · 0 组 · —'), findsNothing);
    await t.drag(find.text('今日训练'), const Offset(0, -75));
    await t.pumpAndSettle();
    await tap(t, '安排动作');
    await tap(t, b);
    expect(find.text('已选 2 项'), findsOneWidget);
    await tap(t, '保存安排');
    expect(find.text('0 组　·　0 个动作'), findsOneWidget);
    expect(plan.names, {a, b});
    expect(log.rows, isEmpty);
    for (final name in [a, b]) {
      expect(find.bySemanticsLabel('$name，今日已练 0 组，待练 3 组'), findsOneWidget);
    }
    await tap(t, b);
    await tap(t, '记下 20 kg × 8 次');
    expect(log.rows.single.exercise, b);
    await tap(t, '今日训练');
    await tap(t, '安排动作');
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
    expect(find.text('1 组').hitTestable(), findsOneWidget);
    expect(find.bySemanticsLabel('20 kg'), findsOneWidget);
    expect(log.rows.single.workout, 'done');
    plan.fail = true;
    await tap(t, '安排动作');
    await tap(t, b);
    expect(find.text('已选 2 项'), findsOneWidget);
    await tap(t, '保存安排');
    expect(find.textContaining('安排未能保存'), findsOneWidget);
    expect(plan.names, isEmpty);
    expect(log.rows.length, 1);
    expect(t.takeException(), isNull);
  });
}
