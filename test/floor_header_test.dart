import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/brand_theme.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_focus_icon.dart';
import 'package:forty_five_lb/floor_header.dart';
import 'package:forty_five_lb/navigation_home.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';

void main() {
  void checkDate(WidgetTester t) {
    final date = find.text('12月23日');
    final week = find.text('周三');
    final header = find.byType(HomeDate);
    final colors = Theme.of(t.element(header)).colorScheme;
    final monthStyle = t.widget<Text>(date).style!;
    final weekStyle = t.widget<Text>(week).style!;
    expect(monthStyle.fontFamily, brandFont);
    expect(
      monthStyle.fontSize,
      MediaQuery.sizeOf(t.element(header)).width < 374 ? 13 : 15,
    );
    expect(monthStyle.fontWeight, FontWeight.w400);
    expect(monthStyle.color, colors.onSurface);
    expect(weekStyle.fontSize, monthStyle.fontSize);
    expect(weekStyle.fontWeight, FontWeight.w400);
    expect(weekStyle.color, colors.onSurfaceVariant);
    final dot = find.descendant(
      of: find.ancestor(of: date, matching: find.byType(Row)).first,
      matching: find.byType(DecoratedBox),
    );
    final decoration = t.widget<DecoratedBox>(dot).decoration as BoxDecoration;
    expect(decoration.shape, BoxShape.circle);
    expect(decoration.color, colors.tertiary);
    expect(t.getSize(dot), const Size.square(4));
    final bounds = t.getRect(header);
    final left = t.getRect(date);
    final right = t.getRect(week);
    expect(left.left, greaterThanOrEqualTo(bounds.left - .01));
    expect(right.right, lessThanOrEqualTo(bounds.right + .01));
    expect(right.right, closeTo(bounds.right, .01));
    expect(left.right, lessThan(t.getRect(dot).left));
    expect(t.getRect(dot).right, lessThan(right.left));
    expect(left.center.dy, closeTo(right.center.dy, .01));
    expect(t.getCenter(dot).dy, closeTo(left.center.dy, .01));
    expect(find.bySemanticsLabel('12 月 23 日，周三'), findsOneWidget);
    expect(find.bySemanticsLabel('12月23日'), findsNothing);
    expect(find.bySemanticsLabel('周三'), findsNothing);
  }

  void checkPlan(WidgetTester t) {
    final header = find.byType(FloorHeader);
    final button = find.byType(RoutineShortcut);
    expect(find.text('计划').hitTestable(), findsOneWidget);
    expect(find.byType(HeaderDate), findsNothing);
    expect(find.descendant(of: header, matching: button), findsOneWidget);
    final label = find.text('计划');
    final icon = find.descendant(of: button, matching: find.byType(Icon));
    final ink = Theme.of(t.element(button)).colorScheme.onSurface;
    expect(DefaultTextStyle.of(t.element(label)).style.color, ink);
    expect(IconTheme.of(t.element(icon)).color, ink);
    final background = find.descendant(
      of: button,
      matching: find.byType(Material),
    );
    expect(t.widget<Material>(background).color?.a ?? 0, 0);
    expect(t.getCenter(icon).dy, closeTo(t.getCenter(label).dy, 1));
    final title = t.getRect(find.text('今日训练'));
    final target = t.getRect(button);
    expect(target.right, closeTo(t.getRect(header).right, .01));
    expect(target.left, greaterThan(title.right));
    expect(target.center.dy, closeTo(title.center.dy, 1));
    expect(target.width, greaterThanOrEqualTo(48));
    expect(target.height, greaterThanOrEqualTo(48));
  }

  testWidgets('计划与标题同行，选中肌群独立填色，结果条数随选择变化', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final gym = MemoryGym();
    final log = MemoryLog();
    await log.todayPlan.save(DateTime(2026, 12, 23), {'杠铃深蹲'});
    await t.pumpWidget(
      MaterialApp(
        home: NavigationHome(
          figure: DemoFigure.male,
          onSaveFigure: (_) async {},
          currentTime: () => DateTime(2026, 12, 23, 10),
          log: log,
          gymStore: gym,
        ),
      ),
    );
    Future<void> tap(String label) async {
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }

    await t.pumpAndSettle();
    checkDate(t);
    await tap('Floor');
    final title = find.text('今日训练');
    checkPlan(t);
    final focusStyle = t.widget<Text>(find.text('胸部')).style!;
    expect(focusStyle.fontSize, 14);
    expect(focusStyle.fontWeight, FontWeight.w500);
    // Android must render solid glyphs independently of the rounded outline.
    for (final label in [title, find.text('胸部'), find.text('常用动作')]) {
      final style = t.widget<Text>(label).style!;
      expect(style.foreground?.style ?? PaintingStyle.fill, PaintingStyle.fill);
      expect(style.color?.a, 1);
    }
    expect(
      find.descendant(
        of: find.byType(FloorHeader),
        matching: find.image(brandLogo),
      ),
      findsOneWidget,
    );
    Set<TrainingFocus> highlighted() => t
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<FloorFocusIcon>()
        .where((p) => p.selected)
        .map((p) => p.focus)
        .toSet();
    expect(highlighted(), isEmpty);
    void noAdd() {
      expect(find.textContaining('添加动作'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(FloorActions),
          matching: find.byIcon(Icons.add_rounded),
        ),
        findsNothing,
      );
    }

    noAdd();
    expect(find.text('清空'), findsNothing);
    await tap('腿部');
    checkPlan(t);
    await tap('计划');
    expect(find.text('动作计划'), findsOneWidget);
    await t.tap(find.byTooltip('关闭计划'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    expect(highlighted(), {TrainingFocus.legs});
    expect(log.rows, isEmpty);
    expect((await log.todayPlan.layout(DateTime(2026, 12, 23))).names, {
      '杠铃深蹲',
    });
    await tap('清空');
    await tap('胸部');
    expect(highlighted(), {TrainingFocus.chest});
    int count() => int.parse(
      t.widget<Text>(find.textContaining('筛选结果 ·')).data!.split(' ').last,
    );
    noAdd();
    final single = count();
    expect(single, greaterThan(0));
    await tap('背部');
    expect(count(), greaterThan(single));
    expect(highlighted(), {TrainingFocus.chest, TrainingFocus.back});
    await tap('背部');
    expect(count(), single);
    await tap('清空');
    noAdd();
    expect(find.text('常用动作'), findsOneWidget);
    expect(gym.options.floorSelection, isEmpty);
  });

  for (final brightness in Brightness.values) {
    testWidgets('$brightness 小屏大字计划同行靠右，只在筛选时显示可点击的清空', (t) async {
      await t.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: NavigationHome(
            figure: DemoFigure.male,
            currentTime: () => DateTime(2026, 12, 23, 10),
            onSaveFigure: (_) async {},
            gymStore: MemoryGym(),
            log: MemoryLog(),
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(String label) async {
        await t.tap(find.text(label).hitTestable());
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(find.textContaining('添加动作'), findsNothing);
      }

      checkDate(t);
      await tap('Floor');
      checkPlan(t);
      final header = find.byType(FloorHeader);
      final logo = find.descendant(of: header, matching: find.image(brandLogo));
      expect(t.getRect(logo).left, closeTo(t.getRect(header).left, .01));
      final actions = find.byType(FloorActions);
      final search = find.widgetWithIcon(IconButton, Icons.search_rounded);
      expect(find.byTooltip('搜索动作'), findsOneWidget);
      expect(t.getSize(search).width, greaterThanOrEqualTo(48));
      expect(t.getSize(search).height, greaterThanOrEqualTo(48));
      expect(t.getSize(actions).height, t.getSize(search).height);
      expect(t.getRect(search).overlaps(t.getRect(find.text('常用动作'))), isFalse);
      await tap('胸部');
      checkPlan(t);
      final clear = find.widgetWithText(TextButton, '清空');
      expect(t.getSize(clear).width, greaterThanOrEqualTo(48));
      expect(t.getSize(clear).height, greaterThanOrEqualTo(48));
      expect(
        t.getRect(clear).overlaps(t.getRect(find.textContaining('筛选结果 ·'))),
        isFalse,
      );
      await tap('清空');
      expect(find.text('常用动作'), findsOneWidget);
      expect(find.text('清空'), findsNothing);
    });
  }

  testWidgets('有训练草稿时横滑肌群不跳转，右端固定，减少动画下可选腹部', (t) async {
    await t.binding.setSurfaceSize(const Size(360, 760));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final gym = MemoryGym()
      ..options = const GymOptions(floorSelection: {TrainingFocus.chest});
    await t.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: NavigationHome(
          figure: DemoFigure.male,
          onSaveFigure: (_) async {},
          gymStore: gym,
          log: MemoryLog(),
        ),
      ),
    );
    await t.pumpAndSettle();
    for (final label in ['Floor', '平板杠铃卧推']) {
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }
    expect(find.byType(TrainingPage), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    final more = find.byTooltip('训练部位');
    final fixed = t.getRect(more);
    expect(find.text('三头').hitTestable(), findsOneWidget);
    expect(find.text('腹部').hitTestable(), findsNothing);
    await t.drag(find.text('三头'), const Offset(-220, 0));
    await t.pumpAndSettle();
    expect(find.byType(TrainingPage), findsNothing);
    expect(t.getRect(more), fixed);
    for (final label in ['二头', '臀部', '腹部']) {
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }
    expect(gym.options.floorSelection, {
      TrainingFocus.chest,
      TrainingFocus.biceps,
      TrainingFocus.glutes,
      TrainingFocus.core,
    });
    await t.tap(more);
    await t.pumpAndSettle();
    expect(find.text('应用选择（4）'), findsOneWidget);
  });
}
