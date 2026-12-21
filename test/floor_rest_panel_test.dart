import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_rest_panel.dart';
import 'package:forty_five_lb/rest_notification.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';
import 'floor_e_motion_test.dart' show deleteLatestSetAndClose;

void main() {
  late MemoryLog log;
  setUp(() => log = MemoryLog());
  Future<void> open(WidgetTester t, {int seconds = 90}) async {
    await t.pumpWidget(
      MaterialApp(
        home: TrainingPage(
          log: log,
          figure: DemoFigure.male,
          initialExercise: '引体向上',
          options: GymOptions(rest: seconds),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String label) async {
    final target = (label.startsWith('记下 ')
        ? find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · ${label.substring(3)}'))
        : find.text(label));
    await t.ensureVisible(target);
    await t.tap(target);
    await t.pumpAndSettle();
  }

  const save = '记下 自重 × 8 次';
  final rest = find.byType(FloorRestPanel);
  testWidgets('暂停和调整不写组，结束后保留输入，前后台切换不复现', (t) async {
    await open(t);
    await tap(t, save);
    await tap(t, '暂停');
    expect(find.text('01:30'), findsOneWidget);
    await tap(t, '+15 秒');
    expect(find.text('01:45'), findsOneWidget);
    await tap(t, '−15 秒');
    await tap(t, '继续');
    expect(find.text('暂停'), findsOneWidget);
    for (final label in ['增加重量', '增加次数']) {
      final target = find.byTooltip(label);
      await t.ensureVisible(target);
      await t.tap(target);
      await t.pumpAndSettle();
    }
    await t.tap(find.byTooltip('跳过休息'));
    await t.pumpAndSettle();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(rest, findsNothing);
    expect(log.rows, hasLength(1));
    expect(log.rows.single.kg, 0);
    expect(
      find.bySemanticsLabel(RegExp('记下第 [0-9]+ 组 · 5 kg × 9 次')),
      findsOneWidget,
    );
    await t.tap(find.text('今日训练'));
    await t.pumpAndSettle();
    await deleteLatestSetAndClose(t);
    expect(log.rows, isEmpty);
  });
  testWidgets('提前记组替换计时，删除末组不恢复上一个倒计时，减到零仅结束休息', (t) async {
    await open(t, seconds: 15);
    await tap(t, save);
    await tap(t, '暂停');
    await tap(t, save);
    expect(find.text('暂停'), findsOneWidget);
    expect(log.rows, hasLength(2));
    await t.tap(find.text('今日训练'));
    await t.pumpAndSettle();
    await deleteLatestSetAndClose(t);
    expect(rest, findsNothing);
    expect(log.rows, hasLength(1));
    await tap(t, save);
    await tap(t, '−15 秒');
    expect(rest, findsNothing);
    expect(log.rows, hasLength(2));
  });
  testWidgets('休息关闭时只显示成功反馈', (t) async {
    await open(t, seconds: 0);
    await tap(t, save);
    expect(rest, findsNothing);
    expect(log.rows, hasLength(1));
  });
  testWidgets('到时自动退出，旧回调无法结束新一组', (t) async {
    int exits = 0;
    Future<void> show(int remaining) => t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FloorRestPanel(
            compact: false,
            clock: RestClock({
              'workout': 'w',
              'exercise': 'e',
              'source': '$remaining',
              'end': DateTime.now().millisecondsSinceEpoch + remaining,
            }),
            onAction: null,
            onExpired: () => exits++,
          ),
        ),
      ),
    );
    await show(100);
    await show(60000);
    await t.pump(const Duration(milliseconds: 150));
    expect(exits, 0);
    await show(-1);
    await t.pump(const Duration(milliseconds: 1));
    expect(exits, 1);
  });
}
