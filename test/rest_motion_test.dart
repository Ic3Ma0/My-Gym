import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/rest_motion.dart';
import 'package:forty_five_lb/rest_motion_picker.dart';
import 'package:forty_five_lb/rest_notification.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late int persisted;
  final poses = File('android/app/src/main/res/drawable/rest_poses.png')
      .readAsBytesSync();
  setUp(() {
    persisted = 0;
    messenger.setMockMethodCallHandler(RestNotification.channel, (call) async {
      switch (call.method) {
        case 'motion':
          return persisted;
        case 'selectMotion':
          return persisted = call.arguments as int;
        case 'poses':
          return poses;
        default:
          throw MissingPluginException();
      }
    });
  });
  tearDown(
    () => messenger.setMockMethodCallHandler(RestNotification.channel, null),
  );

  test('九款动效使用稳定顺序，重新读取保留选择，未知值安全回退', () async {
    expect(RestMotion.values.map((m) => m.label), [
      '杠铃配重',
      '三孔杠片',
      '壶铃摆动',
      '平板卧推',
      '俯卧撑',
      '冲刺跑',
      '心率脉冲',
      '冲刺刻度',
      '糖豆吞条',
      '原版',
    ]);
    expect(await RestMotion.read(), RestMotion.bar);
    for (final m in RestMotion.values) {
      await m.save();
      expect(await RestMotion.read(), m);
    }
    persisted = 99;
    expect(await RestMotion.read(), RestMotion.bar);
    final atlas = await RestMotion.atlas();
    expect(atlas.width, 24 * 120);
    expect(atlas.height, 9 * 96);
    atlas.dispose();
  });
  testWidgets('小屏大字关闭动效可切换，重开保留所选样式', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    Future<void> open() async {
      await t.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              disableAnimations: true,
              textScaler: TextScaler.linear(1.8),
            ),
            child: RestMotionPicker(key: UniqueKey()),
          ),
        ),
      );
      // The spinner schedules frames too. Give the real decoder time to
      // finish, then pump its result into the widget tree before checking.
      final loading = find.byType(CircularProgressIndicator);
      final title = find.text('组间休息  ·  ${RestMotion.values[persisted].label}');
      final choices = find.byType(InkWell).hitTestable();
      for (var attempt = 0; attempt < 500; attempt++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await t.pump();
        expect(t.takeException(), isNull);
        if (loading.evaluate().isEmpty &&
            title.evaluate().isNotEmpty &&
            choices.evaluate().isNotEmpty) {
          expect(loading, findsNothing);
          return;
        }
      }
      fail(
        '休息动效未就绪：选择 $persisted，加载指示器 ${loading.evaluate().length}，'
        '标题 ${title.evaluate().length}，可点击选项 ${choices.evaluate().length}',
      );
    }

    await open();
    expect(find.text('组间休息  ·  杠铃配重'), findsOneWidget);
    await t.scrollUntilVisible(find.text('糖豆吞条'), 220);
    await t.drag(find.byType(ListView), const Offset(0, -180));
    await t.pumpAndSettle();
    await t.tap(find.text('糖豆吞条'));
    await t.pumpAndSettle();
    expect(persisted, 8);
    await open();
    expect(find.text('组间休息  ·  糖豆吞条'), findsOneWidget);
    await t.scrollUntilVisible(find.text('原版'), 220);
    await t.ensureVisible(find.text('原版'));
    await t.pumpAndSettle();
    await t.tap(find.text('原版'));
    await t.pumpAndSettle();
    expect(persisted, 9);
    await open();
    expect(find.text('组间休息  ·  原版'), findsOneWidget);
    await t.scrollUntilVisible(find.text('杠铃配重'), 120);
    await t.tap(find.text('杠铃配重'));
    await t.pumpAndSettle();
    expect(persisted, 0);
    await open();
    expect(find.text('组间休息  ·  杠铃配重'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
