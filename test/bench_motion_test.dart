import 'dart:io';

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/bench_motion.dart';
import 'package:forty_five_lb/bench_motion/panel.dart';
import 'package:forty_five_lb/bench_preferences.dart';
import 'package:forty_five_lb/bench_motion/wheel.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/pose_demo.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout.dart';

import 'memory_training_stores.dart';
import 'floor_e_motion_test.dart' show deleteLatestSetAndClose;

const flat = '平板哑铃卧推', incline = '上斜哑铃卧推';

class _ExpandedDemo extends BenchPreferences {
  @override
  Future<bool> read() async => false;
}

void main() {
  test('平板和上斜分别使用对应器械和形象的固定演示', () {
    for (final figure in DemoFigure.values) {
      expect(motionClip(flat, figure), 'dumbbell-bench-press');
      expect(motionClip(incline, figure), 'dumbbell-incline-bench-press');
      expect(motionClip('平板杠铃卧推', figure), 'barbell-bench-press');
      expect(motionClip('上斜杠铃卧推', figure), 'barbell-incline-bench-press');
      expect(motionClip('上斜器械推胸', figure), 'incline-machine-chest-press');
      expect(motionClip('卧推', figure), isNull);
    }
  });

  testWidgets('短屏四种卧推演示高度一致，不预留调角空间或自动收起', (t) async {
    for (final name in [flat, incline, '平板杠铃卧推', '上斜杠铃卧推']) {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 320,
              height: 216,
              child: BenchPanel(
                key: ValueKey(name),
                preferences: _ExpandedDemo(),
                name: name,
                figure: DemoFigure.male,
                controls: const SizedBox(height: 56),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final demo = t.widget<BenchMotion>(find.byType(BenchMotion));
      expect(demo.canvasHeight, 112);
      expect(demo.name, name);
      expect(find.byTooltip('收起演示'), findsOneWidget);
      expect(find.byType(Slider), findsNothing);
      expect(find.bySemanticsLabel('演示凳角'), findsNothing);
    }
  });
  test('重建偏好对象恢复最后折叠状态，训练数据保持独立', () async {
    final dir = await Directory.systemTemp.createTemp('bench-pref-');
    addTearDown(() => dir.delete(recursive: true));
    final log = TrainingLog(directory: dir);
    final prefs = BenchPreferences(directory: dir);
    expect(await prefs.read(), isFalse);
    await log.save([TrainingSet(flat, 20, 9, DateTime.now())]);
    await Future.wait([prefs.save(true), prefs.save(false), prefs.save(true)]);
    expect(await BenchPreferences(directory: dir).read(), isTrue);
    expect((await log.read()).single.summary, '20 kg × 9 次');
  });
  testWidgets('窄屏大字、女性回退、纵向拖动不调值，折叠后保留真实记组和删除末组', (t) async {
    const storage = MethodChannel('45lb/storage');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      storage,
      (call) async => null,
    );
    await t.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final log = MemoryLog();
    const options = GymOptions(pounds: true, steps: {flat: 2.25});
    await t.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(1.4)),
          child: child!,
        ),
        home: TrainingPage(
          initialExercise: flat,
          log: log,
          figure: DemoFigure.female,
          options: options,
          showNavigation: true,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('暂无上次成绩'), findsNothing);
    expect(t.widget<PoseDemo>(find.byType(PoseDemo)).figure, DemoFigure.female);
    await t.tap(find.byTooltip('收起演示'));
    await t.pumpAndSettle();
    expect(find.byType(BenchMotion), findsNothing);
    Finder wheel(String key) => find.byKey(ValueKey(key));
    double value(String key) => t.widget<BenchWheel>(wheel(key)).value;
    Future<void> scroll(String key, double dx) async {
      await t.ensureVisible(wheel(key));
      await t.pumpAndSettle();
      await t.drag(wheel(key), Offset(dx, 0));
      await t.pumpAndSettle();
    }

    final old = value('weight');
    await t.drag(wheel('weight'), const Offset(0, -60));
    await t.pumpAndSettle();
    expect(value('weight'), old);
    await scroll('weight', -40);
    expect(value('weight'), closeTo(old + 2.25, .00001));
    await scroll('reps', -27);
    await t.ensureVisible(find.bySemanticsLabel('本场已完成 0 组，目标 3 组'));
    await t.pumpAndSettle();
    final bar = find.bySemanticsLabel(RegExp('本场已完成 .*，目标 .* 组'));
    await t.ensureVisible(bar);
    await t.pumpAndSettle();
    await t.drag(bar, Offset(40, 0));
    await t.pumpAndSettle();

    expect(value('reps'), 9);
    expect(find.bySemanticsLabel('本场已完成 0 组，目标 4 组'), findsOneWidget);
    expect(log.rows, isEmpty);
    expect(find.text(options.weight(old + 2.25)), findsOneWidget);
    expect(find.text('单只重量 lb'), findsOneWidget);
    await t.tap(find.text('第 1 组'));
    await t.pumpAndSettle();
    expect(log.rows.single.exercise, flat);
    expect(log.rows.single.targetSets, 4);
    expect(log.rows.single.reps, 9);
    expect(log.rows.single.kg, closeTo(old + 2.25, .00001));
    expect(find.bySemanticsLabel('本场已完成 1 组，目标 4 组'), findsOneWidget);
    await t.tap(find.text('今日训练'));
    await t.pumpAndSettle();
    await deleteLatestSetAndClose(t);
    expect(log.rows, isEmpty);
    expect(t.takeException(), isNull);
  });
  testWidgets('恢复本场与上次成绩，凳角和其他变式不参与记录', (t) async {
    final now = DateTime.now();
    final log = MemoryLog()
      ..rows = [
        TrainingSet(incline, 17.5, 10, now, workout: 'current', targetSets: 5),
        TrainingSet(
          flat,
          45,
          4,
          now.subtract(const Duration(minutes: 2)),
          workout: 'current',
        ),
        TrainingSet(incline, 15, 8, now.subtract(const Duration(days: 3))),
      ];
    await t.pumpWidget(
      MaterialApp(
        home: TrainingPage(
          initialExercise: incline,
          log: log,
          figure: DemoFigure.male,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('上次  15'), findsNothing);
    expect(find.bySemanticsLabel('本场已完成 1 组，目标 5 组'), findsOneWidget);
    await t.tap(find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 17.5 kg × 10 次')));
    await t.pumpAndSettle();
    expect(log.rows.first.workout, 'current');
    expect(log.rows.first.exercise, incline);
    expect(log.rows.first.targetSets, 5);
    expect(log.rows.first.toJson().containsKey('angle'), isFalse);
    expect(log.rows[2].kg, 45);
  });
  for (final figure in DemoFigure.values) {
    testWidgets('站姿杠铃推举 ${figure.label} 休息与提前记组之间逐帧复用演示，跳过不重播完成', (t) async {
      final log = MemoryLog();
      await t.pumpWidget(
        MaterialApp(
          home: TrainingPage(
            initialExercise: '站姿杠铃推举',
            figure: figure,
            log: log,
            options: const GymOptions(rest: 90),
          ),
        ),
      );
      await t.pumpAndSettle();
      final motion = find.byType(BenchMotion, skipOffstage: false);
      final player = t.state(motion);
      final demo = t.state(find.byType(PoseDemo));
      final rect = t.getRect(motion);
      await t.tap(find.byTooltip('暂停演示'));
      await t.pumpAndSettle();
      Future<void> checkFrames({required bool resting}) async {
        for (int frame = 0; frame < 24; frame++) {
          await t.pump(const Duration(milliseconds: 16));
          expect(t.state(motion), same(player));
          expect(
            t.state(find.byType(PoseDemo, skipOffstage: false)),
            same(demo),
          );
          expect(ModalRoute.isCurrentOf(t.element(motion)), !resting);
          expect(
            find.byTooltip('播放演示').hitTestable(),
            resting ? findsNothing : findsOneWidget,
          );
          expect(
            find.byTooltip('跳过休息'),
            resting ? findsOneWidget : findsNothing,
          );
          if (!resting) {
            expect(t.getRect(motion), rect);
            expect(find.textContaining('组完成'), findsNothing);
            expect(find.text('第 ${log.rows.length + 1} 组'), findsOneWidget);
          }
        }
      }

      await t.tap(find.text('第 1 组'));
      await t.pump();
      await checkFrames(resting: true);
      await t.tap(find.byTooltip('增加次数'));
      await t.pumpAndSettle();
      await t.tap(find.text('第 2 组'));
      await t.pump();
      await checkFrames(resting: true);
      expect(find.text('暂停'), findsNothing);
      await t.tap(find.byTooltip('跳过休息'));
      await checkFrames(resting: false);
      expect(log.rows.map((r) => r.reps), [9, 8]);
      await t.tap(find.text('今日训练'));
      await t.pumpAndSettle();
      await deleteLatestSetAndClose(t);
      await t.tap(find.text('第 2 组'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 48));
      await t.tap(find.byTooltip('跳过休息'));
      await checkFrames(resting: false);
      expect(log.rows, hasLength(2));
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      expect(player.mounted, isFalse);
      expect(t.takeException(), isNull);
    });
  }
}
