import 'package:flutter/services.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/bench_motion.dart';
import 'package:forty_five_lb/bench_motion/wheel.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_rest_panel.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';

void main() {
  for (final initial in Brightness.values) {
    testWidgets('卧推 $initial 冷启，切换明暗保留视图、录入、目标草稿、暂停与撤销', (t) async {
      final other = initial == Brightness.light
          ? Brightness.dark
          : Brightness.light;
      final platform = t.binding.platformDispatcher;
      platform.platformBrightnessTestValue = initial;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      await t.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('45lb/storage'),
        (call) async => null,
      );
      final log = MemoryLog();
      await t.pumpWidget(
        MaterialApp(
          theme: GymDesign.theme(),
          darkTheme: GymDesign.theme(Brightness.dark),
          themeMode: ThemeMode.system,
          home: TrainingPage(
            initialExercise: '上斜哑铃卧推',
            figure: DemoFigure.male,
            log: log,
            showNavigation: true,
            options: const GymOptions(steps: {'上斜哑铃卧推': 2.5}),
          ),
        ),
      );
      await t.pumpAndSettle();
      final motion = find.byType(BenchMotion);
      final state = t.state(motion);
      final weight = find.byKey(const ValueKey('weight'));
      final reps = find.byKey(const ValueKey('reps'));
      void check(Finder f, Brightness brightness) {
        final theme = Theme.of(t.element(f));
        expect(theme.brightness, brightness);
        final c = theme.colorScheme;
        expect(
          (c.onSurface.computeLuminance() - c.surface.computeLuminance()).abs(),
          greaterThan(.75),
        );
        expect(
          theme.appBarTheme.systemOverlayStyle!.statusBarIconBrightness,
          brightness == Brightness.light ? Brightness.dark : Brightness.light,
        );
      }

      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      Future<void> change(Brightness b) async {
        platform.platformBrightnessTestValue = b;
        await t.pumpAndSettle();
      }

      check(motion, initial);
      await tap(find.byTooltip('增加重量'));
      await tap(find.byTooltip('增加次数'));
      final kg = t.widget<BenchWheel>(weight).value;
      await tap(find.bySemanticsLabel('本场已完成 0 组，目标 3 组'));
      await tap(find.byKey(const ValueKey('set-goal-4')));
      await change(other);
      check(find.text('目标组数'), other);
      final sheet = find.byKey(const ValueKey('floor-sheet'));
      expect(
        t.widget<Material>(sheet).color,
        Theme.of(t.element(sheet)).colorScheme.surfaceContainer,
      );
      expect(
        t.widget<BottomSheet>(find.byType(BottomSheet)).backgroundColor,
        Colors.transparent,
      );
      await tap(find.text('确定 · 4 组'));
      check(motion, other);
      expect(t.state(motion), same(state));
      expect(t.widget<BenchWheel>(weight).value, kg);
      expect(t.widget<BenchWheel>(reps).value, 9);
      await t.tap(find.text('第 1 组'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 80));
      expect(find.textContaining('第 1 组完成'), findsOneWidget);
      await change(initial);
      expect(log.rows.single.kg, kg);
      expect(log.rows.single.reps, 9);
      expect(log.rows.single.targetSets, 4);
      expect(log.rows, hasLength(1));
      final rest = find.byType(FloorRestPanel);
      await tap(find.text('暂停'));
      final clock = t.widget<FloorRestPanel>(rest).clock;
      await change(other);
      check(rest, other);
      expect(t.widget<FloorRestPanel>(rest).clock, same(clock));
      expect(clock.paused, isNotNull);
      await tap(find.byTooltip('撤销上一组'));
      expect(log.rows, isEmpty);
      expect(rest, findsNothing);
      expect(t.takeException(), isNull);
    });
  }
}
