import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/brand_theme.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/today_training_plan.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';

import 'memory_training_stores.dart';

class _Plan extends TodayTrainingPlan {
  @override
  Future<TodayArrangement> layout(DateTime day) async =>
      TodayArrangement({'引体向上', '高位下拉'});
}

class _Log extends MemoryLog {
  bool fail = false;
  Completer<void>? wait;
  int writes = 0;
  @override
  Future<void> save(List<TrainingSet> sets) async {
    writes++;
    if (fail) throw StateError('disk');
    if (wait != null) await wait!.future;
    await super.save(sets);
  }
}

void main() {
  late _Log log;
  const pull = '引体向上', down = '高位下拉';
  setUp(() => log = _Log());
  Future<void> start(
    WidgetTester t, {
    bool pounds = false,
    double scale = 1,
  }) async {
    await t.pumpWidget(
      MaterialApp(
        theme: buildBrandTheme(),
        builder: (ctx, child) => MediaQuery(
          data: MediaQuery.of(ctx)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: TrainingPage(
          initialExercise: down,
          log: log,
          plan: _Plan(),
          figure: DemoFigure.male,
          options: GymOptions(pounds: pounds),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String label, {bool first = false}) async {
    final matches = find.text(label);
    final f = first ? matches.first : matches.last;
    if (f.hitTestable().evaluate().isEmpty) await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> exact(WidgetTester t, String label, String text) async {
    final wheel = find.byKey(ValueKey('编辑$label'));
    if (find.byType(TextField).evaluate().isEmpty) {
      await t.ensureVisible(wheel);
      await t.pumpAndSettle();
      await t.tap(wheel);
      await t.pumpAndSettle();
    }
    await t.enterText(find.byType(TextField), text);
    await tap(t, '确定');
  }

  Future<void> inline(WidgetTester t, String value, String next) async {
    final field = find.bySemanticsLabel(value).first;
    await t.ensureVisible(field);
    await t.pumpAndSettle();
    await t.tap(field);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), next);
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
  }

  Future<void> add(WidgetTester t, {bool last = false}) async {
    final f = last ? find.byTooltip('再来一组').last : find.byTooltip('再来一组').first;
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.longPress(f);
    await t.pumpAndSettle();
  }

  testWidgets('切换前的动作可改、删、补；取消、写失败、连按不重复，原地刷新', (t) async {
    final now = DateTime.now();
    log.rows = [
      TrainingSet(pull, 0, 8, now, workout: 'a', targetSets: 2),
      TrainingSet(pull, 0, 8, now, workout: 'a', targetSets: 2),
    ];
    await start(t);
    await tap(t, '今日训练');
    await tap(t, pull);
    log.fail = true;
    await inline(t, '8 次', '10');
    expect(log.rows.last.reps, 8);
    expect(find.textContaining('未能保存'), findsOneWidget);
    log.fail = false;
    await inline(t, '8 次', '10');
    expect(log.rows.last.reps, 10);
    expect(log.rows.first.reps, 8);
    await t.tap(find.byTooltip('删除引体向上第2组'));
    await t.pumpAndSettle();
    expect(log.rows.single.reps, 10);
    await t.tap(find.byTooltip('再来一组'));
    await t.pumpAndSettle();
    expect(log.rows.length, 2);
    await t.tap(find.byTooltip('删除引体向上第2组'));
    await t.pumpAndSettle();
    expect(log.rows.single.reps, 10);
    expect(find.bySemanticsLabel('$pull，今日已练 1 组，待练 1 组'), findsOneWidget);
    await add(t);
    await exact(t, '次数', '6');
    log.wait = Completer<void>();
    final p = t.getCenter(find.text('补记一组'));
    await t.tapAt(p);
    await t.pump();
    await t.tapAt(p);
    await t.pump();
    expect(log.writes, 6);
    log.wait!.complete();
    await t.pumpAndSettle();
    expect(log.rows.first.reps, 6);
    expect(log.rows.first.exercise, pull);
    expect(log.rows.first.targetSets, 2);
    expect(find.bySemanticsLabel('$pull，今日已练 2 组，待练 0 组'), findsOneWidget);
    expect(find.bySemanticsLabel('6 次'), findsOneWidget);
    await t.tap(find.byTooltip('训练$pull'));
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('本场已完成 2 组，目标 2 组'), findsOneWidget);
    expect(find.text('加练一组'), findsOneWidget);
  });
  testWidgets('修正刚记的一组不会留下旧撤销，删除再补记不触发新休息', (t) async {
    await start(t);
    await t.tap(find.bySemanticsLabel('记下第 1 组 · 5 kg × 8 次'));
    await t.pumpAndSettle();
    await tap(t, '今日训练');
    await inline(t, '5 kg', '7.5');
    await t.tap(find.byTooltip('训练$down'));
    await t.pumpAndSettle();
    expect(find.byTooltip('撤销上一组'), findsNothing);
    expect(find.bySemanticsLabel('记下第 2 组 · 7.5 kg × 8 次'), findsOneWidget);
    await tap(t, '今日训练');
    await t.tap(find.byTooltip('删除高位下拉第1组'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('补记一组').first);
    await t.pumpAndSettle();
    await exact(t, '重量', '0');
    await exact(t, '次数', '6');
    await tap(t, '补记一组');
    await t.tap(find.byTooltip('训练$down'));
    await t.pumpAndSettle();
    expect(log.rows.single.supplemental, isTrue);
    expect(log.rows.single.exercise, down);
    expect(find.byTooltip('跳过休息'), findsNothing);
    expect(find.bySemanticsLabel('本场已完成 1 组，目标 3 组'), findsOneWidget);
  });
  testWidgets('窄屏大字键盘输入，磅值只改次数不损精度，补记选原场', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 600);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetViewInsets);
    final now = DateTime.now();
    log.rows = [
      TrainingSet(down, 10, 8, now, workout: 'second'),
      TrainingSet(
        '负重引体向上',
        7.125,
        9,
        now,
        workout: 'first',
        finished: now,
        exerciseId: 'builtin.503',
      ),
    ];
    await start(t, pounds: true, scale: 1.5);
    await tap(t, '今日训练');
    await tap(t, '负重引体向上');
    expect(find.bySemanticsLabel('15.7 lb'), findsOneWidget);
    t.view.viewInsets = const FakeViewPadding(bottom: 255);
    await t.pumpAndSettle();
    await inline(t, '9 次', '0');
    expect(find.textContaining('输入无效'), findsOneWidget);
    expect(log.writes, 0);
    await inline(t, '9 次', '12');
    t.view.resetViewInsets();
    await t.pumpAndSettle();
    expect(log.rows.last.kg, 7.125);
    expect(log.rows.last.reps, 12);
    await add(t, last: true);
    await exact(t, '额外负重', '22');
    await tap(t, '补记一组');
    expect(log.rows.first.workout, 'first');
    expect(log.rows.first.finished, now);
    expect(log.rows.first.kg, const GymOptions(pounds: true).toKg(22));
    expect(t.takeException(), isNull);
  });
}
