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
    ExerciseSearchSession? session,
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
                      session: session,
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

  testWidgets('安排动作共用图墙、肌群和快搜，回车选择不直接保存，重开仅保留列数和最近搜索', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final session = ExerciseSearchSession();
    await open(t, session: session);
    final input = find.byType(TextField);
    expect(find.text('安排动作'), findsOneWidget);
    expect(t.getTopLeft(input).dy, greaterThan(650));
    expect(
      t.getBottomLeft(input).dy,
      lessThan(t.getTopLeft(find.text('保存安排')).dy),
    );
    await tap(t, find.byTooltip('切成三列'));
    expect(session.threeColumns, isTrue);
    await tap(t, find.bySemanticsLabel('展开肌群图'));
    await tap(t, find.bySemanticsLabel('选择背部'));
    expect(find.text('背部 · 72 项'), findsOneWidget);
    await tap(t, find.text('收起'));
    expect(find.text(a), findsNothing);
    await t.enterText(input, 'pulldown');
    await t.pumpAndSettle();
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    expect(find.text('已选 2 项'), findsOneWidget);
    expect(result, isNull);
    expect(original, {a});
    await tap(t, find.bySemanticsLabel('高位下拉，5 种练法'));
    await tap(t, find.text('宽握高位下拉'));
    await tap(t, find.text('窄握高位下拉'));
    await tap(t, find.text('完成'));
    expect(find.text('已选 4 项'), findsOneWidget);
    await tap(t, find.text('保存安排'));
    expect(result!.toList(), [a, '高位下拉', '宽握高位下拉', '窄握高位下拉']);
    await tap(t, find.text('进入'));
    expect(find.byTooltip('切成两列'), findsOneWidget);
    expect(find.text('已选 1 项'), findsOneWidget);
    await tap(t, input);
    expect(find.text('pulldown'), findsOneWidget);
    await tap(t, find.text('清除'));
    expect(find.text('pulldown'), findsNothing);
  });
  testWidgets('已练去重锁定，女版缩略图，跨部位器械和关键词保留选择顺序', (t) async {
    await open(t);
    expect(find.text('已练'), findsOneWidget);
    expect(find.text('已选 1 项'), findsOneWidget);
    final images = t.widgetList<Image>(find.byType(Image));
    expect(
      images.map((w) {
        final image = w.image;
        return ((image is ResizeImage ? image.imageProvider : image)
                as AssetImage)
            .assetName;
      }),
      contains(exerciseThumbnail(a, DemoFigure.female)),
    );
    await tap(t, find.text(a));
    expect(find.text('已选 1 项'), findsOneWidget);
    await tap(t, find.text(c));
    await tap(t, find.bySemanticsLabel('筛选器械'));
    await tap(t, find.text('杠铃').last);
    await tap(t, find.textContaining(RegExp(r'^查看 [0-9]+ 项')));
    expect(find.text(c), findsNothing);
    expect(find.text(b), findsNothing);
    await tap(t, find.bySemanticsLabel(RegExp('^杠铃卧推，')));
    await tap(t, find.text(b));
    await tap(t, find.text('完成'));
    expect(find.text('已练 · 另选 1 种'), findsOneWidget);
    await tap(t, find.text('背部'));
    expect(find.text(b), findsNothing);
    await t.enterText(find.byType(TextField), '划船');
    await t.pumpAndSettle();
    await tap(t, find.text('杠铃俯身划船', findRichText: true));
    await t.enterText(find.byType(TextField), '没有这种动作');
    await t.pumpAndSettle();
    expect(find.textContaining('没有匹配'), findsOneWidget);
    await tap(t, find.byTooltip('清空搜索'));
    expect(find.text('杠铃俯身划船', findRichText: true), findsOneWidget);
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
        Offset(t.getTopRight(find.byType(ListView).last).dx - 35, p.dy),
      );
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.check_circle_rounded), findsNWidgets(n - 1));
    }
    await tap(t, find.text('完成'));
    expect(find.text('已选 2 项'), findsOneWidget);
    expect(original, {a});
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
