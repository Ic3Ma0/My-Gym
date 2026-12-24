import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/brand_intro.dart';
import 'package:forty_five_lb/brand_theme.dart';

void main() {
  for (final background in [inkBlack, bodyWhite]) {
    testWidgets('小屏 $background 低位蓄力、提拉、衰减回弹、字标定格及交接', (t) async {
      await t.pumpWidget(const SizedBox());
      final context = t.element(find.byType(SizedBox));
      await t.runAsync(() => precacheImage(brandLogo, context));
      const key = ValueKey('frame');
      final dark = background == inkBlack;
      await t.pumpWidget(
        Center(
          child: RepaintBoundary(
            key: key,
            child: SizedBox(
              width: 270,
              height: 589.5,
              child: BrandIntro(
                background: background,
                child: ColoredBox(color: dark ? bodyWhite : inkBlack),
              ),
            ),
          ),
        ),
      );
      final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(key));
      var now = 0;
      late ByteData pixels;
      Future<void> frame(int ms) async {
        await t.pump(Duration(milliseconds: ms - now));
        now = ms;
        pixels = (await t.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 4);
          expect(image.width, 1080);
          expect(image.height, 2358);
          final bytes = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          image.dispose();
          return bytes!;
        }))!;
        expect(t.takeException(), isNull);
      }

      int red(int x, int y) => pixels.getUint8((1080 * y + x) * 4);
      bool goldAt(int x, int y) =>
          red(x, y) - pixels.getUint8((1080 * y + x) * 4 + 2) > 45;
      double center(int x) {
        final rows = [
          for (var y = 900; y < 1400; y++)
            if (goldAt(x, y)) y,
        ];
        expect(rows, isNotEmpty, reason: 'x=$x at $now');
        return (rows.first + rows.last + 1) / 2;
      }

      int leftEdge(int y) =>
          List.generate(540, (i) => i).firstWhere((x) => goldAt(x, y));
      int rightEdge(int y) =>
          List.generate(540, (i) => 1079 - i).firstWhere((x) => goldAt(x, y));
      final bg = dark ? 9 : 247;
      await frame(0);
      expect(center(540), closeTo(1179, 1));
      expect(leftEdge(1179), closeTo(305, 3));
      await frame(315);
      expect(center(410), closeTo(1197, 2));
      expect(center(540), closeTo(1183, 2));
      expect((leftEdge(1157) - leftEdge(1237)).abs(), lessThan(3));
      expect((rightEdge(1157) - rightEdge(1237)).abs(), lessThan(3));
      await frame(568);
      expect(center(410), closeTo(1138, 2));
      expect(leftEdge(1098) - leftEdge(1178), inInclusiveRange(5, 10));
      void checkTitle(double opacity, double offset) {
        final title = find.text('My Gym');
        final fade = find
            .ancestor(of: title, matching: find.byType(Opacity))
            .first;
        expect(t.widget<Opacity>(fade).opacity, closeTo(opacity, .001));
        expect(
          t.getCenter(title).dy - t.getCenter(find.byKey(key)).dy,
          closeTo(offset / 4, .01),
        );
      }

      for (final (ms, dy) in [
        (820, 0),
        (928, -18),
        (1070, 9),
        (1215, -4),
        (1280, -3),
        (1320, -1.4),
        (1390, 0),
        (1475, 0),
        (1480, 0),
      ]) {
        await frame(ms);
        if (ms == 1320) checkTitle(0, 126);
        if (ms == 1475) checkTitle(.5, 114);
        final y = 1079 + dy.round();
        expect(center(410), closeTo(y, 1.5), reason: 'left at $ms');
        expect(center(670), closeTo(y, 1.5), reason: 'right at $ms');
        expect(center(540), closeTo(y + dy * .45, 1.5), reason: 'bar at $ms');
        expect(leftEdge(y - 40) - leftEdge(y + 40), inInclusiveRange(12, 20));
        expect(rightEdge(y - 40) - rightEdge(y + 40), inInclusiveRange(12, 20));
        expect(red(540, 970), bg);
        expect(red(540, 1175), bg);
        expect(red(540, y), closeTo(205, 3));
      }
      expect(find.byType(ShaderMask), findsNothing);
      final style = t.widget<Text>(find.text('My Gym')).style!;
      expect(style.fontFamily, brandFont);
      expect(style.fontWeight, FontWeight.w800);
      expect(style.color, dark ? bodyWhite : inkBlack);
      await frame(1630);
      checkTitle(1, 102);
      final settled = pixels.buffer.asUint8List();
      await frame(1850);
      expect(listEquals(pixels.buffer.asUint8List(), settled), isTrue);
      await frame(2070);
      final base = red(20, 20);
      expect(
        (red(540, 1079) - base).abs(),
        closeTo((205 - base).abs() * .5, 3),
      );
      await frame(2290);
      expect(red(540, 1079), red(20, 20));
      await frame(2400);
      expect(red(540, 1079), dark ? 247 : 9);
      expect(find.text('My Gym'), findsNothing);
    });
  }
}
