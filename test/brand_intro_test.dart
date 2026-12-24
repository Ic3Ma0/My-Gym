import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/brand_intro.dart';
import 'package:forty_five_lb/brand_theme.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/main.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

// Keep the callback captured before cancellation to simulate queued delivery.
class _PendingLogo extends ImageStream {
  late ImageStreamListener queued;
  int added = 0;
  int removed = 0;

  @override
  void addListener(ImageStreamListener listener) {
    added++;
    queued = listener;
    super.addListener(listener);
  }

  @override
  void removeListener(ImageStreamListener listener) {
    expect(listener, same(queued));
    removed++;
    super.removeListener(listener);
  }

  ui.Image succeed() {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(16, 16);
    picture.dispose();
    queued.onImage(ImageInfo(image: image), false);
    return image;
  }

  void fail() =>
      queued.onError!(StateError('logo unavailable'), StackTrace.current);
}

class _FailOnce extends MemoryFigureStore {
  int reads = 0;

  @override
  Future<DemoFigure?> read() async {
    if (++reads == 1) throw StateError('read failed');
    return super.read();
  }
}

Widget _app(MemoryFigureStore store) => TrainingApp(
  showIntro: true,
  figureStore: store,
  log: MemoryLog(),
  gymStore: MemoryGym(),
);

void main() {
  final title = find.byKey(const ValueKey('introWordmark'));

  for (final action in ['减少动态效果', '销毁', '解析失败', '解析成功']) {
    testWidgets('未缓存 Logo 等待期间$action，首帧只释放一次，忽略迟到回调', (t) async {
      final stream = _PendingLogo();
      const home = ValueKey('home');
      Widget app({bool reduce = false}) => MediaQuery(
        data: MediaQueryData(disableAnimations: reduce),
        child: BrandIntro(
          logoStream: stream,
          child: const ColoredBox(key: home, color: bodyWhite),
        ),
      );
      t.binding.resetFirstFrameSent();
      await t.pumpWidget(app());
      await t.pump(const Duration(milliseconds: 500));
      expect(t.binding.sendFramesToEngine, isFalse);
      expect(stream.added, 1);
      expect(stream.removed, 0);
      expect(find.byKey(home).hitTestable(), findsNothing);
      switch (action) {
        case '减少动态效果':
          await t.pumpWidget(app(reduce: true));
          expect(t.binding.sendFramesToEngine, isTrue);
          expect(find.byKey(home).hitTestable(), findsOneWidget);
          await t.pumpWidget(app());
        case '销毁':
          await t.pumpWidget(const SizedBox());
        case '解析失败':
          stream.fail();
          await t.pump();
        case '解析成功':
          final image = stream.succeed();
          await t.pump();
          expect(t.binding.sendFramesToEngine, isTrue);
          expect(title, findsOneWidget);
          expect(image.debugDisposed, isFalse);
          await t.pump(const Duration(milliseconds: 2400));
          expect(image.debugDisposed, isTrue);
      }
      expect(t.binding.sendFramesToEngine, isTrue);
      expect(stream.removed, 1);
      // A second outstanding defer must survive both stale callbacks.
      t.binding.resetFirstFrameSent();
      t.binding.deferFirstFrame();
      try {
        expect(stream.succeed().debugDisposed, isTrue);
        stream.fail();
        expect(t.binding.sendFramesToEngine, isFalse);
      } finally {
        t.binding.allowFirstFrame();
      }
      await t.pump();
      expect(t.binding.sendFramesToEngine, isTrue);
      expect(stream.added, 1);
      expect(stream.removed, 1);
      expect(title, findsNothing);
      if (action != '销毁') {
        expect(find.byKey(home).hitTestable(), findsOneWidget);
      }
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('冷启并行加载首页，淡入完成才可操作，个人中心返回、切页和恢复均不重播', (t) async {
    await t.pumpWidget(const SizedBox());
    final context = t.element(find.byType(SizedBox));
    await t.runAsync(() => precacheImage(brandLogo, context));
    await t.pumpWidget(_app(MemoryFigureStore()));
    await t.pump();
    final fade = find
        .descendant(
          of: find.byType(BrandIntro),
          matching: find.byType(FadeTransition),
        )
        .first;
    final opacity = t.widget<FadeTransition>(fade).opacity;
    final profile = find.byTooltip('个人中心');
    await t.pump(const Duration(milliseconds: 400));
    expect(title, findsOneWidget);
    expect(find.text('My Gym'), findsNWidgets(2));
    final home = t.element(profile);
    expect(opacity.value, 0);
    expect(profile.hitTestable(), findsNothing);
    await t.pump(const Duration(milliseconds: 1500));
    expect(opacity.value, 0);
    await t.pump(const Duration(milliseconds: 250));
    expect(opacity.value, closeTo(.5, .01));
    await t.tapAt(t.getCenter(profile));
    await t.pump(const Duration(milliseconds: 249));
    expect(opacity.value, greaterThan(.99));
    expect(title, findsOneWidget);
    expect(profile.hitTestable(), findsNothing);
    await t.pump(const Duration(milliseconds: 1));
    expect(opacity.value, 1);
    expect(title, findsNothing);
    expect(profile.hitTestable(), findsOneWidget);
    expect(find.text('My Gym'), findsOneWidget);
    expect(t.element(profile), same(home));
    await t.tap(profile);
    await t.pumpAndSettle();
    expect(find.text('跟随系统'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(profile.hitTestable(), findsOneWidget);
    expect(title, findsNothing);
    await t.tap(find.text('Week'));
    await t.pumpAndSettle();
    expect(find.text('一周训练'), findsOneWidget);
    await t.tap(find.text('Floor'));
    await t.pumpAndSettle();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(find.text('今日训练'), findsOneWidget);
    expect(title, findsNothing);
  });

  testWidgets('回弹中开启减少动态效果，立即解锁首页，关闭后不重播', (t) async {
    await t.pumpWidget(const SizedBox());
    final context = t.element(find.byType(SizedBox));
    await t.runAsync(() => precacheImage(brandLogo, context));
    await t.pumpWidget(_app(MemoryFigureStore()));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1215));
    expect(title, findsOneWidget);
    final platform = t.platformDispatcher;
    addTearDown(platform.clearAccessibilityFeaturesTestValue);
    platform.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    await t.pump();
    expect(title, findsNothing);
    expect(find.byTooltip('个人中心').hitTestable(), findsOneWidget);
    platform.clearAccessibilityFeaturesTestValue();
    await t.pump();
    expect(title, findsNothing);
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
    expect(title, findsNothing);
    await t.tap(find.text('形象读取失败，点此重试'));
    await t.pumpAndSettle();
    expect(store.reads, 2);
    expect(find.text('My Gym'), findsOneWidget);
    expect(title, findsNothing);
  });
}
