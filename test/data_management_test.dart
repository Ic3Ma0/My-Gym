import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/data_backup.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/figure_store.dart';
import 'package:forty_five_lb/gym_equipment.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/system_workout.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Home 头像 → 设置与数据管理，系统取消、预览取消、确认覆盖、返回刷新', (t) async {
    final dir = (await t.runAsync(
      () => Directory.systemTemp.createTemp('gym-data-ui-'),
    ))!;
    addTearDown(() => dir.delete(recursive: true));
    final log = TrainingLog(directory: dir);
    final gym = GymStore(directory: dir);
    final date = DateTime(2023);
    final data = GymBackup(
      [TrainingSet('高位下拉', 10, 8, date)],
      const GymOptions(pounds: true),
      [],
      null,
      ThemeMode.dark,
      DemoFigure.female,
      false,
      {},
    );
    final bridge = t.binding.defaultBinaryMessenger;
    var cancel = true;
    final retired = <List<String>>[];
    List<int>? exported;
    bridge.setMockMethodCallHandler(workoutChannel, (call) async {
      if (call.method == 'retireRecordedLock') {
        retired.add(List<String>.from(call.arguments['ids']));
        return null;
      }
      if (call.method == 'openData') {
        return cancel ? null : exported ?? utf8.encode(data.encode());
      }
      if (call.method == 'saveData') {
        expect(call.arguments['type'], 'json');
        exported = call.arguments['bytes'] as List<int>;
        return true;
      }
      return null;
    });
    addTearDown(() => bridge.setMockMethodCallHandler(workoutChannel, null));
    Future<void> animate() async {
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
    }

    Future<void> waitFor(Finder target) async {
      for (var i = 0; i < 700 && target.evaluate().isEmpty; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 2)),
        );
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(
        target,
        findsOneWidget,
        reason: t
            .widgetList<Text>(find.byType(Text))
            .map((w) => w.data)
            .join("|"),
      );
      await animate();
    }

    Future<void> tap(String label) async {
      final f = find.text(label);
      await t.ensureVisible(f);
      await animate();
      await t.tap(f);
      await t.pump();
    }

    await t.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => t.binding.setSurfaceSize(null));
    t.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      TrainingApp(
        log: log,
        gymStore: gym,
        figureStore: FigureStore(directory: dir),
      ),
    );
    await waitFor(find.byTooltip('个人中心'));
    expect(find.byType(NavigationDestination), findsNWidgets(4));
    await t.tap(find.byTooltip('个人中心'));
    await t.pump();
    await waitFor(find.text('我的器械'));
    await tap('重量单位');
    await animate();
    await tap('lb');
    await animate();
    await tap('保存');
    await animate();
    await waitFor(find.text('lb'));
    expect(
      await t.runAsync(() async => (await gym.readOptions()).pounds),
      isTrue,
    );
    await tap('训练偏好');
    await animate();
    await tap('提升力量');
    await animate();
    await tap('保存');
    await animate();
    await waitFor(find.textContaining('提升力量 ·'));
    await tap('数据管理');
    await animate();
    await tap('导入备份');
    await waitFor(find.text('已取消选择'));
    cancel = false;
    await tap('导入备份');
    await waitFor(find.text('导入预览'));
    await tap('取消');
    await waitFor(find.text('已取消，本机数据未更改'));
    expect(await t.runAsync(log.read), isEmpty);
    await tap('导入备份');
    await waitFor(find.text('导入预览'));
    await tap('完整恢复…');
    await animate();
    expect(await t.runAsync(log.read), isEmpty);
    await tap('确认覆盖');
    await waitFor(find.text('已恢复 1 组'));
    expect(await t.runAsync(log.read), hasLength(1));
    await tap('导出完整备份');
    await waitFor(find.text('已导出 1 组训练记录'));
    expect(GymBackup.decode(utf8.decode(exported!)).rows, hasLength(1));

    // Exercise the real export and restore isolates. Only the file picker
    // is mocked, handing the exact saved bytes back to openData.
    await t.runAsync(() async {
      await log.save([
        TrainingSet('高位下拉', 55, 8, date, workout: 'am', note: 'memo'),
      ]);
      final lock = File('${dir.path}/lock-sets/later.json');
      await lock.parent.create();
      await lock.writeAsString(
        jsonEncode(
          TrainingSet(
            '高位下拉',
            65,
            8,
            date.add(const Duration(hours: 1)),
            workout: 'am',
            eventId: 'later',
          ),
        ),
      );
    });
    await tap('导出完整备份');
    await waitFor(find.text('已导出 2 组训练记录'));
    final sets = jsonDecode(utf8.decode(exported!))['data']['sets'];
    expect(sets[0]['note'], 'memo');
    expect(sets[1].containsKey('note'), isFalse);
    await t.runAsync(() async {
      await log.save(await log.read());
      await log.save([]);
      await File('${dir.path}/lock-sets/local-only.json').writeAsString(
        jsonEncode(
          TrainingSet(
            '高位下拉',
            20,
            8,
            date,
            workout: 'old',
            eventId: 'local-only',
          ),
        ),
      );
    });
    await tap('导入备份');
    await waitFor(find.text('导入预览'));
    await tap('完整恢复…');
    await animate();
    expect(retired, isEmpty);
    await tap('确认覆盖');
    await waitFor(find.text('已恢复 2 组'));
    expect(retired, [
      ['local-only', 'later'],
    ]);
    final rows = await t.runAsync(log.read);
    expect(rows!.map((s) => (s.kg, s.note)), [(65, 'memo'), (55, '')]);
    await t.pageBack();
    await animate();
    expect(find.text('女性形象'), findsOneWidget);
    await t.pageBack();
    await animate();
    await waitFor(find.byTooltip('个人中心'));
    expect(
      Theme.of(t.element(find.byType(NavigationBar))).brightness,
      Brightness.dark,
    );
    expect(t.takeException(), isNull);
  });
}
