import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/brand_theme.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_header_type.dart';
import 'package:forty_five_lb/floor_header.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/training_history.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

void main() {
  for (final width in [320.0, 393.0]) {
    for (final scale in [1.0, 1.6]) {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        testWidgets('Progress 与 Floor 对齐，范围单击选择及取消 $width $scale $mode', (
          t,
        ) async {
          t.view.devicePixelRatio = 1;
          t.view.physicalSize = Size(width, width == 320 ? 670 : 852);
          t.view.padding = FakeViewPadding(top: width == 320 ? 20 : 59);
          t.view.viewPadding = t.view.padding;
          addTearDown(t.view.reset);
          t.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          final now = DateTime.now();
          final names = List.generate(12, (i) => '自选动作$i');
          final gym = MemoryGym()
            ..options = GymOptions(
              custom: {
                for (final n in names) n: const CustomMachine('胸部', 20, ''),
              },
            );
          final log = MemoryLog()
            ..rows = [
              for (final n in names)
                TrainingSet(n, 20, 8, now.subtract(const Duration(days: 1))),
              TrainingSet(
                names.first,
                10,
                8,
                now.subtract(const Duration(days: 40)),
              ),
            ];
          await t.pumpWidget(
            TrainingApp(
              initialMode: mode,
              log: log,
              gymStore: gym,
              figureStore: MemoryFigureStore(DemoFigure.male),
            ),
          );
          await t.pumpAndSettle();
          Future<void> tap(Finder f) async {
            expect(f.hitTestable(), findsOneWidget);
            await t.tap(f.hitTestable());
            await t.pumpAndSettle();
          }

          await tap(find.text('Floor'));
          final logo = find.descendant(
            of: find.byType(PageHeading),
            matching: find.byWidgetPredicate(
              (w) => w is Image && w.image == brandLogo && w.color == null,
            ),
          );
          final floorLogo = t.getRect(logo);
          final floorTitle = t.getRect(find.text('今日训练'));
          await tap(find.text('Progress'));
          expect(t.getRect(logo), floorLogo);
          expect(t.getRect(find.text('训练进展')), floorTitle);
          final count = find.text('12 个动作');
          expect(t.widget<Text>(count).style!.fontFamily, brandFont);
          expect(
            find.ancestor(of: count, matching: find.byType(FloorHeaderText)),
            findsOneWidget,
          );
          await tap(find.text('只看进步'));
          expect(find.text('1 个动作'), findsOneWidget);
          final menu = find.byTooltip('选择统计范围');
          final entries = find.byType(PopupMenuItem<ProgressRange>);
          final start = ProgressRange.eightWeeks.start(now)!;
          final until = now.year == start.year ? '' : '${now.year}/';
          final expected = TextStyle(
            inherit: false,
            fontFamily: brandFont,
            fontFamilyFallback: const [
              'PingFang SC',
              'Noto Sans CJK SC',
              'sans-serif',
            ],
            fontSize: 16,
            fontWeight: FontWeight.w600,
            height: 1.25,
            letterSpacing: 0,
            color: Theme.of(t.element(menu)).colorScheme.onSurface,
          );
          void checkRangeText(Finder label) {
            final rich = find.descendant(
              of: label,
              matching: find.byType(RichText),
            );
            final rendered = t.widget<RichText>(rich);
            expect(rendered.text.style, expected);
            expect(rendered.textScaler.scale(16), closeTo(16 * scale, .01));
            expect(t.getRect(rich).height, closeTo(20 * scale, 1));
          }

          for (final label in [
            '${start.year}',
            '${start.month}/${start.day}',
            '– $until${now.month}/${now.day}',
            ProgressRange.eightWeeks.label,
          ]) {
            checkRangeText(find.text(label));
          }
          await tap(menu);
          expect(entries, findsNWidgets(6));
          for (final value in ProgressRange.values) {
            checkRangeText(
              find.descendant(of: entries, matching: find.text(value.label)),
            );
          }
          final lines = find.byType(PopupMenuDivider);
          expect(lines, findsNWidgets(5));
          for (var i = 0; i < 5; i++) {
            final line = t.widget<PopupMenuDivider>(lines.at(i));
            expect(line.indent, 14);
            expect(line.endIndent, 14);
            expect(
              line.color,
              Theme.of(t.element(menu)).colorScheme.outlineVariant,
            );
            expect(
              t.getCenter(lines.at(i)).dy,
              inInclusiveRange(
                t.getBottomLeft(entries.at(i)).dy,
                t.getTopLeft(entries.at(i + 1)).dy,
              ),
            );
          }
          await t.tapAt(const Offset(305, 5));
          await t.pumpAndSettle();
          expect(entries, findsNothing);
          var current = ProgressRange.eightWeeks;
          for (final next in [
            ...ProgressRange.values.skip(1),
            ProgressRange.eightWeeks,
          ]) {
            await tap(menu);
            final selected = find.widgetWithText(
              PopupMenuItem<ProgressRange>,
              current.label,
            );
            expect(
              t.getSemantics(selected),
              isSemantics(isChecked: true, hasTapAction: true),
            );
            final check = find.byIcon(Icons.check_rounded);
            expect(
              find.descendant(of: selected, matching: check),
              findsOneWidget,
            );
            expect(
              t.widget<Icon>(check).color,
              Theme.of(t.element(menu)).colorScheme.tertiary,
            );
            final target = find.widgetWithText(
              PopupMenuItem<ProgressRange>,
              next.label,
            );
            expect(t.getSize(target).height, greaterThanOrEqualTo(48));
            await tap(target);
            expect(entries, findsNothing);
            expect(find.text(next.label), findsOneWidget);
            checkRangeText(find.text(next.label));
            expect(
              find.text(next == ProgressRange.month ? '暂无进步记录' : '1 个动作'),
              findsOneWidget,
            );
            current = next;
          }
        });
      }
    }
  }
}
