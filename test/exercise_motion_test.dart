import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/bench_motion.dart';
import 'package:forty_five_lb/exercise_motion.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/pose_demo.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';

void main() {
  test('回退演示按器械区分，仅两种上斜卧推使用固定上斜姿势', () {
    expect(exerciseMotions.keys.toSet(), {
      '平板哑铃卧推',
      '上斜哑铃卧推',
      '平板杠铃卧推',
      '哑铃弯举',
      '杠铃弯举',
      '徒手深蹲',
      '杠铃深蹲',
      '高位下拉',
      '上斜杠铃卧推',
      '曲杆弯举',
      '哑铃侧平举',
      '杠铃罗马尼亚硬拉',
      '杠铃俯身划船',
      '站姿杠铃推举',
      '坐姿哑铃推举',
      '引体向上',
      '辅助引体向上',
    });
    expect(
      {
        for (final entry in exerciseMotions.entries)
          if (entry.value.inclineDegrees != 0)
            entry.key: entry.value.inclineDegrees,
      },
      {'上斜哑铃卧推': 30, '上斜杠铃卧推': 30},
    );
    expect(exerciseMotions['平板哑铃卧推']!.inclineDegrees, 0);
    expect(exerciseMotions['平板杠铃卧推']!.inclineDegrees, 0);
    expect(exerciseMotions['上斜杠铃卧推']!.equipment, 'bar');
    expect(exerciseMotions['曲杆弯举']!.equipment, 'ez');
    expect(exerciseMotions['哑铃侧平举']!.family, 'raise');
    expect(exerciseMotions['平板杠铃卧推']!.equipment, 'bar');
    expect(exerciseMotions['徒手深蹲']!.equipment, 'free');
    expect(exerciseMotions['高位下拉']!.equipment, 'cable');
  });
  testWidgets('十七项 Floor 窄屏大字、关闭动画和缺少 WebView 时按动作回退，不误记组', (t) async {
    const storage = MethodChannel('45lb/storage');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      storage,
      (call) async => null,
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        storage,
        null,
      ),
    );
    await t.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final log = MemoryLog();
    for (final name in exerciseMotions.keys) {
      await t.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: TextScaler.linear(1.45),
            ),
            child: child!,
          ),
          home: TrainingPage(
            key: ValueKey(name),
            initialExercise: name,
            figure: DemoFigure.male,
            log: log,
            showNavigation: true,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.widget<BenchMotion>(find.byType(BenchMotion)).name, name);
      expect(t.widget<PoseDemo>(find.byType(PoseDemo)).demo, poseDemos[name]);
      expect(find.byTooltip('播放演示'), findsOneWidget);
      expect(t.takeException(), isNull);
    }
    expect(log.rows, isEmpty);
  });

  testWidgets('新增动作女性形象使用同名原演示', (t) async {
    for (final name in exerciseMotions.keys) {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            // The full guide hosts its demo in a scrolling list.
            body: ListView(
              children: [
                BenchMotion(
                  key: ValueKey(name),
                  name: name,
                  figure: DemoFigure.female,
                ),
              ],
            ),
          ),
        ),
      );
      final demo = t.widget<PoseDemo>(find.byType(PoseDemo));
      expect(demo.figure, DemoFigure.female);
      expect(demo.demo, poseDemos[name]);
      expect(find.byType(Slider), findsNothing);
    }
  });
}
