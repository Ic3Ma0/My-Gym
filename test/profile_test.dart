import 'memory_training_stores.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/main.dart';

import 'memory_figure_store.dart';

void main() {
  testWidgets('我的健身房只显示形象入口，切换页面后仍可查看', (t) async {
    await t.pumpWidget(
      TrainingApp(
        gymStore: MemoryGym(),
        log: MemoryLog(),
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('个人中心'));
    await t.pumpAndSettle();
    expect(find.text('我的形象'), findsOneWidget);
    expect(find.text('昵称'), findsNothing);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.text('Floor'));
    await t.pumpAndSettle();
    expect(find.text('今日训练'), findsOneWidget);
    await t.tap(find.text('Home'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('个人中心'));
    await t.pumpAndSettle();
    expect(find.text('昵称'), findsNothing);
  });

  testWidgets('Profile 修改形象：取消不写入，保存失败可重试，重启仍保留形象', (t) async {
    final figures = MemoryFigureStore(DemoFigure.male);
    Future<void> tapText(String text) async {
      final target = find.text(text);
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      if (target.hitTestable().evaluate().isEmpty) {
        await t.drag(find.byType(ListView).first, const Offset(0, -180));
        await t.pumpAndSettle();
      }
      await t.tap(target);
      await t.pumpAndSettle();
    }

    Future<void> launch() async {
      await t.pumpWidget(
        TrainingApp(
          gymStore: MemoryGym(),
          log: MemoryLog(),
          figureStore: figures,
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('My Gym'), findsOneWidget);
      await t.tap(find.byTooltip('个人中心'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('我的形象'),
        120,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.pumpAndSettle();
    }

    await launch();
    expect(find.text(DemoFigure.male.label), findsOneWidget);
    await tapText('我的形象');
    expect(
      t.widget<FigurePicker>(find.byType(FigurePicker)).initial,
      DemoFigure.male,
    );
    await tapText(DemoFigure.female.label);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(figures.figure, DemoFigure.male);
    expect(find.text(DemoFigure.male.label), findsOneWidget);

    await tapText('我的形象');
    await tapText(DemoFigure.female.label);
    figures.failWrites = true;
    await tapText('保存形象');
    expect(find.text('未能保存形象，请重试。'), findsOneWidget);
    expect(figures.figure, DemoFigure.male);
    figures.failWrites = false;
    await tapText('保存形象');
    expect(find.byType(FigurePicker), findsNothing);
    expect(find.text(DemoFigure.female.label), findsOneWidget);
    expect(find.text('昵称'), findsNothing);
    await t.pumpWidget(const SizedBox());
    await launch();
    expect(find.text(DemoFigure.female.label), findsOneWidget);
    expect(find.text('昵称'), findsNothing);
  });
}
