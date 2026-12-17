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
  test('首批按器械区分，只有哑铃卧推可调凳角', () {
    expect(exerciseMotions.keys.toSet(), {
      '平板哑铃卧推',
      '上斜哑铃卧推',
      '平板杠铃卧推',
      '哑铃弯举',
      '杠铃弯举',
      '徒手深蹲',
      '杠铃深蹲',
      '高位下拉',
    });
    expect(exerciseMotions.keys.where((n) => benchAngle(n) != null), [
      '平板哑铃卧推',
      '上斜哑铃卧推',
    ]);
    expect(exerciseMotions['平板杠铃卧推']!.equipment, 'bar');
    expect(exerciseMotions['徒手深蹲']!.equipment, 'free');
    expect(exerciseMotions['高位下拉']!.equipment, 'cable');
  });
  testWidgets('八项 Floor 窄屏大字、关闭动画和缺少 WebView 时按动作回退，不误记组', (t) async {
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
}
