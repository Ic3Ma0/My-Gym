import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/exercise_atlas.dart';
import 'package:forty_five_lb/exercise_catalog.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/muscle_map.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final figure in DemoFigure.values) {
    for (final mode in Brightness.values) {
      testWidgets('图鉴 $figure $mode 双面点选、肌肉高亮和无障碍状态一致', (t) async {
        final hits = <GuideCategory>[];
        GuideCategory? selected;
        final size = mode == Brightness.light
            ? const Size(320, 220)
            : const Size(190, 250);
        await t.pumpWidget(
          MaterialApp(
            theme: GymDesign.theme(mode),
            home: Center(
              child: SizedBox.fromSize(
                size: size,
                child: StatefulBuilder(
                  builder: (context, update) => ExerciseAtlas(
                    figure: figure,
                    selected: selected,
                    onSelected: (part) => update(() {
                      hits.add(part);
                      selected = selected == part ? null : part;
                    }),
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        for (final back in [false, true]) {
          final asset = figure == DemoFigure.male
              ? standingImage(mode.name, back)
              : back
              ? figure.back
              : figure.front;
          expect(find.image(AssetImage(asset)), findsOneWidget);
        }
        final atlas = find.byType(ExerciseAtlas);
        final clips = find.descendant(
          of: atlas,
          matching: find.byType(ClipPath),
        );
        final center = t.getCenter(atlas);
        final scale = math.min(size.width / 1380, size.height / 1320);
        Offset point(bool back, double x, double y) =>
            center + Offset((back ? 104 : -656) + x, y - 660) * scale;
        await t.tapAt(center);
        await t.tapAt(point(false, 276, 85));
        expect(hits, isEmpty);
        expect(clips, findsNothing);

        Future<void> check(
          GuideCategory part,
          String name,
          bool back,
          double x,
          double y, {
          int highlights = 1,
        }) async {
          final action = find.bySemanticsLabel('选择$name');
          expect(action, findsOneWidget);
          final before = hits.length;
          await t.tapAt(point(back, x, y));
          await t.pumpAndSettle();
          expect(hits, hasLength(before + 1));
          expect(hits.last, part);
          expect(
            t.getSemantics(action),
            isSemantics(isButton: true, isSelected: true, hasTapAction: true),
          );
          expect(clips, findsNWidgets(highlights));
          // Check the visible contour at the tapped position on the right face.
          final paths = [
            for (final clip in clips.evaluate())
              if ((t.getCenter(find.byWidget(clip.widget)).dx > center.dx) ==
                  back)
                (clip.widget as ClipPath).clipper!.getClip(
                  const Size(552, 1320),
                ),
          ];
          expect(
            paths.any((path) => path.contains(Offset(x, y))),
            isTrue,
            reason: name,
          );
        }

        await check(GuideCategory.chest, '胸部', false, 210, 330);
        await check(GuideCategory.back, '背部', true, 208, 348);
        await check(GuideCategory.abs, '核心', false, 230, 458);
        await check(GuideCategory.glutes, '臀部', true, 207, 630);
        await check(GuideCategory.legs, '腿部', false, 195, 785, highlights: 3);
        await check(GuideCategory.biceps, '肱二头肌', false, 112, 398);
        await check(GuideCategory.triceps, '肱三头肌', true, 440, 398);
        await check(
          GuideCategory.shoulders,
          '肩部',
          true,
          418,
          282,
          highlights: 2,
        );
        await check(
          GuideCategory.forearms,
          '前臂',
          false,
          79,
          534,
          highlights: 2,
        );
        await check(GuideCategory.neck, '颈部', true, 258, 211, highlights: 2);
        await check(GuideCategory.legs, '腿部', true, 174, 1000, highlights: 3);
        await t.tap(find.bySemanticsLabel('选择腿部'));
        await t.pumpAndSettle();
        expect(hits.last, GuideCategory.legs);
        expect(selected, isNull);
        expect(clips, findsNothing);
        expect(t.takeException(), isNull);
      });
    }
  }
}
