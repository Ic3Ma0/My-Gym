import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/set_completion_feedback.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';

class _Log extends MemoryLog {
  Completer<void>? pending;
  @override
  Future<void> save(List<TrainingSet> sets) async {
    if (pending != null) await pending!.future;
    await super.save(sets);
  }
}

void main() {
  late _Log log;
  late List<Object?> calls;
  Future<void> open(WidgetTester t, {String name = '引体向上'}) async {
    calls = [];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (c) async {
        if (c.method == 'HapticFeedback.vibrate') calls.add(c.arguments);
        return null;
      },
    );
    await t.pumpWidget(
      MaterialApp(
        theme: GymDesign.theme(),
        home: TrainingPage(
          figure: DemoFigure.male,
          log: log,
          initialExercise: name,
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  setUp(() => log = _Log());
  final button = find.descendant(
    of: find.byType(SetCompletionButton),
    matching: find.byType(FilledButton),
  );
  Future<void> save(WidgetTester t) async {
    final extra = find.text('加练一组');
    if (extra.evaluate().isNotEmpty) {
      await t.tap(extra);
      await t.pumpAndSettle();
      expect(calls, ['HapticFeedbackType.heavyImpact']);
    }
    await t.tap(button);
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
  }

  testWidgets('自重组落盘后才点亮，连点防重，成绩取已存值，休息可提前记组', (t) async {
    await open(t);
    log.pending = Completer<void>();
    await save(t);
    expect(log.rows, isEmpty);
    expect(calls, isEmpty);
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
    log.pending!.complete();
    await t.pump();
    await t.pump(const Duration(milliseconds: 90));
    expect(find.text('第 1 组完成 · 自重 × 8 次'), findsOneWidget);
    expect(
      find.descendant(
        of: button,
        matching: find.byIcon(Icons.check_circle_rounded),
      ),
      findsOneWidget,
    );
    expect(calls, ['HapticFeedbackType.mediumImpact']);
    final fill = find.descendant(
      of: find.byType(SetProgress),
      matching: find.byType(FractionallySizedBox),
    );
    expect(
      t.widget<FractionallySizedBox>(fill).widthFactor,
      inExclusiveRange(0, 1),
    );
    await save(t);
    expect(log.rows, hasLength(1));
    await t.tap(find.byTooltip('增加重量'));
    await t.pump(const Duration(milliseconds: 80));
    expect(t.widget<FractionallySizedBox>(fill).widthFactor, 1);
    expect(find.text('第 1 组完成 · 自重 × 8 次'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 40));
    expect(find.textContaining('第 1 组完成'), findsNothing);
    await t.pumpAndSettle();
    expect(find.text('第 2 组'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 5 kg × 8 次')),
      findsOneWidget,
    );
    final clock = find.byTooltip('跳过休息');
    expect(clock, findsOneWidget);
    expect(t.getBottomLeft(clock).dy, lessThan(t.getTopLeft(button).dy));
    await save(t);
    expect(log.rows, hasLength(2));
    expect(calls, hasLength(2));
    await t.tap(find.byTooltip('撤销上一组'));
    await t.pumpAndSettle();
    expect(log.rows, hasLength(1));
    expect(find.textContaining('第 2 组完成'), findsNothing);
    expect(calls, hasLength(2));
  });
  testWidgets('末组确认与撤销，超目标不再重复达标触感', (t) async {
    await open(t);
    for (final f in [
      find.bySemanticsLabel(RegExp('本场已完成 [0-9]+ 组，目标 3 组')),
      find.byKey(const ValueKey('set-goal-1')),
      find.text('确定 · 1 组'),
    ]) {
      await t.tap(f);
      await t.pumpAndSettle();
    }
    await save(t);
    expect(find.bySemanticsLabel('本场已完成 1 组，目标 1 组'), findsOneWidget);
    expect(calls, ['HapticFeedbackType.heavyImpact']);
    await t.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, '下一个动作'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '加练一组'), findsOneWidget);
    await save(t);
    expect(calls.last, 'HapticFeedbackType.mediumImpact');
    expect(find.text('第 2 组完成 · 自重 × 8 次'), findsOneWidget);
    await t.tap(find.byTooltip('撤销上一组'));
    await t.pumpAndSettle();
    expect(log.rows, hasLength(1));
    expect(calls, hasLength(2));
  });
  testWidgets('卧推确认期间撤销，取消庆祝和倒计时，不触发额外反馈', (t) async {
    await open(t, name: '平板哑铃卧推');
    await save(t);
    expect(find.text('第 1 组完成 · 5 kg × 8 次'), findsOneWidget);
    await t.tap(find.byTooltip('撤销上一组'));
    await t.pumpAndSettle();
    expect(log.rows, isEmpty);
    expect(find.textContaining('已完成'), findsNothing);
    expect(find.byTooltip('跳过休息'), findsNothing);
    expect(find.bySemanticsLabel('本场已完成 0 组，目标 3 组'), findsOneWidget);
    expect(find.text('第 1 组'), findsOneWidget);
    expect(calls, hasLength(1));
  });
}
