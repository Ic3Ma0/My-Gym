import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/today_training_plan.dart';
import 'package:forty_five_lb/training_log.dart';

import 'memory_training_stores.dart';

class _Plan extends TodayTrainingPlan {
  Set<String> names = {};
  bool fail = false;
  @override
  Future<Set<String>> read(DateTime day) async => {...names};
  @override
  Future<void> save(DateTime day, Set<String> next) async {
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

  testWidgets('记组后编辑原组，成功才显示回执，取消回到卡片不重复反馈', (t) async {
    await start(t);
    await tap(t, '记下 20 kg × 8 次');
    await tap(t, '今日训练');
    final cell = find.bySemanticsLabel(RegExp('本场，第1组，20 kg × 8 次'));
    await t.tap(cell);
    await t.pumpAndSettle();
    await tap(t, '保存修改');
    expect(find.text('第 1 组已更新'), findsOneWidget);
    await t.tap(cell);
    await t.pumpAndSettle();
    await tap(t, '取消');
    expect(find.text('第 1 组已更新'), findsNothing);
    expect(cell, findsOneWidget);
    expect(log.rows, hasLength(1));
  });

  testWidgets('预排多项，临时添加，按行切换，变重、撤销、超目标继续记', (t) async {
    await start(t);
    expect(find.text('已练 0 项 · 0 组 · —'), findsNothing);
    await t.drag(find.text('今日训练'), const Offset(0, -75));
    await t.pumpAndSettle();
    await tap(t, '安排动作');
    await tap(t, b);
    expect(find.text('已选 2 项'), findsOneWidget);
    await tap(t, '保存安排');
    expect(find.text('安排已保存 · 点动作开始记组'), findsOneWidget);
    expect(plan.names, {a, b});
    expect(log.rows, isEmpty);
    expect(find.text('待练'), findsNWidgets(2));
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
    await tap(t, b);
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
    expect(find.text('3 组完成 · 加练 1 组').hitTestable(), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsWidgets);
    expect(find.bySemanticsLabel(RegExp('第2组，25 kg × 8 次')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('第1组，20 kg × 8 次')), findsNWidgets(2));
    await tap(t, b);
    await t.tap(find.byTooltip('撤销上一组'));
    await t.pumpAndSettle();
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
    expect(find.text('1/3 组'), findsOneWidget);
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
