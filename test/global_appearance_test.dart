import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/appearance.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

class _Preferences extends AppearanceStore {
  ThemeMode mode = ThemeMode.light;

  @override
  Future<void> save(ThemeMode next) async => mode = next;
}

void main() {
  test('缺少偏好、旧值无效均默认浅色，重启后读取独立设置', () async {
    final dir = await Directory.systemTemp.createTemp('gym-mode-');
    addTearDown(() => dir.delete(recursive: true));
    final store = AppearanceStore(directory: dir);
    expect(await store.read(), ThemeMode.light);
    await File('${dir.path}/appearance.txt').writeAsString('unknown');
    expect(await store.read(), ThemeMode.light);
    for (final mode in ThemeMode.values) {
      await store.save(mode);
      expect(await AppearanceStore(directory: dir).read(), mode);
    }
    expect(dir.listSync(), hasLength(1));
  });

  Future<void> tap(WidgetTester t, Finder finder) async {
    await t.ensureVisible(finder);
    await t.pumpAndSettle();
    await t.tap(finder);
    await t.pumpAndSettle();
  }

  testWidgets('深色系统下默认浅色，五页共用，显式选择锁定，跟随即时响应', (t) async {
    final platform = t.platformDispatcher;
    platform.platformBrightnessTestValue = Brightness.dark;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    final prefs = _Preferences();
    Widget app() => TrainingApp(
      appearanceStore: prefs,
      initialMode: prefs.mode,
      log: MemoryLog(),
      gymStore: MemoryGym(),
      figureStore: MemoryFigureStore(),
    );
    await t.pumpWidget(app());
    await t.pumpAndSettle();
    Brightness current() =>
        Theme.of(t.element(find.byType(Scaffold).first)).brightness;
    for (final name in ['Home', 'Floor', 'Week', 'Progress']) {
      await tap(t, find.text(name));
      expect(current(), Brightness.light);
    }
    await tap(t, find.text('Home'));
    await tap(t, find.byTooltip('个人中心'));
    await tap(t, find.text('深色'));
    expect(prefs.mode, ThemeMode.dark);
    platform.platformBrightnessTestValue = Brightness.light;
    await t.pumpAndSettle();
    expect(current(), Brightness.dark);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app());
    await t.pumpAndSettle();
    expect(current(), Brightness.dark);
    await tap(t, find.byTooltip('个人中心'));
    await tap(t, find.text('跟随系统'));
    expect(current(), Brightness.light);
    platform.platformBrightnessTestValue = Brightness.dark;
    await t.pumpAndSettle();
    expect(current(), Brightness.dark);
    await tap(t, find.text('浅色'));
    expect(current(), Brightness.light);
  });

  testWidgets('训练中进入 Me 切换后回到原输入，一键记组保留历史', (t) async {
    final now = DateTime.now();
    final row = TrainingSet(
      '高位下拉',
      25,
      9,
      now,
      workout: now.toUtc().toIso8601String(),
    );
    final log = MemoryLog()..rows = [row];
    await t.pumpWidget(
      TrainingApp(
        appearanceStore: _Preferences(),
        log: log,
        gymStore: MemoryGym(),
        figureStore: MemoryFigureStore(),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.text('继续训练'));
    final page = t.state(find.byType(TrainingPage));
    await tap(t, find.byTooltip('增加重量'));
    final save = find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 30 kg × 9 次'));
    expect(save, findsOneWidget);
    await tap(t, find.byTooltip('个人中心'));
    await tap(t, find.text('深色'));
    await t.pageBack();
    await t.pumpAndSettle();
    expect(t.state(find.byType(TrainingPage)), same(page));
    expect(Theme.of(t.element(save)).brightness, Brightness.dark);
    await tap(t, save);
    expect(log.rows, hasLength(2));
    expect(log.rows, contains(row));
    expect(log.rows.first.kg, greaterThan(25));
  });

  testWidgets('小屏大字减少动画，Me 三种外观可选，五页明暗无溢出', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 660));
    addTearDown(() => t.binding.setSurfaceSize(null));
    t.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await t.pumpWidget(
      TrainingApp(
        appearanceStore: _Preferences(),
        log: MemoryLog(),
        gymStore: MemoryGym(),
        figureStore: MemoryFigureStore(),
        showIntro: true,
      ),
    );
    await t.pumpAndSettle();
    for (final mode in ['深色', '跟随系统', '浅色']) {
      await tap(t, find.text('Home'));
      await tap(t, find.byTooltip('个人中心'));
      await tap(t, find.text(mode));
      await t.pageBack();
      await t.pumpAndSettle();
      for (final name in ['Home', 'Week', 'Floor', 'Progress']) {
        await tap(t, find.text(name));
        expect(t.takeException(), isNull);
      }
    }
  });
}
