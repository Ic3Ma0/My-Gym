import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/brand_intro.dart';
import 'package:forty_five_lb/brand_theme.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/main.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

class _FailOnce extends MemoryFigureStore {
  int reads = 0;

  @override
  Future<DemoFigure?> read() async {
    if (++reads == 1) throw StateError('read failed');
    return super.read();
  }
}

Widget _app(MemoryFigureStore store) => BrandIntro(
  child: TrainingApp(
    figureStore: store,
    log: MemoryLog(),
    gymStore: MemoryGym(),
  ),
);

void main() {
  final logo = find.byWidgetPredicate(
    (w) => w is Image && w.image == brandLogo && w.width == 176,
  );

  testWidgets('扫光 280ms 后淡出 120ms，首页已加载，切换标签和回到前台不重播', (t) async {
    await t.pumpWidget(const SizedBox());
    final context = t.element(find.byType(SizedBox));
    await t.runAsync(() => precacheImage(brandLogo, context));
    await t.pumpWidget(_app(MemoryFigureStore()));
    await t.pump();
    await t.pump(const Duration(milliseconds: 279));
    expect(find.text('My Gym'), findsOneWidget);
    expect(logo, findsOneWidget);
    expect(t.getCenter(logo), t.getCenter(find.byType(BrandIntro)));
    final fade = find.ancestor(of: logo, matching: find.byType(FadeTransition));
    final opacity = t.widget<FadeTransition>(fade).opacity;
    expect(opacity.value, 1);
    await t.pump(const Duration(milliseconds: 1));
    expect(opacity.value, closeTo(1, 1e-6));
    await t.pump(const Duration(milliseconds: 60));
    expect(opacity.value, closeTo(0.5, 0.02));
    await t.pump(const Duration(milliseconds: 60));
    expect(opacity.value, 0);
    // The animation controller reports completion on the next tick.
    await t.pump(const Duration(milliseconds: 1));
    expect(logo, findsNothing);
    expect(find.text('My Gym'), findsOneWidget);
    await t.tap(find.text('Week'));
    await t.pumpAndSettle();
    expect(find.text('一周训练'), findsOneWidget);
    await t.tap(find.text('Floor'));
    await t.pumpAndSettle();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(find.text('今日训练'), findsOneWidget);
    expect(logo, findsNothing);
  });

  testWidgets('减少动态效果时直接进入，读取失败可重试', (t) async {
    final platform = t.binding.platformDispatcher;
    platform.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(platform.clearAccessibilityFeaturesTestValue);
    final store = _FailOnce();
    await t.pumpWidget(_app(store));
    await t.pump();
    expect(logo, findsNothing);
    await t.tap(find.text('形象读取失败，点此重试'));
    await t.pumpAndSettle();
    expect(store.reads, 2);
    expect(find.text('My Gym'), findsOneWidget);
    expect(logo, findsNothing);
  });
}
