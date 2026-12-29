import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/exercise_catalog.dart';
import 'package:forty_five_lb/exercise_library.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_progress_bar.dart';
import 'package:forty_five_lb/pose_demo.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';

const frame = ValueKey('thumbnail-frame');
const pull = '引体向上';
const assisted = '辅助引体向上';

// Compare actual pixels across the transparent margin of the pull-up image.
// Do not rely on the presence or absence of a particular decoration widget.
Future<int> checkBackground(WidgetTester t, Finder image) async {
  final picture = t.widget<Image>(image);
  final context = t.element(image);
  if (Theme.of(context).brightness == Brightness.light) {
    expect(picture.color, isNull);
  }
  await t.runAsync(() => precacheImage(picture.image, context));
  await t.pumpAndSettle();
  final rect = t.getRect(image);
  final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(frame));
  final pixels = (await t.runAsync(() async {
    final snapshot = await boundary.toImage();
    final bytes = await snapshot.toByteData();
    snapshot.dispose();
    return bytes!;
  }))!;
  int pixel(int x, int y) =>
      pixels.getUint32(4 * (y * boundary.size.width.round() + x));
  final x = rect.left.round();
  final y = rect.center.dy.round();
  final background = pixel(x - 2, y);
  expect(pixel(x + 2, y), background);
  expect(pixel(rect.right.round() - 3, y), background);
  expect(
    [for (int i = 4; i < rect.width - 4; i++) pixel(x + i, y)],
    contains(isNot(background)),
    reason: '人物和器械应保持可见',
  );
  return background;
}

void main() {
  Future<void> mount(WidgetTester t, Widget home, Brightness brightness) async {
    await t.pumpWidget(
      RepaintBoundary(
        key: frame,
        child: MaterialApp(theme: GymDesign.theme(brightness), home: home),
      ),
    );
    await t.pumpAndSettle();
  }

  for (final brightness in Brightness.values) {
    testWidgets('动作库及选中、未选中练法的图片透出各自行底色 $brightness', (t) async {
      final choices = [catalogEntry(pull)!, catalogEntry(assisted)!];
      await mount(t, ExerciseLibrary(choices: choices), brightness);
      await checkBackground(t, find.byType(Image));
      await t.tap(find.bySemanticsLabel('引体向上，2 种练法'));
      await t.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      final images = find.descendant(of: sheet, matching: find.byType(Image));
      expect(images, findsNWidgets(2));
      final selected = await checkBackground(t, images.first);
      final other = await checkBackground(t, images.last);
      expect(selected, isNot(other));
      if (brightness == Brightness.dark) {
        expect(selected, 0x362e20ff);
        expect(other, 0x22252aff);
      }
    });
  }

  testWidgets('深色今日训练卡和单项编辑图片跟随各自底色', (t) async {
    final now = DateTime(2026, 12, 29, 10);
    final log = MemoryLog()
      ..rows = [TrainingSet(pull, 0, 8, now, workout: 'w')];
    final colors = <int>{};
    for (final only in [null, pull]) {
      await mount(
        t,
        Scaffold(
          body: FloorEditor(
            key: ValueKey(only),
            rows: log.rows,
            now: now,
            currentTime: () => now,
            log: log,
            store: log.todayPlan,
            options: const GymOptions(),
            figure: DemoFigure.female,
            current: pull,
            currentId: 'w',
            onlyExercise: only,
            onSaved: (_) {},
            onSelect: (_) {},
          ),
        ),
        Brightness.dark,
      );
      final picture = find.image(
        AssetImage(exerciseThumbnail(pull, DemoFigure.female)!),
      );
      colors.add(await checkBackground(t, picture));
    }
    expect(colors, hasLength(2));
  });
}
