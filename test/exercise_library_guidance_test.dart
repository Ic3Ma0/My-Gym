import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/exercise_library.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/pose_demo.dart';

void main() {
  Future<void> gear(WidgetTester t, String name) async {
    await t.tap(find.bySemanticsLabel('筛选器械'));
    await t.pumpAndSettle();
    final button = find.widgetWithText(TextButton, name);
    await t.ensureVisible(button);
    await t.pumpAndSettle();
    await t.tap(button);
    await t.pumpAndSettle();
    await t.tap(find.byType(FilledButton));
    await t.pumpAndSettle();
  }

  testWidgets('指导页按形象使用静态图，卧推、别名与器械组合过滤', (t) async {
    for (final figure in DemoFigure.values) {
      await t.pumpWidget(
        MaterialApp(
          theme: GymDesign.theme(),
          home: ExerciseLibrary.guides(figure: figure),
        ),
      );
      await t.pumpAndSettle();
      final images = t
          .widgetList<Image>(find.byType(Image))
          .map(
            (w) => ((w.image as ResizeImage).imageProvider as AssetImage)
                .assetName,
          );
      expect(
        images.take(4),
        [
          '平板杠铃卧推',
          '平板哑铃卧推',
          '坐姿器械推胸',
          '蝴蝶机夹胸',
        ].map((n) => exerciseThumbnail(n, figure)),
      );
      expect(images.any((p) => p.endsWith('.gif')), isFalse);
      expect(find.byType(PoseDemo), findsNothing);
      for (final (family, variant) in [
        ('杠铃卧推', '上斜杠铃卧推'),
        ('哑铃卧推', '上斜哑铃卧推'),
      ]) {
        expect(find.text(variant), findsNothing);
        await t.tap(find.bySemanticsLabel(RegExp('^$family，')));
        await t.pumpAndSettle();
        expect(find.text(variant), findsOneWidget);
        expect(
          find.image(AssetImage(exerciseThumbnail(variant, figure)!)),
          findsOneWidget,
        );
        await t.tap(find.byTooltip('关闭'));
        await t.pumpAndSettle();
      }
    }
    await t.tap(find.text('胸部'));
    await t.enterText(find.byType(TextField), '卧推');
    await gear(t, '哑铃');
    expect(find.text('平板杠铃卧推'), findsNothing);
    expect(find.text('平板哑铃卧推'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'incline dumbbell bench press');
    await t.pumpAndSettle();
    expect(find.text('平板哑铃卧推'), findsNothing);
    expect(find.text('上斜哑铃卧推'), findsOneWidget);
    await t.tap(find.byTooltip('清空搜索'));
    await t.pumpAndSettle();
    expect(find.text('平板哑铃卧推'), findsOneWidget);
  });

  testWidgets('小屏深色大字减少动画，横滑至末端，空态复位，长名完整显示', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        theme: GymDesign.theme(Brightness.dark),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(1.8),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: const ExerciseLibrary.guides(figure: DemoFigure.male),
      ),
    );
    await t.drag(find.text('胸部'), const Offset(-550, 0));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('核心'));
    await t.pumpAndSettle();
    await t.tap(find.text('核心'));
    await t.pump();
    expect(find.text('卷腹'), findsOneWidget);
    await t.enterText(find.byType(TextField), '卧推');
    await t.pumpAndSettle();
    await t.tap(find.text('清空筛选'));
    await t.pumpAndSettle();
    expect(find.text('全部').hitTestable(), findsOneWidget);
    await gear(t, '固定器械');
    await t.enterText(find.byType(TextField), '坐姿器械臂屈伸');
    await t.pumpAndSettle();
    final title = find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.text('坐姿器械臂屈伸'),
    );
    expect(t.getSize(title).height, greaterThan(50));
    expect(t.takeException(), isNull);
  });

  testWidgets('器械筛选后滚动打开指导与图鉴，返回保持位置', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 650));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        theme: GymDesign.theme(),
        home: const ExerciseLibrary.guides(figure: DemoFigure.female),
      ),
    );
    await gear(t, '固定器械');
    final target = find.text('坐姿器械臂屈伸');
    await t.scrollUntilVisible(
      target,
      350,
      scrollable: find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollable),
      ),
    );
    await t.pumpAndSettle();
    final position = t.getCenter(target);
    for (final link in [target, find.text('器械图鉴')]) {
      await t.tap(link);
      await t.pumpAndSettle();
      expect(find.byType(ExerciseLibrary), findsNothing);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('固定器械 ×'), findsOneWidget);
      expect(t.getCenter(target), position);
    }
  });
}
