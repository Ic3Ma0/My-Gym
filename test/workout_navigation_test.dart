import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/brand_theme.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_theme.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout_navigation.dart';
import 'package:forty_five_lb/training_calendar.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

void main() {
  const labels = ['Floor', 'Week', 'Progress', 'Home'];
  const titles = ['今日训练', '一周训练', '训练进展', 'My Gym'];
  final bar = find.byType(NavigationBar);
  Future<void> tap(WidgetTester t, String label) async {
    await t.tap(find.text(label));
    await t.pumpAndSettle();
  }

  void check(WidgetTester t, int index) {
    expect(t.widget<NavigationBar>(bar).selectedIndex, index);
    expect(find.text(titles[index]), findsOneWidget);
    expect(find.byTooltip('个人中心'), index == 3 ? findsOneWidget : findsNothing);
    expect(find.textContaining('继续 ·'), findsNothing);
  }

  for (final (width, height, top, bottom, scale) in [
    (402.0, 874.0, 62.0, 34.0, 1.0),
    (390.0, 844.0, 47.0, 34.0, 1.0),
    (393.0, 852.0, 59.0, 34.0, 1.0),
    (375.0, 667.0, 20.0, 0.0, 1.0),
    (390.0, 844.0, 47.0, 34.0, 1.8),
  ]) {
    testWidgets('Week 月历完整可达 $width × $height 字号 $scale', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, height);
      t.view.padding = FakeViewPadding(top: top, bottom: bottom);
      t.view.viewPadding = t.view.padding;
      addTearDown(t.view.reset);
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpWidget(
        TrainingApp(
          initialMode: ThemeMode.light,
          gymStore: MemoryGym(),
          log: MemoryLog(),
          figureStore: MemoryFigureStore(DemoFigure.male),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, 'Week');
      final month = find.byType(MonthDots);
      final scroll = Scrollable.of(t.element(month)).position;
      if (height < 844 || scale > 1) {
        expect(scroll.maxScrollExtent, greaterThan(0));
        await t.drag(find.text('肌群分布'), const Offset(0, -500));
        await t.pumpAndSettle();
      } else {
        expect(scroll.maxScrollExtent, 0);
      }
      expect(t.getBottomLeft(month).dy, lessThan(t.getTopLeft(bar).dy));
      await tap(t, '查看月历');
      expect(find.byType(TrainingCalendar), findsOneWidget);
    });
  }

  testWidgets('同一窗口切换主题时，底栏和个人中心均显式恢复浅色导航对比度', (t) async {
    final platform = t.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.light;
    await t.pumpWidget(
      TrainingApp(
        initialMode: ThemeMode.system,
        gymStore: MemoryGym(),
        log: MemoryLog(),
        figureStore: MemoryFigureStore(),
      ),
    );
    await t.pumpAndSettle();
    Future<void> roundTrip() async {
      for (final light in [true, false, true, false]) {
        platform.platformBrightnessTestValue = light
            ? Brightness.light
            : Brightness.dark;
        await t.pumpAndSettle();
        final style = SystemChrome.latestStyle!;
        expect(style.systemNavigationBarContrastEnforced, light);
        expect(
          style.systemNavigationBarIconBrightness,
          light ? Brightness.dark : Brightness.light,
        );
      }
    }

    await roundTrip();
    await t.tap(find.byTooltip('个人中心'));
    await t.pumpAndSettle();
    expect(bar, findsNothing);
    await roundTrip();
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('底栏与手势区渲染同色，系统导航图标保持对比 $mode', (t) async {
      const key = ValueKey('navigation-frame');
      const size = Size(393, 852);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      t.view.viewPadding = t.view.padding;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        RepaintBoundary(
          key: key,
          child: TrainingApp(
            initialMode: mode,
            gymStore: MemoryGym(),
            log: MemoryLog(),
            figureStore: MemoryFigureStore(DemoFigure.male),
          ),
        ),
      );
      await t.pumpAndSettle();
      final dark = mode == ThemeMode.dark;
      final expected = dark ? const Color(0xff17191c) : Colors.white;
      final overlay = SystemChrome.latestStyle!;
      expect(overlay.systemNavigationBarColor, expected);
      expect(overlay.systemNavigationBarContrastEnforced, !dark);
      expect(
        overlay.systemNavigationBarIconBrightness,
        dark ? Brightness.light : Brightness.dark,
      );
      final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(key));
      final rgba = (await t.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        image.dispose();
        return bytes!;
      }))!;
      // Sample beside the destinations and below them in the gesture inset.
      for (final y in [788, 835]) {
        final offset = (size.width.toInt() * y + 4) * 4;
        expect(rgba.getUint32(offset), dark ? 0x17191cff : 0xffffffff);
      }
    });

    testWidgets('Home 通栏贴底，安全区只避让一次，个人中心返回后位置稳定 $mode', (t) async {
      final dark = mode == ThemeMode.dark;
      final inset = dark ? 34.0 : 0.0;
      final side = dark ? 12.0 : 0.0;
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      t.view.padding = FakeViewPadding(left: side, right: side, bottom: inset);
      t.view.viewPadding = t.view.padding;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        TrainingApp(
          initialMode: mode,
          gymStore: MemoryGym(),
          log: MemoryLog(),
          figureStore: MemoryFigureStore(DemoFigure.male),
        ),
      );
      await t.pumpAndSettle();

      final background = find
          .ancestor(of: bar, matching: find.byType(DecoratedBox))
          .first;
      final bounds = t.getRect(background);
      void checkHome() {
        check(t, 3);
        final gear = find.byIcon(Icons.settings_rounded);
        expect(t.getSize(find.byTooltip('个人中心')), const Size.square(46));
        expect(
          t.getSemantics(gear),
          isSemantics(
            label: '设置',
            isButton: true,
            hasTapAction: true,
            hasLongPressAction: true,
          ),
        );
        expect(t.getRect(background), bounds);
        expect(bounds, Rect.fromLTRB(0, 844 - inset - 60, 390, 844));
        final box =
            t.widget<DecoratedBox>(background).decoration as BoxDecoration;
        expect(box.color, dark ? const Color(0xff17191c) : Colors.white);
        expect(box.borderRadius, isNull);
        final border = box.border! as Border;
        expect(border, Border(top: border.top));
        expect(border.top.width, 0);
        expect(border.top.style, BorderStyle.solid);
        expect(t.widget<NavigationBar>(bar).indicatorColor, Colors.transparent);
        final width = (390 - 2 * side) / 4;
        for (final (i, name) in labels.indexed) {
          final dest = find.widgetWithText(NavigationDestination, name);
          expect(
            t.getRect(dest),
            Rect.fromLTWH(side + width * i, bounds.top, width, 60),
          );
          expect(find.text(name).hitTestable(), findsOneWidget);
        }
        final color = dark ? const Color(0xffdfc18b) : const Color(0xff87641d);
        expect(
          t.getSemantics(find.widgetWithText(NavigationDestination, 'Home')),
          isSemantics(isSelected: true, hasTapAction: true),
        );
        expect(t.widget<Text>(find.text('Home')).style!.color, color);
      }

      checkHome();
      await t.tapAt(t.getTopLeft(find.byTooltip('个人中心')) + const Offset(2, 2));
      await t.pumpAndSettle();
      expect(find.text('个人中心'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      checkHome();
    });

    testWidgets('窄屏大字四项等宽，位置、标题和高亮一致 $mode', (t) async {
      await t.binding.setSurfaceSize(const Size(320, 680));
      addTearDown(() => t.binding.setSurfaceSize(null));
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpWidget(
        TrainingApp(
          initialMode: mode,
          gymStore: MemoryGym(),
          log: MemoryLog(),
          figureStore: MemoryFigureStore(DemoFigure.male),
        ),
      );
      await t.pumpAndSettle();
      check(t, 3);
      for (final (index, label) in labels.indexed) {
        await tap(t, label);
        check(t, index);
        final bounds = t.getRect(bar);
        final width = bounds.width / 4;
        final context = t.element(bar);
        final colors = context.floorColors;
        for (final (i, name) in labels.indexed) {
          final dest = find.widgetWithText(NavigationDestination, name);
          expect(t.getSize(dest), Size(width, 60));
          final semantics = t.getSemantics(dest);
          expect(semantics.label, contains(name));
          expect(
            semantics,
            isSemantics(isSelected: index == i, hasTapAction: true),
          );
          final item = t.widget<NavigationDestination>(dest);
          final icon = item.icon;
          final color = index == i ? colors.tertiary : colors.onSurfaceVariant;
          expect(t.widget<Text>(find.text(name)).style!.color, color);
          if (i == 0 && index == 0) {
            final logo = find.descendant(
              of: dest,
              matching: find.byType(Image),
            );
            final mark = t.widget<Image>(logo);
            expect(
              t.getTopLeft(find.text(name)).dy - t.getCenter(logo).dy,
              closeTo(13, .1),
            );
            expect(mark.image, brandLogo);
            expect(mark.color, isNull);
          } else {
            expect(
              find.descendant(of: dest, matching: find.byType(Image)),
              findsNothing,
            );
            final mark = find.descendant(
              of: find.byWidget(icon),
              matching: find.byType(CustomPaint),
            );
            expect(t.getSize(mark), const Size.square(24));
            expect(
              t.getTopLeft(find.text(name)).dy - t.getCenter(mark).dy,
              closeTo(13, .1),
            );
          }
          expect(t.getSize(find.byWidget(icon)), const Size.square(32));
          final rect = t.getRect(find.text(name));
          expect(
            t.getCenter(find.byWidget(icon)).dx,
            closeTo(rect.center.dx, .5),
          );
          expect(rect.center.dx, closeTo(bounds.left + (i + .5) * width, .5));
          expect(rect.width, lessThanOrEqualTo(width));
          expect(rect.height, lessThan(26));
        }
        expect(t.takeException(), isNull);
      }
    });
  }

  testWidgets('快切中旧图标立即复位，回切只播放一次，减少动态效果直接显示终态', (t) async {
    const frame = ValueKey('bar-frame');
    Future<void> show(int index, {bool reduce = false}) async {
      await t.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: Center(
              child: RepaintBoundary(
                key: frame,
                child: SizedBox(
                  width: 320,
                  child: WorkoutNavigation(index: index, onSelect: (_) {}),
                ),
              ),
            ),
          ),
        ),
      );
      expect(t.getSize(bar), const Size(320, 60));
    }

    Future<List<int>> pixels() async {
      final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(frame));
      return (await t.runAsync(() async {
        final image = await boundary.toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        return data!.buffer.asUint8List();
      }))!;
    }

    await show(0, reduce: true);
    await t.runAsync(() => precacheImage(brandLogo, t.element(bar)));
    await t.pumpAndSettle();
    final settled = <List<int>>[];
    for (var i = 0; i < 4; i++) {
      await show(i, reduce: true);
      settled.add(await pixels());
      await t.pump(const Duration(milliseconds: 320));
      expect(await pixels(), orderedEquals(settled[i]));
    }
    for (final i in [0, 1, 2, 3, 1, 0, 2]) {
      await show(i);
      await t.pump(const Duration(milliseconds: 60));
      final partial = await pixels();
      expect(listEquals(partial, settled[i]), isFalse);
      for (var y = 0; y < 60; y++) {
        for (var j = 0; j < 4; j++) {
          if (i == j) continue;
          final start = (320 * y + j * 80) * 4;
          expect(
            listEquals(
              partial.sublist(start, start + 320),
              settled[i].sublist(start, start + 320),
            ),
            isTrue,
            reason: '$i → $j at $y',
          );
        }
      }
    }
    await t.pump(const Duration(milliseconds: 300));
    expect(await pixels(), orderedEquals(settled[2]));
    await show(2);
    await t.pump(const Duration(milliseconds: 60));
    expect(await pixels(), orderedEquals(settled[2]));
    await show(1);
    await t.pump(const Duration(milliseconds: 40));
    await show(1, reduce: true);
    expect(await pixels(), orderedEquals(settled[1]));
  });

  testWidgets('训练页第三项到进展，历史动作返回原页，第四项回首页并继续草稿', (t) async {
    const name = '高位下拉';
    final now = DateTime.now();
    final row = TrainingSet(
      name,
      25,
      9,
      now,
      workout: now.toUtc().toIso8601String(),
    );
    final log = MemoryLog()..rows = [row];
    await t.pumpWidget(
      TrainingApp(
        gymStore: MemoryGym(),
        log: log,
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, '继续训练');
    expect(
      t
          .widgetList<NavigationDestination>(find.byType(NavigationDestination))
          .map((d) => d.label),
      labels,
    );
    await t.tap(find.byTooltip('增加重量'));
    await t.pumpAndSettle();
    final draft = find.bySemanticsLabel(RegExp('记下第 2 组 · 30 kg × 9 次'));
    expect(draft, findsOneWidget);
    await tap(t, 'Progress');
    check(t, 2);
    await tap(t, name);
    await tap(t, '记录这个动作');
    expect(draft, findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    check(t, 2);
    await tap(t, 'Home');
    check(t, 3);
    await tap(t, '继续训练');
    expect(draft, findsOneWidget);
    await tap(t, 'Home');
    check(t, 3);
    await tap(t, 'Week');
    check(t, 1);
    expect(log.rows, [row]);
  });
}
