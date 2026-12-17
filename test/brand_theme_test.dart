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
    await t.pumpWidget(
      TrainingApp(
        gymStore: MemoryGym(),
        log: MemoryLog(),
        figureStore: MemoryFigureStore(DemoFigure.male),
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
    expect(find.byIcon(Icons.home_rounded), findsOneWidget);
    await t.tap(find.text('Floor'));
    await t.pumpAndSettle();
    final floor = find.descendant(
      of: find.byType(NavigationBar),
      matching: find.byIcon(Icons.fitness_center),
    );
    final mark = find.descendant(
      of: find.byType(NavigationBar),
      matching: find.byWidgetPredicate(
        (w) => w is Image && w.image == brandLogo,
      ),
    );
    expect(mark, findsOneWidget);
    expect(t.widget<Image>(mark).color, const Color(0xffbd932d));
    await t.tap(find.text('Week'));
    await t.pumpAndSettle();
    expect(IconTheme.of(t.element(floor)).color, theme.colorScheme.onSurface);
    expect(
      DefaultTextStyle.of(t.element(find.text('肌群'))).style.color,
      theme.colorScheme.surface,
    );
    expect(
      IconTheme.of(t.element(find.byIcon(Icons.calendar_today_outlined))).color,
      theme.colorScheme.onSurface,
    );
  });
}
