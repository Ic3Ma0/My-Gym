import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/brand_theme.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/main.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance() + .05;
  final y = b.computeLuminance() + .05;
  return x > y ? x / y : y / x;
}

void main() {
  test('中性实色按钮、深色面板和选中控件的文字对比度', () {
    const c = brandColors;
    expect(c.primary, const Color(0xffd4d7dc));
    expect(contrast(c.onPrimary, c.primary), greaterThanOrEqualTo(4.5));
    for (final bg in [
      c.surface,
      c.surfaceContainer,
      c.surfaceContainerHigh,
      c.surfaceContainerHighest,
    ]) {
      for (final fg in [c.onSurface, c.onSurfaceVariant, c.primary, c.error]) {
        expect(contrast(fg, bg), greaterThanOrEqualTo(4.5));
      }
    }
    expect(
      contrast(c.secondaryContainer, c.onSecondaryContainer),
      greaterThanOrEqualTo(4.5),
    );
  });

  testWidgets('主按钮为石墨灰实色白字，禁用时有区分', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: buildBrandTheme(),
        home: Scaffold(
          body: Column(
            children: [
              FilledButton(onPressed: () {}, child: const Text('记下')),
              const FilledButton(onPressed: null, child: Text('保存中')),
            ],
          ),
        ),
      ),
    );
    expect(
      DefaultTextStyle.of(t.element(find.text('记下'))).style.color,
      bodyWhite,
    );
    Material surface(String text) => t.widget<Material>(
      find.descendant(
        of: find.widgetWithText(FilledButton, text),
        matching: find.byType(Material),
      ),
    );
    expect(surface('记下').color, graphite);
    expect(contrast(bodyWhite, graphite), greaterThanOrEqualTo(4.5));
    expect(contrast(graphite, inkBlack), greaterThanOrEqualTo(3));
    expect(surface('保存中').color, isNot(graphite));
    expect(
      find.descendant(
        of: find.byType(FilledButton),
        matching: find.byType(Ink),
      ),
      findsNothing,
    );
  });

  testWidgets('首页沿用原标志，Floor 选中项为金色标志，Week 共用浅色导航', (t) async {
    const key = ValueKey('brand-frame');
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: TrainingApp(
          gymStore: MemoryGym(),
          log: MemoryLog(),
          figureStore: MemoryFigureStore(DemoFigure.male),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(
      find.image(const AssetImage('assets/brand/one-more-set.png')),
      findsOneWidget,
    );
    expect(
      DefaultTextStyle.of(t.element(find.text('开始训练'))).style.color,
      bodyWhite,
    );
    expect(
      find.ancestor(
        of: find.text('开始训练'),
        matching: find.byWidgetPredicate(
          (w) => w is Material && w.color == graphite,
        ),
      ),
      findsOneWidget,
    );
    final theme = Theme.of(t.element(find.byType(NavigationBar)));
    expect(theme.scaffoldBackgroundColor, const Color(0xfff5f6f8));
    expect(theme.navigationBarTheme.indicatorColor, Colors.transparent);
    // Sample the composited icon, including its opacity and any image tint.
    Future<void> checkPixels(Finder icon, Map<Offset, Color> probes) async {
      final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(key));
      final center = boundary.globalToLocal(t.getCenter(icon));
      const scale = 3.0;
      final image = (await t.runAsync(
        () => boundary.toImage(pixelRatio: scale),
      ))!;
      try {
        final bytes = (await t.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
        ))!;
        for (final MapEntry(key: offset, value: expected) in probes.entries) {
          final p = (center + offset) * scale;
          final i = 4 * (p.dy.floor() * image.width + p.dx.floor());
          final actual = Color.fromARGB(
            bytes.getUint8(i + 3),
            bytes.getUint8(i),
            bytes.getUint8(i + 1),
            bytes.getUint8(i + 2),
          );
          // Allow minor differences in gradient interpolation and image filtering.
          expect(
            actual,
            isSameColorAs(expected, threshold: 10 / 255),
            reason: '$icon at $offset',
          );
        }
      } finally {
        image.dispose();
      }
    }

    Finder glyph(String label) => find.descendant(
      of: find.widgetWithText(NavigationDestination, label),
      matching: find.byType(CustomPaint),
    );
    // Roof, walls, base, then the two plates and bar inside the open house.
    await checkPixels(glyph('Home'), {
      const Offset(0, -9): const Color(0xffedd5a7),
      const Offset(-8.5, 4): const Color(0xfff9e5bb),
      const Offset(8.5, 4): const Color(0xffe5ca97),
      const Offset(0, 9): const Color(0xffddbf89),
      const Offset(-4, .5): const Color(0xffecd4a5),
      const Offset(0, 3): const Color(0xffd1b077),
      const Offset(4, 5): const Color(0xffe7cc98),
      const Offset(0, -3): Colors.white,
      const Offset(0, 5): Colors.white,
    });
    await t.runAsync(
      () => precacheImage(brandLogo, t.element(find.byType(NavigationBar))),
    );
    await t.tap(find.text('Floor'));
    await t.pumpAndSettle();
    final floor = find.widgetWithText(NavigationDestination, 'Floor');
    final mark = find.descendant(of: floor, matching: find.image(brandLogo));
    expect(mark, findsOneWidget);
    expect(t.widget<Image>(mark).color, isNull);
    await checkPixels(mark, {
      const Offset(-8, -3): const Color(0xffe3c99b),
      Offset.zero: const Color(0xffcaab74),
      const Offset(7, 3): const Color(0xffedd4a2),
      const Offset(0, -4): Colors.white,
      const Offset(0, 4): Colors.white,
    });
    await t.tap(find.text('Week'));
    await t.pumpAndSettle();
    expect(mark, findsNothing);
    final idle = glyph('Floor');
    expect(IconTheme.of(t.element(idle)).color, theme.colorScheme.onSurface);
    // Both edges of each diagonal plate and the shaft return to muted ink.
    final dim = theme.colorScheme.onSurfaceVariant;
    expect(dim, const Color(0xff565960));
    await checkPixels(idle, {
      const Offset(-5, 1.7): dim,
      Offset.zero: dim,
      const Offset(5, -1.7): dim,
      const Offset(-7, 4.1): dim,
      const Offset(7, -4.1): dim,
      const Offset(-5, -5): Colors.white,
      const Offset(5, 5): Colors.white,
    });
    expect(
      DefaultTextStyle.of(t.element(find.text('肌群分布'))).style.color,
      theme.colorScheme.onSurface,
    );
    expect(
      IconTheme.of(t.element(find.byIcon(Icons.chevron_left))).color,
      theme.colorScheme.onSurfaceVariant,
    );

    // Before the details appear, both shells have lifted. The center bar
    // must already have moved down into the bend, leaving its old top clear.
    for (final label in ['Home', 'Week', 'Progress']) {
      await t.tap(find.text(label));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      await checkPixels(glyph(label), switch (label) {
        'Home' => {
          const Offset(0, -10): const Color(0xffdecaa1),
          const Offset(-4, 1): Colors.white,
          const Offset(0, 1): Colors.white,
        },
        'Week' => {
          const Offset(0, -8): const Color(0xffd8c196),
          const Offset(-5, -3): Colors.white,
          const Offset(0, 0): Colors.white,
        },
        _ => {
          const Offset(0, -7): Colors.white,
          const Offset(-1, -3): const Color(0xffd0b688),
          const Offset(-6, 1): const Color(0xffe5d2ac),
          const Offset(5, 0): const Color(0xffd9c194),
          const Offset(0, 3): const Color(0xffc8ac7a),
        },
      });
      await t.pumpAndSettle();
    }
  });
}
