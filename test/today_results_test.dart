import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_sets.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

void main() {
  testWidgets('点今日总量可查看今天所有场次的训练总结，返回仍能继续训练', (t) async {
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day);
    final yesterday = midnight.subtract(const Duration(seconds: 1));
    final first = yesterday.toUtc().toIso8601String();
    final second = now.toUtc().toIso8601String();
    final log = MemoryLog()
      ..rows = [
        TrainingSet('坐姿绳索划船', 20, 10, now, workout: second),
        TrainingSet(
          '高位下拉',
          15,
          12,
          midnight,
          workout: first,
          finished: midnight,
        ),
        TrainingSet('高位下拉', 30, 9, yesterday, workout: first),
      ];
    await t.pumpWidget(
      TrainingApp(
        log: log,
        gymStore: MemoryGym()..options = const GymOptions(pounds: true),
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Floor'));
    await t.pumpAndSettle();
    expect(find.text('胸 · 0 组'), findsNothing);
    expect(find.text('背 · 2 组'), findsNothing);
    expect(find.text('· 2 个动作'), findsOneWidget);
    expect(find.widgetWithText(FloorSets, '44.1 lb × 10 次'), findsOneWidget);
    expect(find.widgetWithText(FloorSets, '33.1 lb × 12 次'), findsOneWidget);
    expect(find.widgetWithText(FloorSets, '66.1 lb × 9 次'), findsNothing);
    await t.tap(find.text('今天已练'));
    await t.pumpAndSettle();
    expect(find.text('训练完成'), findsOneWidget);
    expect(find.text('2'), findsNWidgets(2)); // 两组、两个动作
    expect(find.text('—'), findsOneWidget); // 零时长与进行中单组都不补一分钟
    expect(find.text('1 组'), findsNWidgets(2));
    expect(find.text('分享训练卡'), findsOneWidget);
    await t.tap(find.text('完成'));
    await t.pumpAndSettle();
    expect(find.text('结束训练'), findsOneWidget);
    expect(log.rows.first.finished, isNull);
    await t.tap(find.text('热身'));
    await t.pumpAndSettle();
    expect(find.text('训练前热身'), findsOneWidget);
    expect(find.text('分享训练卡'), findsNothing);
  });
  testWidgets('当天没有记录时点卡片可查看空状态', (t) async {
    await t.pumpWidget(
      TrainingApp(
        log: MemoryLog(),
        gymStore: MemoryGym(),
        figureStore: MemoryFigureStore(DemoFigure.female),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Floor'));
    await t.pumpAndSettle();
    expect(find.text('胸 · 0 组'), findsNothing);
    expect(find.byType(FloorSets), findsNothing);
    await t.tap(find.text('今天已练'));
    await t.pumpAndSettle();
    expect(find.text('0'), findsNWidgets(2));
    expect(find.text('—'), findsOneWidget);
    expect(find.text('今天还没有训练记录'), findsOneWidget);
  });

  testWidgets('手动选动作连记相同两组，撤销第三组后回到 Floor 首屏', (t) async {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final log = MemoryLog()..rows = [TrainingSet('平板杠铃卧推', 80, 8, yesterday)];
    await t.pumpWidget(
      TrainingApp(
        log: log,
        gymStore: MemoryGym()
          ..options = const GymOptions(floorSelection: {TrainingFocus.chest}),
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    Future<void> tap(Finder target) async {
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      await t.tap(target);
      await t.pumpAndSettle();
    }

    await tap(find.text('Floor'));
    await tap(find.text('手动选动作'));
    await tap(find.widgetWithText(ActionChip, '平板杠铃卧推'));
    await tap(find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 80 kg × 8 次')));
    await tap(find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 80 kg × 8 次')));
    await tap(find.byTooltip('增加重量'));
    await tap(find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 85 kg × 8 次')));
    await tap(find.byTooltip('撤销上一组'));
    await tap(find.text('Floor'));
    final actual = find.widgetWithText(FloorSets, '平板杠铃卧推');
    expect(actual.hitTestable(), findsOneWidget);
    expect(
      t.getTopLeft(actual).dy,
      lessThan(t.getTopLeft(find.text('训练部位')).dy),
    );
    expect(
      find.descendant(of: actual, matching: find.text('80 kg × 8 次')),
      findsOneWidget,
    );
    await tap(find.descendant(of: actual, matching: find.text('平板杠铃卧推')));
    expect(find.bySemanticsLabel('第1组，80 kg × 8 次'), findsOneWidget);
    expect(find.bySemanticsLabel('第2组，80 kg × 8 次'), findsOneWidget);
    expect(find.text('85 kg × 8 次'), findsNothing);
    expect(find.text('上次 80 kg × 8'), findsOneWidget);
    expect(find.textContaining('目标 '), findsNothing);
  });

  testWidgets('窄屏多动作按最近记组排序，直接展示其余动作并可展开早期组', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 740));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final log = MemoryLog()
      ..rows = [
        TrainingSet('高位下拉', 55, 6, now),
        TrainingSet('哑铃弯举', 10, 10, day),
        for (var n = 4; n >= 1; n--) TrainingSet('高位下拉', n * 10.0, 8, day),
        TrainingSet('杠铃深蹲', 100, 5, day),
      ];
    await t.pumpWidget(
      TrainingApp(
        log: log,
        gymStore: MemoryGym()..options = const GymOptions(pounds: true),
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Floor'));
    await t.pumpAndSettle();
    expect(
      t.getTopLeft(find.text('高位下拉')).dy,
      lessThan(t.getTopLeft(find.text('哑铃弯举')).dy),
    );
    expect(find.text('末组 121.3 lb × 6 次'), findsOneWidget);
    expect(find.text('杠铃深蹲'), findsOneWidget);
    expect(find.text('22 lb × 8 次'), findsNothing);
    await t.tap(find.text('高位下拉'));
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('第5组，121.3 lb × 6 次'), findsOneWidget);
    expect(find.bySemanticsLabel('第1组，22 lb × 8 次'), findsOneWidget);
    expect(find.text('杠铃深蹲'), findsOneWidget);
    expect(find.text('220.5 lb × 5 次'), findsOneWidget);
  });
}
