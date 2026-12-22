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
  testWidgets('日期与标题同行，选中肌群独立填色，结果条数随选择变化', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final gym = MemoryGym();
    await t.pumpWidget(
      MaterialApp(
        home: NavigationHome(
          figure: DemoFigure.male,
          onSaveFigure: (_) async {},
          currentTime: () => DateTime(2026, 12, 22, 10),
          log: MemoryLog(),
          gymStore: gym,
        ),
      ),
    );
    Future<void> tap(String label) async {
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }

    await t.pumpAndSettle();
    await tap('Floor');
    final title = find.text('今日训练');
    final date = find.text('12月22日 · 周二');
    // Android must render solid glyphs independently of the rounded outline.
    for (final label in [title, date, find.text('胸部'), find.text('添加动作')]) {
      final style = t.widget<Text>(label).style!;
      expect(style.foreground?.style ?? PaintingStyle.fill, PaintingStyle.fill);
      expect(style.color?.a, 1);
    }
    expect(t.getCenter(date).dy, closeTo(t.getCenter(title).dy, 1));
    expect(t.getRect(date).left, greaterThan(t.getRect(title).right));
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
    expect(find.text('清空'), findsNothing);
    await tap('胸部');
    expect(highlighted(), {TrainingFocus.chest});
    int count() => int.parse(
      t.widget<Text>(find.textContaining('筛选结果 ·')).data!.split(' ').last,
    );
    final single = count();
    expect(single, greaterThan(0));
    await tap('背部');
    expect(count(), greaterThan(single));
    expect(highlighted(), {TrainingFocus.chest, TrainingFocus.back});
    await tap('背部');
    expect(count(), single);
    await tap('清空');
    expect(find.text('常用动作'), findsOneWidget);
    expect(gym.options.floorSelection, isEmpty);
  });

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
    expect(find.text('应用选择 · 4 个部位'), findsOneWidget);
  });
}
