import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/bench_motion.dart';
import 'package:forty_five_lb/exercise_motion.dart';
import 'package:forty_five_lb/exercise_catalog.dart';
import 'package:forty_five_lb/exercise_guide.dart';
import 'package:forty_five_lb/exercise_library.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/pose_demo.dart';
import 'package:material_ui/material_ui.dart';

class _TextBundle extends CachingAssetBundle {
  _TextBundle(this.guides);
  final ByteData guides;
  @override
  Future<ByteData> load(String key) async =>
      key == guideAsset ? guides : await rootBundle.load(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('带专属缩略图的动作按示范形象加载人物图', () async {
    final paths = <String>{};
    for (final figure in DemoFigure.values) {
      for (final name in originalCatalog.map((e) => e.name)) {
        final path = exerciseThumbnail(name, figure)!;
        expect(paths.add(path), isTrue, reason: name);
        expect(path, contains(figure.name));
        expect(path, isNot(contains('equipment-clay')));
        expect((await rootBundle.load(path)).lengthInBytes, greaterThan(0));
      }
    }
  });
  test('指导与内置动作一一对应，每项都有中文步骤及主练肌群', () async {
    final text = await rootBundle.loadString(guideAsset);
    final guides = parseGuides(text);
    expect((jsonDecode(text) as List).length, guides.length);
    expect(guides.keys.toSet(), originalCatalog.map((e) => e.name).toSet());
    final chinese = RegExp('[一-鿿]');
    for (final item in guides.values) {
      expect(item.steps.length, greaterThanOrEqualTo(2));
      expect(item.steps.every(chinese.hasMatch), isTrue);
      expect(item.target, matches(chinese));
    }
    expect(guides['平板杠铃卧推']?.sourceId, '0025');
    expect(guides.containsKey(legacyBench), isFalse);
  });
  testWidgets('图鉴部位与搜索、器械取交集，指导与速记共用筛选', (t) async {
    expect(originalCatalog.every((e) => guideCategory(e) != null), isTrue);
    await t.pumpWidget(
      const MaterialApp(home: ExerciseLibrary.guides(figure: DemoFigure.male)),
    );
    expect(find.text('全部部位'), findsNothing);
    expect(find.text('平板杠铃卧推'), findsOneWidget);
    for (final label in [
      '胸部',
      '背部',
      '腿部',
      '臀部',
      '肩部',
      '二头',
      '三头',
      '核心',
      '前臂',
      '颈部',
      '有氧',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    Future<void> tap(String label) async {
      await t.ensureVisible(find.text(label));
      await t.pumpAndSettle();
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }

    await tap('臀部');
    expect(find.text('杠铃臀推'), findsOneWidget);
    expect(find.text('坐姿腿屈伸'), findsNothing);
    await tap('二头');
    expect(find.text('杠铃弯举'), findsOneWidget);
    await tap('三头');
    expect(find.text('绳索下压'), findsOneWidget);
    expect(find.text('杠铃弯举'), findsNothing);
    await t.tap(find.bySemanticsLabel('筛选器械'));
    await t.pumpAndSettle();
    expect(find.text('全部器械'), findsOneWidget);
    await t.tap(find.widgetWithText(TextButton, '哑铃'));
    await t.pumpAndSettle();
    await t.tap(find.byType(FilledButton));
    await t.pumpAndSettle();
    expect(find.text('绳索下压'), findsNothing);
    expect(find.text('哑铃过顶臂屈伸'), findsOneWidget);
    await t.enterText(find.byType(TextField), '卧推');
    await t.pumpAndSettle();
    expect(find.text('哑铃地板卧推'), findsOneWidget);
    await t.enterText(find.byType(TextField), '平板哑铃卧');
    await t.pumpAndSettle();
    expect(find.textContaining('没有匹配的动作'), findsOneWidget);
    await tap('全部');
    expect(find.text('平板哑铃卧推'), findsOneWidget);
    expect(find.text('平板杠铃卧推'), findsNothing);
    await t.pumpWidget(
      const MaterialApp(
        home: ExerciseLibrary(key: ValueKey('picker'), choices: catalog),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('全部'), findsOneWidget);
    expect(find.text('二头'), findsOneWidget);
    expect(find.text('动作图鉴'), findsOneWidget);
  });
  test('每个内置动作都包含男女各一套可解码的多帧循环 GIF', () async {
    final assets = (await AssetManifest.loadFromAssetBundle(rootBundle))
        .listAssets()
        .where((s) => s.startsWith('assets/exercise-motion/'))
        .toSet();
    final expected = {
      for (final demo in poseDemos.values)
        for (final figure in DemoFigure.values) motionAsset(demo, figure),
    };
    expect(poseDemos.keys.toSet(), originalCatalog.map((e) => e.name).toSet());
    expect(expected.length, originalCatalog.length * DemoFigure.values.length);
    expect(assets, expected);
    for (final path in assets) {
      final data = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      expect(codec.frameCount, greaterThan(3));
      expect(codec.repetitionCount, -1);
      codec.dispose();
    }
    expect(poseDemos.containsKey(legacyBench), isFalse);
  });
  testWidgets('动作库按选定形象自动播放 GIF，可暂停和继续', (t) async {
    final bundle = _TextBundle(
      (await t.runAsync(() => rootBundle.load(guideAsset)))!,
    );
    await t.pumpWidget(
      MaterialApp(
        builder: (_, child) =>
            DefaultAssetBundle(bundle: bundle, child: child!),
        home: const ExerciseLibrary.guides(figure: DemoFigure.female),
      ),
    );
    await t.tap(find.text('平板杠铃卧推'));
    await t.pumpAndSettle();
    expect(find.text('动作步骤'), findsNothing);
    expect(find.text('动作演示'), findsOneWidget);
    expect(
      (t.widget<Image>(find.byType(Image)).image as AssetImage).assetName,
      'assets/exercise-motion/flat-bench-press-female.gif',
    );
    await t.ensureVisible(find.text('暂停演示'));
    await t.pumpAndSettle();
    await t.tap(find.text('暂停演示'));
    await t.pump();
    expect(TickerMode.valuesOf(t.element(find.byType(Image))).enabled, isFalse);
    await t.tap(find.text('播放演示'));
    await t.pump();
    expect(TickerMode.valuesOf(t.element(find.byType(Image))).enabled, isTrue);
  });
  testWidgets('从动作库搜索具体变式，打开指导再返回不丢搜索状态', (t) async {
    final data = await t.runAsync(() => rootBundle.load(guideAsset));
    final bundle = _TextBundle(data!);
    await t.pumpWidget(
      MaterialApp(
        builder: (_, child) =>
            DefaultAssetBundle(bundle: bundle, child: child!),
        home: const ExerciseLibrary.guides(figure: DemoFigure.male),
      ),
    );
    await t.enterText(find.byType(TextField), '上斜哑铃');
    await t.pumpAndSettle();
    await t.tap(find.text('上斜哑铃卧推'));
    await t.pumpAndSettle();
    expect(find.text('主练肌群'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('动作步骤'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('动作步骤'), findsOneWidget);
    expect(find.text('动作演示'), findsOneWidget);
    expect(
      (t.widget<Image>(find.byType(Image)).image as AssetImage).assetName,
      motionAsset('incline-dumbbell-press', DemoFigure.male),
    );
    final guide = parseGuides(
      utf8.decode(data.buffer.asUint8List()),
    )['上斜哑铃卧推']!;
    await t.scrollUntilVisible(
      find.text(guide.steps.last),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text(guide.steps.last), findsOneWidget);
    expect(find.textContaining('Exercises Dataset'), findsNothing);
    expect(find.textContaining('#0314'), findsNothing);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('上斜哑铃卧推'), findsOneWidget);
    expect(find.text('平板杠铃卧推'), findsNothing);
  });

  testWidgets('男性指导页十七项均可收放，WebView 不可用时回退同名原演示', (t) async {
    final bundle = _TextBundle(
      (await t.runAsync(() => rootBundle.load(guideAsset)))!,
    );
    for (final name in exerciseMotions.keys) {
      await t.pumpWidget(
        MaterialApp(
          builder: (_, child) =>
              DefaultAssetBundle(bundle: bundle, child: child!),
          home: ExerciseGuide(
            key: ValueKey(name),
            exercise: catalog.firstWhere((e) => e.name == name),
            figure: DemoFigure.male,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.widget<BenchMotion>(find.byType(BenchMotion)).name, name);
      expect(t.widget<PoseDemo>(find.byType(PoseDemo)).demo, poseDemos[name]);
      await t.tap(find.text('收起演示'));
      await t.pumpAndSettle();
      expect(find.byType(BenchMotion), findsNothing);
      expect(find.text('动作步骤'), findsOneWidget);
      await t.tap(find.text('展开演示'));
      await t.pumpAndSettle();
      expect(find.byType(BenchMotion), findsOneWidget);
    }
  });
}
