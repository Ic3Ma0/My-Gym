import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/brand_theme.dart';
import 'package:forty_five_lb/exercise_catalog.dart';
import 'package:forty_five_lb/exercise_library.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/pose_demo.dart';

const a = '平板杠铃卧推', b = '上斜杠铃卧推', c = '平板哑铃卧推';
void main() {
  Set<String>? result;
  final original = {a};
  Future<void> tap(WidgetTester t, Finder f) async {
    if (f.hitTestable().evaluate().isEmpty) await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> open(
    WidgetTester t, {
    double scale = 1,
    List<Exercise> choices = catalog,
  }) async {
    result = null;
    await t.pumpWidget(
      MaterialApp(
        theme: buildBrandTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await Navigator.push<Set<String>>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ExerciseLibrary(
                      choices: choices,
                      planned: original,
                      logged: const {a},
                      planFigure: DemoFigure.female,
                    ),
                  ),
                );
              },
              child: const Text('进入'),
            ),
          ),
        ),
      ),
    );
    await tap(t, find.text('进入'));
  }

  testWidgets('已练去重锁定，女版缩略图，跨部位器械和关键词保留选择顺序', (t) async {
    await open(t);
    expect(find.text('已练'), findsOneWidget);
    expect(find.text('已选 1 项'), findsOneWidget);
    final images = t.widgetList<Image>(find.byType(Image));
    expect(
      images.map((w) => (w.image as AssetImage).assetName),
      contains(exerciseThumbnail(a, DemoFigure.female)),
    );
    await tap(t, find.text(a));
    expect(find.text('已选 1 项'), findsOneWidget);
    await tap(t, find.text(c));
    await tap(t, find.byTooltip('筛选器械'));
    await tap(t, find.text('杠铃').last);
    expect(find.text(c), findsNothing);
    expect(find.text(b), findsNothing);
    await tap(t, find.bySemanticsLabel(RegExp('^杠铃卧推，')));
    await tap(t, find.text(b));
    await tap(t, find.byTooltip('筛选部位'));
    await tap(t, find.text('背部').last);
    expect(find.text(b), findsNothing);
    await t.enterText(find.byType(TextField), '划船');
    await t.pumpAndSettle();
    await tap(t, find.text('杠铃俯身划船'));
    await t.enterText(find.byType(TextField), '没有这种动作');
    await t.pumpAndSettle();
    expect(find.textContaining('没有匹配'), findsOneWidget);
    await tap(t, find.byTooltip('清空搜索'));
    expect(find.text('杠铃俯身划船'), findsOneWidget);
    expect(find.text('已选 4 项'), findsOneWidget);
    await tap(t, find.text('保存安排'));
    expect(result!.toList(), [a, c, b, '杠铃俯身划船']);
    expect(original, {a});
  });
  testWidgets('整行切换，返回放弃草稿', (t) async {
    await open(t);
    await tap(t, find.bySemanticsLabel(RegExp('^杠铃卧推，')));
    final p = t.getCenter(find.text(b));
    for (final n in [2, 1, 2]) {
      await t.tapAt(
        Offset(t.getTopRight(find.byType(CustomScrollView)).dx - 35, p.dy),
      );
      await t.pumpAndSettle();
      expect(find.text('已选 $n 项'), findsOneWidget);
    }
    await t.pageBack();
    await t.pumpAndSettle();
    expect(result, isNull);
    expect(original, {a});
  });
  testWidgets('窄屏大字、键盘、无图长名，最后一行可见可选且不被保存栏覆盖', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 568);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetViewInsets);
    const long = '自定义哑铃上斜卧推慢速离心变式训练';
    await open(t, scale: 1.6, choices: exerciseChoices([long]));
    await t.enterText(find.byType(TextField), '自定义');
    t.view.viewInsets = const FakeViewPadding(bottom: 270);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.byIcon(Icons.fitness_center_rounded), findsOneWidget);
    await tap(t, find.byTooltip('清空搜索'));
    t.view.resetViewInsets();
    await t.pumpAndSettle();
    final view = t.state<ScrollableState>(
      find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    for (int i = 0; i < 4; i++) {
      view.position.jumpTo(view.position.maxScrollExtent);
      await t.pumpAndSettle();
    }
    expect(find.text(long).hitTestable(), findsOneWidget);
    expect(
      t.getBottomLeft(find.text(long)).dy,
      lessThan(t.getTopLeft(find.text('保存安排')).dy),
    );
    await tap(t, find.text(long));
    await tap(t, find.text('保存安排'));
    expect(result, {a, long});
    expect(t.takeException(), isNull);
  });
}
