import 'memory_training_stores.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/figure_store.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_figure_store.dart';

void main() {
  test('示范形象单独持久化，旧训练记录和昵称不变', () async {
    final dir = await Directory.systemTemp.createTemp('figure-test-');
    addTearDown(() => dir.delete(recursive: true));
    final log = TrainingLog(directory: dir);
    final legacyNickname = File('${dir.path}/profile-nickname.txt');
    final set = TrainingSet('深蹲', 42.5, 8, DateTime(2025, 1, 3));
    await log.save([set]);
    await legacyNickname.writeAsString('举铁新人');
    final store = FigureStore(directory: dir);
    expect(await store.read(), isNull);
    for (final figure in DemoFigure.values) {
      await store.save(figure);
      expect(await FigureStore(directory: dir).read(), figure);
    }
    expect((await log.read()).single.toJson(), set.toJson());
    expect(await legacyNickname.readAsString(), '举铁新人');
  });

  testWidgets('首次启动直接进入 My Gym，形象可在我的健身房更换', (t) async {
    final store = MemoryFigureStore();
    await t.pumpWidget(
      TrainingApp(gymStore: MemoryGym(), log: MemoryLog(), figureStore: store),
    );
    await t.pumpAndSettle();
    expect(find.text('My Gym'), findsOneWidget);
    expect(find.byType(FigurePicker), findsNothing);
    expect(store.figure, isNull);
    await t.tap(find.byTooltip('个人中心'));
    await t.pumpAndSettle();
    expect(find.text('训练偏好'), findsOneWidget);
    Future<void> tap(Finder target) async {
      await t.ensureVisible(target);
      await t.tap(target);
      await t.pumpAndSettle();
    }

    await tap(find.text('我的形象'));
    expect(
      t.widget<FigurePicker>(find.byType(FigurePicker)).initial,
      DemoFigure.male,
    );
    Iterable<String> previews() => t
        .widgetList<Image>(find.byType(Image))
        .map((image) => (image.image as AssetImage).assetName);
    expect(previews(), containsAll(DemoFigure.values.map((f) => f.front)));
    await tap(find.text(DemoFigure.female.label));
    await tap(find.text('背面'));
    expect(previews(), containsAll(DemoFigure.values.map((f) => f.back)));
    expect(store.figure, isNull);
    await tap(find.text('保存形象'));
    expect(store.figure, DemoFigure.female);
    expect(find.text('我的健身房'), findsOneWidget);
    expect(find.byType(FigurePicker), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      TrainingApp(gymStore: MemoryGym(), log: MemoryLog(), figureStore: store),
    );
    await t.pumpAndSettle();
    expect(find.text('My Gym'), findsOneWidget);
    expect(find.byType(FigurePicker), findsNothing);
  });
}
