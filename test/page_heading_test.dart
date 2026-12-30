import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/brand_theme.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_header.dart';
import 'package:forty_five_lb/navigation_home.dart';
import 'package:forty_five_lb/training_calendar.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';

void main() {
  for (final width in [320.0, 393.0]) {
    for (final scale in [1.0, 1.3]) {
      for (final brightness in Brightness.values) {
        testWidgets('四页 Logo 和标题切换位置，月历复用当前周 $width $scale $brightness', (
          t,
        ) async {
          t.view.devicePixelRatio = 1;
          t.view.physicalSize = Size(width, width == 320 ? 668 : 852);
          t.view.padding = FakeViewPadding(top: width == 320 ? 20 : 59);
          t.view.viewPadding = t.view.padding;
          addTearDown(t.view.reset);
          t.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          await t.pumpWidget(
            MaterialApp(
              theme: GymDesign.theme(brightness),
              home: NavigationHome(
                figure: DemoFigure.male,
                currentTime: () => DateTime(2026, 12, 2, 16),
                onSaveFigure: (_) async {},
                gymStore: MemoryGym(),
                log: MemoryLog(),
              ),
            ),
          );
          await t.pumpAndSettle();
          final logo = find.descendant(
            of: find.byType(PageHeading),
            matching: find.image(brandLogo),
          );
          final mark = t.getRect(logo);
          expect(mark.width, width == 320 ? 31 : 34);
          expect(mark.left, width == 320 ? 12 : 20);
          Future<void> tap(Finder f) async {
            await t.tap(f.hitTestable());
            await t.pumpAndSettle();
            expect(t.takeException(), isNull);
          }

          for (final (page, title) in [
            ('Floor', '今日训练'),
            ('Progress', '训练进展'),
            ('Home', 'My Gym'),
            ('Week', '一周训练'),
          ]) {
            await tap(find.text(page));
            expect(t.getRect(logo), mark);
            if (page == 'Floor') {
              expect(find.byType(HeaderDate), findsNothing);
              final plans = t.getRect(find.byType(RoutineShortcut));
              expect(plans.center.dy, closeTo(mark.center.dy, .01));
              expect(
                plans.left,
                greaterThan(t.getRect(find.text(title)).right),
              );
            }
            if (page == 'Home') {
              final date = find.text('12月2日');
              final box = t.getRect(date);
              final row = t.widget<Row>(
                find.ancestor(of: date, matching: find.byType(Row)).first,
              );
              expect(row.spacing, width == 320 ? 3 : 4);
              expect(box.overlaps(t.getRect(find.text(title))), isFalse);
            }
            final label = find.text(title);
            expect(t.widget<Text>(label).strutStyle?.forceStrutHeight, isTrue);
            final text = t.getRect(label);
            expect(text.left, mark.right + (width == 320 ? 5 : 8));
            expect(text.center.dy, closeTo(mark.center.dy, .01));
            expect(text.right, lessThan(width));
          }
          await tap(find.byTooltip('上一周'));
          await tap(find.byTooltip('训练月历'));
          final calendar = t.widget<TrainingCalendar>(
            find.byType(TrainingCalendar),
          );
          expect(calendar.initial, DateTime(2026, 11, 29));
          await t.pageBack();
          await t.pumpAndSettle();
          expect(t.getRect(logo), mark);
        });
      }
    }
  }
}
