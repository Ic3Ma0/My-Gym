import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_theme.dart';
import 'package:forty_five_lb/pose_demo.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final full in [false, true]) {
      testWidgets('GIF $brightness 全屏=$full 控件实底、对比度与独立点击', (t) async {
        await t.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => t.binding.setSurfaceSize(null));
        var opens = 0;
        await t.pumpWidget(
          MaterialApp(
            theme: FloorTheme.theme(brightness),
            home: Scaffold(
              body: PoseDemo(
                demo: 'flat-bench-press',
                figure: DemoFigure.female,
                compact: true,
                fullscreen: full,
                expand: full ? null : () => opens++,
              ),
            ),
          ),
        );
        Finder check(IconData glyph) {
          final icon = find.byIcon(glyph);
          final button = find.ancestor(
            of: icon,
            matching: find.byType(IconButton),
          );
          final material = t.widget<Material>(
            find.descendant(of: button, matching: find.byType(Material)).first,
          );
          final bg = material.color!;
          final fg = IconTheme.of(t.element(icon)).color!;
          expect(bg.a, 1);
          final a = bg.computeLuminance() + .05;
          final b = fg.computeLuminance() + .05;
          expect(a > b ? a / b : b / a, greaterThanOrEqualTo(4.5));
          expect(t.getSize(button).shortestSide, greaterThanOrEqualTo(48));
          return button;
        }

        await t.tap(check(Icons.pause_rounded));
        await t.pumpAndSettle();
        expect(opens, 0);
        final play = check(Icons.play_arrow_rounded);
        if (!full) {
          final expand = check(Icons.fullscreen_rounded);
          expect(t.getRect(play).overlaps(t.getRect(expand)), isFalse);
          await t.tap(expand);
          await t.pumpAndSettle();
          expect(opens, 1);
        } else {
          expect(find.byIcon(Icons.fullscreen_rounded), findsNothing);
        }
        await t.tap(play);
        await t.pumpAndSettle();
        check(Icons.pause_rounded);
      });
    }
  }
}
