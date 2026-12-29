import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/appearance.dart';
import 'package:forty_five_lb/floor_header_type.dart';
import 'package:forty_five_lb/floor_theme.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/profile.dart';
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
  test('深色底板、弹层、按钮和提示保持炭灰层次与文字对比度', () {
    final theme = FloorTheme.theme(Brightness.dark);
    final colors = theme.colorScheme;
    expect(colors.surface, const Color(0xff17191c));
    expect(theme.scaffoldBackgroundColor, colors.surface);
    expect(theme.appBarTheme.backgroundColor, colors.surface);
    expect(theme.navigationBarTheme.backgroundColor, colors.surface);
    expect(colors.surfaceContainer, const Color(0xff22252a));
    expect(theme.cardTheme.color, colors.surfaceContainer);
    expect(
      theme.bottomSheetTheme.modalBackgroundColor,
      colors.surfaceContainer,
    );
    expect(colors.surfaceContainerHigh, const Color(0xff30343a));
    expect(theme.snackBarTheme.backgroundColor, colors.surfaceContainerHigh);
    expect(colors.tertiary, const Color(0xffdfc18b));
    final button = theme.filledButtonTheme.style!;
    final fill = button.backgroundColor!.resolve({})!;
    expect(fill, const Color(0xff626c79));
    expect(
      button.backgroundColor!.resolve({WidgetState.disabled}),
      isNot(fill),
    );
    void readable(Color ink, Color background) {
      final ratio =
          (ink.computeLuminance() + .05) /
          (background.computeLuminance() + .05);
      expect(ratio, greaterThanOrEqualTo(4.5));
    }

    readable(button.foregroundColor!.resolve({})!, fill);
    readable(colors.onSurfaceVariant, colors.surfaceContainerHigh);
    readable(colors.tertiary, const Color(0xff362e20));
  });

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

  void checkProfile(bool home) {
    final count = home ? findsOneWidget : findsNothing;
    expect(find.byType(ProfileButton), count);
    expect(find.byTooltip('个人中心'), count);
    expect(find.byTooltip('个人中心').hitTestable(), count);
    if (!home) expect(find.bySemanticsLabel('个人中心'), findsNothing);
  }

  for (final reduce in [false, true]) {
    testWidgets('设置按下立即高亮，移出或取消即还原，减少动画=$reduce', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduce);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await t.pumpWidget(
        TrainingApp(
          initialMode: reduce ? ThemeMode.dark : ThemeMode.light,
          appearanceStore: _Preferences(),
          log: MemoryLog(),
          gymStore: MemoryGym(),
          figureStore: MemoryFigureStore(),
        ),
      );
      await t.pumpAndSettle();
      final gear = find.byTooltip('个人中心');
      final colors = Theme.of(t.element(gear)).colorScheme;
      final bounds = t.getRect(gear);
      final face = find.descendant(
        of: gear,
        matching: find.byType(AnimatedContainer),
      );
      final rotation = find.descendant(
        of: gear,
        matching: find.byType(AnimatedRotation),
      );
      Color? fill() =>
          (t.widget<AnimatedContainer>(face).decoration as BoxDecoration).color;
      expect(fill(), colors.surfaceContainer);
      for (final drag in [false, true]) {
        final touch = await t.startGesture(bounds.center);
        await t.pump();
        expect(fill(), colors.selectedFill);
        expect(t.getRect(gear), bounds);
        expect(
          t.widget<AnimatedRotation>(rotation).turns,
          reduce ? 0 : isPositive,
        );
        if (drag) {
          await t.pump(const Duration(milliseconds: 160));
          await touch.moveBy(const Offset(-80, 0));
          await t.pumpAndSettle();
          expect(fill(), colors.surfaceContainer);
          await touch.up();
        } else {
          await touch.cancel();
        }
        await t.pumpAndSettle();
        expect(fill(), colors.surfaceContainer);
        expect(t.widget<AnimatedRotation>(rotation).turns, 0);
        expect(find.byType(AppearancePicker), findsNothing);
        checkProfile(true);
      }
      await t.tap(gear);
      await t.tapAt(bounds.center);
      await t.pumpAndSettle();
      expect(find.text('我的健身房'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      checkProfile(true);
      final icon = find.byIcon(Icons.settings_rounded);
      final focus = Focus.of(t.element(icon));
      for (var i = 0; i < 8 && !focus.hasFocus; i++) {
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
      }
      expect(t.getSemantics(icon), isSemantics(isFocused: true));
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(find.text('我的健身房'), findsOneWidget);
    });
  }

  testWidgets('小屏大字长按设置切换外观，取消不写入，选择与个人中心同步', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => t.binding.setSurfaceSize(null));
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final prefs = _Preferences();
    await t.pumpWidget(
      TrainingApp(
        appearanceStore: prefs,
        log: MemoryLog(),
        gymStore: MemoryGym(),
        figureStore: MemoryFigureStore(),
      ),
    );
    await t.pumpAndSettle();
    final gear = find.byTooltip('个人中心');
    Future<void> quickSettings() async {
      await t.longPress(gear);
      await t.pumpAndSettle();
      expect(find.text('外观'), findsOneWidget);
      expect(find.text('我的健身房'), findsNothing);
    }

    await quickSettings();
    await t.tapAt(const Offset(20, 20));
    await t.pumpAndSettle();
    expect(prefs.mode, ThemeMode.light);
    for (final option in {
      '深色': ThemeMode.dark,
      '跟随系统': ThemeMode.system,
      '浅色': ThemeMode.light,
    }.entries) {
      await quickSettings();
      await tap(t, find.text(option.key));
      expect(prefs.mode, option.value);
      expect(find.byType(AppearancePicker), findsNothing);
      checkProfile(true);
    }
    await quickSettings();
    await tap(t, find.text('深色'));
    await tap(t, gear);
    await t.scrollUntilVisible(
      find.text('深色'),
      230,
      scrollable: find.byType(Scrollable).first,
    );
    final chip = find.widgetWithText(ChoiceChip, '深色');
    expect(t.widget<ChoiceChip>(chip).selected, isTrue);
    await tap(t, find.text('浅色'));
    expect(prefs.mode, ThemeMode.light);
    expect(find.text('外观'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await quickSettings();
    expect(
      t.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '浅色')).selected,
      isTrue,
    );
  });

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
    Brightness current() {
      final theme = Theme.of(t.element(find.byType(Scaffold).first));
      final dark = theme.brightness == Brightness.dark;
      expect(
        theme.scaffoldBackgroundColor,
        dark ? const Color(0xff17191c) : const Color(0xfff5f6f8),
      );
      expect(
        theme.cardTheme.color,
        dark ? const Color(0xff22252a) : Colors.white,
      );
      return theme.brightness;
    }

    for (final name in ['Home', 'Floor', 'Week', 'Progress']) {
      await tap(t, find.text(name));
      checkProfile(name == 'Home');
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
    for (final name in ['Floor', 'Week', 'Progress', 'Home']) {
      await tap(t, find.text(name));
      expect(current(), Brightness.dark);
    }
    await tap(t, find.byTooltip('个人中心'));
    await tap(t, find.text('跟随系统'));
    expect(current(), Brightness.light);
    platform.platformBrightnessTestValue = Brightness.dark;
    await t.pumpAndSettle();
    expect(current(), Brightness.dark);
    await tap(t, find.text('浅色'));
    expect(current(), Brightness.light);
  });

  testWidgets('训练返回 Home 进入 Me 切换后继续原输入，一键记组保留历史', (t) async {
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
    checkProfile(false);
    await tap(t, find.byTooltip('增加重量'));
    final save = find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 30 kg × 9 次'));
    expect(save, findsOneWidget);
    await tap(t, find.text('Home'));
    checkProfile(true);
    await tap(t, find.byTooltip('个人中心'));
    await tap(t, find.text('深色'));
    await t.pageBack();
    await t.pumpAndSettle();
    checkProfile(true);
    await tap(t, find.text('继续训练'));
    checkProfile(false);
    expect(save, findsOneWidget);
    expect(Theme.of(t.element(save)).brightness, Brightness.dark);
    await tap(t, save);
    checkProfile(false);
    expect(find.text('跳过休息'), findsOneWidget);
    expect(log.rows, hasLength(2));
    expect(log.rows, contains(row));
    expect(log.rows.first.kg, greaterThan(25));
  });

  testWidgets('Floor 选动作和 Progress 记组无头像，滑回后仅 Home 可进个人中心', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 820));
    addTearDown(() => t.binding.setSurfaceSize(null));
    const name = '平板杠铃卧推';
    final log = MemoryLog()
      ..rows = [
        TrainingSet(
          name,
          40,
          8,
          DateTime.now().subtract(const Duration(days: 1)),
        ),
      ];
    await t.pumpWidget(
      TrainingApp(
        log: log,
        gymStore: MemoryGym(),
        figureStore: MemoryFigureStore(),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.text('Floor'));
    expect(find.text('添加动作'), findsNothing);
    expect(find.text('训练记录'), findsNothing);
    checkProfile(false);
    await tap(t, find.text(name));
    checkProfile(false);
    expect(find.text('看指导'), findsOneWidget);
    await tap(t, find.byTooltip('收起演示'));
    checkProfile(false);
    await tap(t, find.byTooltip('展开演示'));
    checkProfile(false);
    await t.dragFrom(const Offset(60, 32), const Offset(200, 0));
    await t.pumpAndSettle();
    expect(find.byType(TrainingPage), findsNothing);
    checkProfile(false);
    await tap(t, find.text('Progress'));
    await tap(t, find.text(name));
    await tap(t, find.text('记录这个动作'));
    expect(find.byType(TrainingPage), findsOneWidget);
    checkProfile(false);
    await tap(t, find.text('Home'));
    checkProfile(true);
    await tap(t, find.byTooltip('个人中心'));
    expect(find.text('我的健身房'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    checkProfile(true);
    expect(log.rows, hasLength(1));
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
        checkProfile(name == 'Home');
        expect(t.takeException(), isNull);
      }
    }
  });
}
