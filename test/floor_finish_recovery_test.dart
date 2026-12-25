import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_progress_bar.dart';
import 'package:forty_five_lb/navigation_home.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/workout_summary.dart';
import 'package:forty_five_lb/workout_navigation.dart';

import 'memory_training_stores.dart';

class _Log extends MemoryLog {
  int writes = 0, failures = 0;
  Completer<List<TrainingSet>>? pending;
  Completer<List<TrainingSet>> delayNextRead() =>
      pending = Completer<List<TrainingSet>>();
  bool unavailable = false;
  bool interrupted = false, blocked = false;
  @override
  Future<List<TrainingSet>> read() async {
    final delay = pending;
    pending = null;
    if (delay != null) return delay.future;
    if (unavailable) throw StateError('offline');
    if (writes > 0 && failures != 0) {
      failures--;
      throw StateError('read');
    }
    return super.read();
  }

  @override
  Future<List<TrainingSet>> saveCorrection(
    List<TrainingSet> original,
    List<TrainingSet> next,
  ) async {
    if (blocked) throw StateError('write');
    final saved = await super.saveCorrection(original, next);
    writes++;
    if (interrupted) throw StateError('ack');
    return saved;
  }
}

void main() {
  const bench = '平板杠铃卧推', other = '上斜哑铃卧推';
  final now = DateTime(2026, 12, 24, 15);
  final bar = find.byType(FloorProgressBar);
  final finish = find.text('结束训练');
  final confirm = find.text('确认结束');
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<_Log> launch(WidgetTester t, {bool dark = false}) async {
    await t.binding.setSurfaceSize(
      dark ? const Size(320, 568) : const Size(393, 852),
    );
    addTearDown(() => t.binding.setSurfaceSize(null));
    final old = now.subtract(const Duration(hours: 1));
    final log = _Log()
      ..rows = [
        TrainingSet(bench, 65, 8, now, workout: 'live'),
        TrainingSet(other, 20, 10, old, workout: 'old', finished: old),
      ];
    await log.todayPlan.save(now, {other, bench}, order: [other, bench]);
    const safe = EdgeInsets.only(top: 24, bottom: 34);
    await t.pumpWidget(
      MaterialApp(
        theme: GymDesign.theme(dark ? Brightness.dark : Brightness.light),
        builder: (ctx, child) => MediaQuery(
          data: MediaQuery.of(ctx).copyWith(
            padding: safe,
            viewPadding: safe,
            disableAnimations: dark,
            textScaler: TextScaler.linear(dark ? 1.6 : 1),
          ),
          child: child!,
        ),
        home: NavigationHome(
          figure: DemoFigure.male,
          onSaveFigure: (_) async {},
          log: log,
          gymStore: MemoryGym(),
          currentTime: () => now,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('继续训练'));
    await t.pumpAndSettle();
    await tap(t, find.text('继续训练'));
    await t.ensureVisible(find.byTooltip('增加重量'));
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('增加重量'));
    return log;
  }

  Future<void> checkBlocked(WidgetTester t, Offset left, Offset right) async {
    await t.pump(const Duration(milliseconds: 500));
    await t.tapAt(left);
    await t.pump();
    await t.tapAt(right);
    await t.pump();
    expect(find.byType(FloorEditor), findsNothing);
  }

  for (final interrupted in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets('列表关闭后慢刷新拦截整条 回执异常=$interrupted 深色=$dark', (t) async {
        final log = await launch(t, dark: dark);
        await tap(t, find.text('Floor'));
        final left = t.getCenter(find.byIcon(Icons.monitor_heart_outlined));
        final right = t.getCenter(
          find.descendant(of: bar, matching: find.byIcon(Icons.chevron_right)),
        );
        await tap(t, bar);
        if (interrupted) {
          log.interrupted = true;
          await tap(t, finish);
          expect(find.textContaining('未能结束'), findsOneWidget);
        } else {
          log.rows = [log.rows.first.finish(now), log.rows.last];
        }
        final read = log.delayNextRead();
        if (interrupted) {
          await tap(t, find.byTooltip('关闭'));
        } else {
          await t.binding.handlePopRoute();
          await t.pumpAndSettle();
        }
        expect(bar.hitTestable(), findsNothing);
        await checkBlocked(t, left, right);
        read.complete(log.rows);
        await t.pumpAndSettle();
        expect(confirm, findsNothing);
        expect(finish, findsNothing);
        expect(log.writes, interrupted ? 1 : 0);
        await tap(t, bar);
        expect(find.byTooltip('训练$other'), findsOneWidget);
        expect(finish, findsNothing);
      });
    }
  }

  testWidgets('列表取消后延时读取失败，重试恢复汇总与原草稿', (t) async {
    final log = await launch(t);
    await tap(t, find.text('Floor'));
    final home = t.state<NavigationHomeState>(find.byType(NavigationHome));
    final left = t.getCenter(find.byIcon(Icons.monitor_heart_outlined));
    final right = t.getCenter(
      find.descendant(of: bar, matching: find.byIcon(Icons.chevron_right)),
    );
    await tap(t, bar);
    final read = log.delayNextRead();
    await tap(t, find.byTooltip('关闭'));
    await checkBlocked(t, left, right);
    read.completeError(StateError('offline'));
    await t.pumpAndSettle();
    expect(bar, findsNothing);
    final retry = log.delayNextRead();
    await t.tap(find.text('训练记录读取失败，点此重试'));
    await t.pump();
    await checkBlocked(t, left, right);
    retry.complete(log.rows);
    await t.pumpAndSettle();
    await tap(t, bar);
    expect(find.byTooltip('训练$other'), findsOneWidget);
    await tap(t, find.byTooltip('关闭'));
    await tap(t, bar);
    expect(finish, findsOneWidget);
    await tap(t, find.byTooltip('关闭'));
    expect(home.draft?.kg, 70);
    expect((await log.todayPlan.layout(now)).order, [other, bench]);
    expect(log.writes, 0);
  });

  testWidgets('刷新同步作废旧点击，较早请求晚到不恢复已结束场次', (t) async {
    final log = await launch(t);
    await tap(t, find.text('Floor'));
    final home = t.state<NavigationHomeState>(find.byType(NavigationHome));
    final previous = t.widget<FloorProgressBar>(bar);
    final oldRows = log.rows;
    final first = log.delayNextRead();
    home.reloadHistory();
    await previous.open();
    await t.pumpAndSettle();
    expect(find.byType(FloorEditor), findsNothing);
    final second = log.delayNextRead();
    home.reloadHistory();
    await t.pump();
    log.rows = [oldRows.first.finish(now), oldRows.last];
    second.complete(log.rows);
    await t.pumpAndSettle();
    expect(finish, findsNothing);
    first.complete(oldRows);
    await t.pumpAndSettle();
    expect(home.latest, same(log.rows));
    expect(finish, findsNothing);
    await tap(t, bar);
    expect(finish, findsNothing);
    expect(log.writes, 0);
  });

  for (final list in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets('结束后回读异常 list=$list 持续故障及深色大字=$dark', (t) async {
        final log = await launch(t, dark: dark);
        final home = t.state<NavigationHomeState>(find.byType(NavigationHome));
        if (list) {
          await tap(t, find.text('Floor'));
          expect(home.draft?.kg, 70);
          final button = find.descendant(
            of: bar,
            matching: find.byType(InkWell),
          );
          expect(button, findsOneWidget);
          final r = t.getRect(button);
          expect(
            r.bottom,
            lessThanOrEqualTo(t.getTopLeft(find.byType(WorkoutNavigation)).dy),
          );
          for (final point in [
            r.centerLeft + const Offset(2, 0),
            r.centerRight - const Offset(2, 0),
          ]) {
            expect(finish, findsNothing);
            await t.tapAt(point);
            await t.tapAt(point);
            await t.pumpAndSettle();
            expect(find.byType(FloorEditor), findsOneWidget);
            expect(find.byTooltip('训练$other'), findsOneWidget);
            expect(finish, findsOneWidget);
            expect(confirm, findsNothing);
            await t.binding.handlePopRoute();
            await t.pumpAndSettle();
            expect(home.draft?.kg, 70);
            expect((await log.todayPlan.layout(now)).order, [other, bench]);
            expect(log.writes, 0);
          }
          await t.drag(bar, const Offset(0, -85));
          await t.pumpAndSettle();
        } else {
          expect(finish, findsNothing);
          await tap(t, find.text('今日训练'));
        }
        expect(find.byTooltip('训练$other'), findsOneWidget);
        expect(finish.hitTestable(), findsOneWidget);
        log.failures = dark ? -1 : 1;
        await t.tap(finish);
        await t.tap(finish);
        await t.pumpAndSettle();
        expect(log.writes, 1);
        expect(log.rows.first.finished, now);
        expect(find.textContaining('未能结束'), findsNothing);
        expect(
          t
              .widget<WorkoutSummary>(find.byType(WorkoutSummary))
              .visits
              .single
              .id,
          'live',
        );
        await tap(t, find.text('完成'));
        expect(home.draft, isNull);
        expect(finish, findsNothing);
        if (dark) {
          final retry = find.text('训练记录读取失败，点此重试');
          await tap(t, retry);
          expect(finish, findsNothing);
          log.failures = 0;
          await tap(t, retry);
        }
        expect(find.text('已练 2 组 · 2 个动作'), findsOneWidget);
        await tap(t, bar);
        expect(finish, findsNothing);
        expect(find.byTooltip('训练$other'), findsOneWidget);
        expect(log.writes, 1);
      });
    }
  }
  testWidgets('汇总内结束未提交可重试，提交后未收到回执重试不再写入', (t) async {
    final log = await launch(t);
    await tap(t, find.text('今日训练'));
    final button = find.widgetWithText(FilledButton, '结束训练');
    log.blocked = true;
    await tap(t, button);
    expect(log.rows.first.finished, isNull);
    expect(find.textContaining('未能结束'), findsOneWidget);
    log.blocked = false;
    log.interrupted = true;
    await tap(t, button);
    expect(log.rows.first.finished, now);
    await tap(t, button);
    expect(find.byType(WorkoutSummary), findsOneWidget);
    expect(log.writes, 1);
  });
  testWidgets('汇总返回刷新已结束的场次', (t) async {
    final log = await launch(t);
    await tap(t, find.text('今日训练'));
    log.rows = [log.rows.first.finish(now), log.rows.last];
    await tap(t, find.byTooltip('关闭'));
    expect(finish, findsNothing);
    expect(bar, findsOneWidget);
    expect(confirm, findsNothing);
    expect(log.writes, 0);
  });
  testWidgets('关闭后持续读取失败时先恢复数据，不丢未提交草稿', (t) async {
    final log = await launch(t);
    await tap(t, find.text('今日训练'));
    log.unavailable = true;
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    final retry = find.text('读取记录失败，点此重试');
    await tap(t, retry);
    expect(finish, findsNothing);
    log.unavailable = false;
    await tap(t, retry);
    expect(
      find.bySemanticsLabel(RegExp('记下第 2 组 · 70 kg × 8 次')),
      findsOneWidget,
    );
    expect((await log.todayPlan.layout(now)).order, [other, bench]);
    expect(log.writes, 0);
  });
}
