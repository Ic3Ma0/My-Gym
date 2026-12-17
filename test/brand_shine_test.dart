import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/brand_intro.dart';
import 'package:forty_five_lb/brand_theme.dart';

void main() {
  testWidgets('扫光从左片经过横杆到右片，闪点消退且不改变黑底', (t) async {
    await t.pumpWidget(const SizedBox());
    final context = t.element(find.byType(SizedBox));
    await t.runAsync(() => precacheImage(brandLogo, context));
    await t.pumpWidget(
      const Center(
        child: RepaintBoundary(
          child: SizedBox.square(
            dimension: 176,
            child: BrandIntro(child: SizedBox()),
          ),
        ),
      ),
    );
    final boundary = t.renderObject<RenderRepaintBoundary>(
      find.byType(RepaintBoundary).first,
    );
    Future<ByteData> frame(int elapsed) async {
      await t.pump(Duration(milliseconds: elapsed));
      final pixels = await t.runAsync(() async {
        final image = await boundary.toImage();
        expect(image.width, 176);
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        image.dispose();
        return bytes;
      });
      return pixels!;
    }

    final start = await frame(0);
    final left = await frame(71);
    final bar = await frame(60);
    final right = await frame(58);
    final flash = await frame(35);
    final end = await frame(56);
    int blue(ByteData data, int x, int y) =>
        data.getUint8((176 * y + x) * 4 + 2);
    for (final (data, x, y) in [
      (left, 41, 88),
      (bar, 88, 88),
      (right, 133, 88),
      (flash, 145, 65),
    ]) {
      expect(blue(data, x, y), greaterThan(blue(start, x, y) + 25));
      expect(blue(end, x, y), blue(start, x, y));
      for (final row in [16, 65, 111, 160]) {
        expect(blue(data, 88, row), 12);
      }
    }
    expect(blue(left, 133, 88), blue(start, 133, 88));
    expect(blue(right, 41, 88), blue(start, 41, 88));
    await t.pump(const Duration(milliseconds: 121));
    expect(find.byType(ShaderMask), findsNothing);
  });
}
