import 'package:forty_five_lb/design_system.dart';

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_rest_panel.dart';
import 'package:forty_five_lb/rest_notification.dart';
import 'package:forty_five_lb/set_completion_feedback.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';

const name = '坐姿器械推胸';

void main() {
  late MemoryLog log;
  void seed(int count, int goal) {
    final now = DateTime.now();
    log = MemoryLog()
      ..rows = [
        for (int i = 1; i <= count; i++)
          TrainingSet(
            name,
            30,
            10,
            now.subtract(Duration(minutes: i)),
            workout: 'current',
            targetSets: goal,
          ),
      ];
  }

  Future<void> open(WidgetTester t, {bool dark = false}) async {
    await t.binding.setSurfaceSize(
      dark ? const Size(320, 600) : const Size(393, 852),
    );
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: GymDesign.theme(dark ? Brightness.dark : Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(dark ? 1.6 : 1),
            disableAnimations: dark,
          ),
          child: child!,
        ),
        home: TrainingPage(
          log: log,
          initialExercise: name,
          figure: DemoFigure.male,
          options: const GymOptions(rest: 90),
          showNavigation: true,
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

  void progress(int done, int total) {
    final bar = find.byType(SetProgress);
    expect(find.bySemanticsLabel('本场已完成 $done 组，目标 $total 组'), findsOneWidget);
    expect(
      find.descendant(of: bar, matching: find.byType(ClipRRect)),
      findsNWidgets(total),
    );
    expect(
      find.descendant(of: bar, matching: find.byType(FractionallySizedBox)),
      findsNWidgets(done),
    );
    expect(find.text('加练一组'), done >= total ? findsOneWidget : findsNothing);
    expect(find.text('下一个动作'), done >= total ? findsOneWidget : findsNothing);
  }

  for (final count in [1, 2]) {
    testWidgets('已练$count组减到实绩立即达标，加回只增加待练', (t) async {
      seed(count, 3);
      final before = log.rows;
      await open(t);
      for (int n = 2; n >= count; n--) {
        await tap(t, find.byTooltip('减一组'));
        progress(count, n);
      }
      expect(find.byTooltip('加一组'), findsNothing);
      await tap(t, find.text('加练一组'));
      progress(count, count + 1);
      expect(log.rows, same(before));
      expect(
        log.rows.every((r) => r.finished == null && r.targetSets == 3),
        isTrue,
      );
    });
  }

  testWidgets('休息中追加只同步下一组，记下后才重新计时，跨场仍为四组', (t) async {
    seed(3, 4);
    RestNotification.debugEnabled = true;
    final messenger = t.binding.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    Map<String, dynamic>? active;
    addTearDown(() {
      messenger.setMockMethodCallHandler(RestNotification.channel, null);
      RestNotification.debugEnabled = null;
    });
    messenger.setMockMethodCallHandler(RestNotification.channel, (c) async {
      calls.add(c);
      if (c.method == 'start') {
        final args = Map<String, dynamic>.from(c.arguments);
        active = {...args, 'end': args['start'] + args['seconds'] * 1000};
      }
      return active == null ? null : jsonEncode(active);
    });
    await open(t);
    await tap(t, find.text('第 4 组'));
    progress(4, 4);
    final before = log.rows;
    final end = t.widget<FloorRestPanel>(find.byType(FloorRestPanel)).clock.end;
    calls.clear();
    await tap(t, find.text('加练一组'));
    progress(4, 5);
    expect(log.rows, same(before));
    expect(calls.single.method, 'sync');
    expect(calls.single.arguments['next'], '接下来 · $name · 第5组');
    expect(
      t.widget<FloorRestPanel>(find.byType(FloorRestPanel)).clock.end,
      end,
    );
    final bar = find.bySemanticsLabel(RegExp('本场已完成 .*，目标 .* 组'));
    await t.drag(bar, const Offset(40, 0));
    await t.pumpAndSettle();
    progress(4, 6);
    calls.clear();
    final gesture = await t.startGesture(t.getCenter(bar));
    await gesture.moveBy(const Offset(-80, 0));
    await t.pump();
    expect(find.bySemanticsLabel('本场已完成 4 组，目标 4 组'), findsOneWidget);
    expect(calls, isEmpty);
    await gesture.cancel();
    await t.pumpAndSettle();
    progress(4, 6);
    await t.drag(bar, const Offset(-84, 0));
    await t.pumpAndSettle();
    progress(4, 4);
    expect(calls.single.method, 'sync');
    expect(calls.single.arguments['next'], '$name · 已达目标');
    expect(find.byTooltip('撤销上一组'), findsNothing);
    await t.drag(bar, const Offset(80, 0));
    await t.pumpAndSettle();
    progress(4, 6);
    await t.drag(find.text('今日训练'), const Offset(-48, 0));
    await t.pumpAndSettle();
    progress(4, 5);
    await tap(t, find.byTooltip('减一组'));
    progress(4, 4);
    expect(
      t
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip('减一组'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
    expect(find.byType(BottomSheet), findsNothing);
    expect(log.rows, same(before));
    expect(
      t.widget<FloorRestPanel>(find.byType(FloorRestPanel)).clock.end,
      end,
    );
    await t.drag(bar, const Offset(40, 0));
    await t.pumpAndSettle();
    expect(calls.last.arguments['next'], '接下来 · $name · 第5组');
    await tap(t, find.bySemanticsLabel('记下第 5 组 · 30 kg × 10 次'));
    progress(5, 5);
    expect(log.rows, hasLength(5));
    expect(log.rows.first.summary, '30 kg × 10 次');
    expect(log.rows.first.targetSets, 4);
    expect(calls.last.method, 'start');
    expect(calls.last.arguments['next'], '$name · 已达目标');
    await tap(t, find.text('加练一组'));
    progress(5, 6);
    log.rows = log.rows.map((s) => s.finish(DateTime.now())).toList();
    await open(t);
    progress(0, 4);
  });

  for (final count in [4, 12, 13]) {
    testWidgets('准备态 $count 组后加练、返回、缩回及重加，不删成绩', (t) async {
      seed(count, count == 4 ? 4 : 12);
      final before = log.rows;
      await open(t, dark: true);
      await tap(t, find.text('加练一组'));
      progress(count, count + 1);
      expect(find.text('第 ${count + 1} 组').hitTestable(), findsOneWidget);
      await open(t, dark: true);
      progress(count, count + 1);
      final bar = find.bySemanticsLabel(RegExp('本场已完成 .*，目标 .* 组'));
      await t.ensureVisible(bar);
      await t.pumpAndSettle();
      await t.drag(bar, Offset(-40, 0));
      await t.pumpAndSettle();
      expect(log.rows, same(before));
      await tap(t, find.text('加练一组'));
      progress(count, count + 1);
      await tap(t, find.text('第 ${count + 1} 组'));
      expect(log.rows, hasLength(count + 1));
      expect(log.rows.first.targetSets, before.first.targetSets);
      expect(t.takeException(), isNull);
    });
  }
}
