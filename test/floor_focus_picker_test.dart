import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/floor_focus_icon.dart';
import 'package:forty_five_lb/floor_focus_picker.dart';
import 'package:forty_five_lb/floor_theme.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final narrow in [false, true]) {
    testWidgets(narrow ? '深色窄屏大字可滚动并沿用上次' : '四列两排与顶栏同序，组数和选中状态独立', (t) async {
      await t.binding.setSurfaceSize(
        narrow ? const Size(320, 520) : const Size(390, 800),
      );
      addTearDown(() => t.binding.setSurfaceSize(null));
      Set<TrainingFocus>? applied;
      await t.pumpWidget(
        MaterialApp(
          theme: narrow ? ThemeData.dark() : ThemeData.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(narrow ? 2 : 1),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: floorSheet(
                    (_) => FloorFocusPicker(
                      selected: const {TrainingFocus.chest},
                      previous: narrow
                          ? const {TrainingFocus.core, TrainingFocus.biceps}
                          : const {},
                      counts: const {
                        TrainingFocus.chest: 3,
                        TrainingFocus.core: 12,
                      },
                      onApply: (s) async {
                        applied = s;
                      },
                    ),
                  ),
                ),
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      );
      Future<void> tap(String text) async {
        final label = find.text(text);
        await t.ensureVisible(label);
        await t.pumpAndSettle();
        await t.tap(label);
        await t.pumpAndSettle();
      }

      await tap('打开');
      final icons = t
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<FloorFocusIcon>()
          .toList();
      expect(icons.map((i) => i.focus), FloorFocusStrip.order);
      expect(icons.where((i) => i.selected).single.focus, TrainingFocus.chest);
      final chest = find.widgetWithText(TextButton, '胸部');
      final selected = t
          .widgetList<Container>(
            find.descendant(of: chest, matching: find.byType(Container)),
          )
          .map((c) => c.decoration)
          .whereType<BoxDecoration>()
          .single;
      expect(
        selected.color,
        narrow ? const Color(0xff362e20) : const Color(0xfffff5df),
      );
      expect(
        t.widget<Text>(find.text('3 组')).style!.color,
        narrow
            ? Theme.of(t.element(chest)).colorScheme.tertiary
            : const Color(0xff755523),
      );
      expect(
        t.getSemantics(
          find.ancestor(of: chest, matching: find.byType(MergeSemantics)).first,
        ),
        isSemantics(
          isSelected: true,
          hasSelectedState: true,
          isButton: true,
          hasTapAction: true,
          isEnabled: true,
          hasEnabledState: true,
          isFocusable: true,
          label: '胸部\n3 组',
        ),
      );
      expect(t.getSize(chest).shortestSide, greaterThanOrEqualTo(48));
      expect(
        t.getCenter(find.text('3 组')).dy,
        greaterThan(t.getCenter(find.text('胸部')).dy),
      );
      expect(find.text('12 组'), findsOneWidget);
      final clear = t.getRect(find.byType(OutlinedButton));
      final apply = t.getRect(find.byType(FilledButton));
      expect(clear.right + 10, closeTo(apply.left, .01));
      expect(clear.center.dy, apply.center.dy);
      expect(clear.shortestSide, greaterThanOrEqualTo(48));
      if (narrow) {
        expect(find.text('腹部').hitTestable(), findsNothing);
        await tap('沿用上次 · 核心、二头');
        await tap('腹部');
        expect(applied, isNull);
        await tap('应用选择（1）');
        expect(applied, {TrainingFocus.biceps});
      } else {
        const labels = ['胸部', '背部', '腿部', '肩部', '三头', '二头', '臀部', '腹部'];
        final points = labels
            .map((label) => t.getCenter(find.text(label)))
            .toList();
        for (var i = 0; i < 4; i++) {
          expect(points[i].dy, points.first.dy);
          expect(points[i + 4].dy, points.last.dy);
          expect(points[i].dx, points[i + 4].dx);
          if (i > 0) expect(points[i].dx, greaterThan(points[i - 1].dx));
        }
        expect(points.last.dy, greaterThan(points.first.dy));
        await tap('背部');
        expect(find.text('应用选择（2）'), findsOneWidget);
        await tap('清空');
        expect(applied, isNull);
        expect(find.text('清空'), findsNothing);
        expect(
          t.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull,
        );
        await tap('腿部');
        await tap('应用选择（1）');
        expect(applied, {TrainingFocus.legs});
      }
      expect(t.takeException(), isNull);
    });
  }
}
