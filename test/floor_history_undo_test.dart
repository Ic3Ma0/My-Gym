import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_progress_bar.dart';
import 'package:forty_five_lb/floor_swipe_row.dart';
import 'package:forty_five_lb/navigation_home.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/week/history_undo.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';

class _Log extends MemoryLog {
  bool fail = false;
  @override
  Future<void> save(List<TrainingSet> sets) async {
    if (fail) throw StateError('disk');
    await super.save(sets);
  }
}

void main() {
  const name = '平板杠铃卧推';
  final now = DateTime(2026, 12, 26, 20);
  final original = [
    for (final h in [18, 12, 8])
      for (final i in [3, 2, 1])
        TrainingSet(
          name,
          20,
          h == 12 && i == 2 ? 10 : 8,
          DateTime(2026, 12, 26, h, i),
          workout: DateTime(2026, 12, 26, h).toIso8601String(),
          finished: i == 3 ? DateTime(2026, 12, 26, h, 6) : null,
          note: i == 3 ? '场次$h' : '',
          exerciseRank: 0,
          targetSets: 3,
        ),
  ];
  final lines = find.byType(FloorSwipeRow);
  final undo = find.text('撤销');
  VoidCallback callback(WidgetTester t) =>
      t.widget<TextButton>(find.widgetWithText(TextButton, '撤销')).onPressed!;
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> swipe(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.drag(f, const Offset(-160, 0));
    await t.pumpAndSettle();
  }

  Future<void> launch(
    WidgetTester t,
    MemoryLog log, {
    bool small = false,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = small ? const Size(320, 568) : const Size(410, 890);
    addTearDown(t.view.reset);
    if (small) {
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    }
    await t.pumpWidget(
      MaterialApp(
        theme: GymDesign.theme(),
        home: NavigationHome(
          figure: DemoFigure.male,
          onSaveFigure: (_) async {},
          currentTime: () => now,
          log: log,
          gymStore: MemoryGym(),
        ),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.text('Floor'));
    await tap(t, find.byType(FloorProgressBar));
  }

  void exact(MemoryLog log, List<TrainingSet> expected) {
    expect(log.rows.map((r) => r.toJson()), expected.map((r) => r.toJson()));
  }

  testWidgets('三场同名左滑首组，连续移除午场，逆序撤销保留全部字段且不重复写入', (t) async {
    final log = MemoryLog()..rows = [...original];
    await launch(t, log);
    await swipe(t, lines.first);
    expect(find.text('1,320 kg', findRichText: true), findsOneWidget);
    expect(find.text('08:00 场次'), findsOneWidget);
    final stale = callback(t);
    final noon = find.textContaining('12:00 ·');
    final header = find.ancestor(
      of: noon,
      matching: find.byType(FloorSwipeHeader),
    );
    await t.dragFrom(
      t.getCenter(header) + const Offset(100, 0),
      const Offset(-160, 0),
    );
    await t.pumpAndSettle();
    expect(find.text('12:00 场次'), findsOneWidget);
    stale();
    await t.pumpAndSettle();
    exact(log, [...original.take(3), ...original.skip(6).take(2)]);
    await tap(t, undo);
    final restore = callback(t);
    final position = t.getCenter(undo);
    restore();
    restore();
    await t.pumpAndSettle();
    expect(t.getRect(find.byType(HistoryUndoSlot)).contains(position), isTrue);
    await t.tapAt(position);
    await t.pumpAndSettle();
    exact(log, original);
    expect(find.text('1,480 kg', findRichText: true), findsOneWidget);
    expect(undo, findsNothing);
  });
  testWidgets('末组删除落盘失败不展示，撤销失败可重试，小屏大字保留结束和备注', (t) async {
    final log = _Log()
      ..rows = [original.first]
      ..fail = true;
    await launch(t, log, small: true);
    await swipe(t, lines.first);
    expect(undo, findsNothing);
    exact(log, [original.first]);
    log.fail = false;
    await swipe(t, lines.first);
    expect(log.rows, isEmpty);
    log.fail = true;
    await tap(t, undo);
    expect(undo, findsOneWidget);
    expect(log.rows, isEmpty);
    log.fail = false;
    await tap(t, undo);
    exact(log, [original.first]);
    expect(lines, findsOneWidget);
  });
  testWidgets('Floor 删整动作后切换 Week 当天恢复，过期页面回调不能重放', (t) async {
    final log = MemoryLog()..rows = original.take(3).toList();
    await launch(t, log);
    await swipe(t, find.text(name).last);
    expect(log.rows, isEmpty);
    final stale = callback(t);
    await tap(t, find.byTooltip('关闭'));
    await tap(t, find.text('Week'));
    await tap(t, find.text('26'));
    expect(undo, findsOneWidget);
    stale();
    await t.pumpAndSettle();
    expect(log.rows, isEmpty);
    await tap(t, undo);
    exact(log, original.take(3).toList());
    await tap(t, find.text('关闭'));
    expect(find.text('480'), findsOneWidget);
    await tap(t, find.text('Floor'));
    expect(find.text('已练 3 组 · 1 个动作'), findsOneWidget);
  });
  for (final week in [false, true]) {
    testWidgets('到期原位置暂时留空，其余控件立即可用，随后正常操作 week=$week', (t) async {
      final log = MemoryLog()..rows = [...original];
      await launch(t, log);
      Finder line = lines.first;
      if (week) {
        await tap(t, find.byTooltip('关闭'));
        await tap(t, find.text('Week'));
        await tap(t, find.text('26'));
        await tap(t, find.text(name).last);
        line = find.text('20 kg', findRichText: true).last;
      }
      await t.drag(line, const Offset(-160, 0));
      await t.pump();
      await t.pump(const Duration(milliseconds: 4999));
      final target = t.getCenter(undo);
      final stale = callback(t);
      final slot = find.byType(HistoryUndoSlot);
      final area = t.getRect(slot);
      await t.pump(const Duration(milliseconds: 1));
      expect(undo, findsNothing);
      expect(t.getRect(slot), area);
      stale();
      await t.tapAt(target);
      await t.pump();
      expect(log.rows, hasLength(8));
      expect(log.rows.fold<double>(0, (a, r) => a + r.kg * r.reps), 1320);
      await t.tap(find.byTooltip('增加次数').first);
      await t.pump();
      expect(log.rows.fold<double>(0, (a, r) => a + r.kg * r.reps), 1340);
      await t.pump(const Duration(milliseconds: 600));
      expect(t.getSize(slot).height, 0);
      await tap(t, find.byTooltip('增加次数').last);
      expect(log.rows.fold<double>(0, (a, r) => a + r.kg * r.reps), 1360);
    });
  }
}
