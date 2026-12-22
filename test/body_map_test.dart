import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/muscle_map.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_overview.dart';
import 'package:forty_five_lb/week_view.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('前后视图包含全部十组，肱二头和三头不串面', () {
    final front = standingPaths(false), back = standingPaths(true);
    expect({...front.keys, ...back.keys}, Muscle.values.toSet());
    expect(front.keys, isNot(contains(Muscle.triceps)));
    expect(back.keys, isNot(contains(Muscle.biceps)));
    expect(front[Muscle.biceps]!.contains(const Offset(104, 400)), isTrue);
    expect(back[Muscle.triceps]!.contains(const Offset(104, 400)), isTrue);
  });

  for (final brightness in Brightness.values) {
    testWidgets('Week $brightness 小屏大字，前后热区和滑动换周同步', (t) async {
      await t.binding.setSurfaceSize(const Size(320, 680));
      addTearDown(() => t.binding.setSurfaceSize(null));
      t.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final now = DateTime(2026, 12, 17, 12);
      final rows = [
        for (int i = 0; i < 6; i++)
          TrainingSet('平板杠铃卧推', 40, 8, now.subtract(Duration(minutes: i + 1))),
        for (int i = 0; i < 3; i++)
          TrainingSet(
            '高位下拉',
            30,
            8,
            now.subtract(Duration(days: 9, minutes: i)),
          ),
      ];
      Muscle? selected;
      await t.pumpWidget(
        MaterialApp(
          theme: GymDesign.theme(brightness),
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                WeekView(
                  rows: rows,
                  data: TrainingOverview(rows, now),
                  figure: DemoFigure.male,
                  options: const GymOptions(),
                  onTrainMuscle: (m) => selected = m,
                ),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final map = find.byType(BodyMap);
      Map<Muscle, double> counts() => t.widget<BodyMap>(map).counts;
      expect(counts()[Muscle.chest], 6);
      expect(find.bySemanticsLabel('6 组 · 1 个训练日'), findsOneWidget);
      for (final back in [false, true]) {
        expect(
          find.image(AssetImage(standingImage(brightness.name, back))),
          findsOneWidget,
        );
        final rect = t.getRect(
          find
              .descendant(of: map, matching: find.byType(AspectRatio))
              .at(back ? 1 : 0),
        );
        await t.tapAt(
          rect.topLeft + Offset(rect.width * .38, rect.height * .25),
        );
        await t.pumpAndSettle();
        expect(find.text(back ? '背 · 0 组' : '胸 · 6 组'), findsOneWidget);
        await t.tap(find.text('去训练'));
        await t.pumpAndSettle();
        expect(selected, back ? Muscle.back : Muscle.chest);
      }
      await t.dragFrom(
        t.getTopLeft(map) + const Offset(5, 20),
        const Offset(175, 0),
      );
      await t.pumpAndSettle();
      expect(counts()[Muscle.back], 3);
      expect(counts()[Muscle.chest] ?? 0, 0);
      expect(find.bySemanticsLabel('3 组 · 1 个训练日'), findsOneWidget);
      expect(balanceColor(Muscle.back, counts()[Muscle.back]!), nearly);
      expect(find.byType(BodyMap), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
