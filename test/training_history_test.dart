import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/brand_theme.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/floor_theme.dart';
import 'package:forty_five_lb/muscle_map.dart';
import 'package:forty_five_lb/progress_view.dart';
import 'package:forty_five_lb/training_calendar.dart';
import 'package:forty_five_lb/training_history.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_overview.dart';
import 'package:forty_five_lb/week_view.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:forty_five_lb/workout_summary.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final now = DateTime(2025, 1, 3, 12);
  TrainingSet row(
    int year,
    int month,
    int day,
    int hour,
    double kg,
    String id,
  ) => TrainingSet(
    '高位下拉',
    kg,
    8,
    DateTime(year, month, day, hour).toUtc(),
    workout: id,
    finished: DateTime(year, month, day, hour, 30),
  );
  final rows = [
    row(2025, 1, 3, 13, 999, 'future'),
    row(2025, 1, 3, 10, 40, 'b'),
    row(2025, 1, 3, 9, 35, 'b'),
    row(2025, 1, 3, 7, 30, 'a'),
    row(2024, 12, 21, 10, 15, 'c'),
    row(2024, 11, 18, 10, 12, 'd'),
    row(2024, 10, 7, 9, 10, 'e'),
    row(2024, 7, 4, 9, 9, 'f'),
    row(2024, 2, 29, 9, 8, 'g'),
    row(2023, 1, 1, 8, 80, 'h'),
  ];
  Future<void> mount(
    WidgetTester t, {
    bool progress = false,
    double scale = 1,
    List<TrainingSet>? records,
  }) async {
    await t.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final list = records ?? rows;
    final data = TrainingOverview(list, now);
    await t.pumpWidget(
      MaterialApp(
        theme: buildBrandTheme(),
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(320, 700),
            textScaler: TextScaler.linear(scale),
          ),
          child: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (progress)
                  ProgressView(
                    data: data,
                    rows: list,
                    figure: DemoFigure.male,
                    options: const GymOptions(),
                    onTrain: (_) => fail('误入训练'),
                  )
                else
                  WeekView(
                    data: data,
                    rows: list,
                    figure: DemoFigure.female,
                    options: const GymOptions(),
                    onTrainMuscle: (_) => fail('误触肌群'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> swipe(WidgetTester t, double dx) async {
    await t.dragFrom(const Offset(160, 190), Offset(dx, 0));
    await t.pumpAndSettle();
  }

  test('本地日期处理跨年、闰日、月末和超过一年记录', () {
    expect(weekEnd(now, 1), DateTime(2024, 12, 29));
    expect(weeksBefore(now, DateTime(2024, 12, 21)), 2);
    expect(
      ProgressRange.month.start(DateTime(2024, 3, 31)),
      DateTime(2024, 3, 1),
    );
    expect(
      ProgressRange.year.start(DateTime(2024, 2, 29)),
      DateTime(2023, 3, 1),
    );
    expect(
      ProgressRange.month.start(DateTime(2024, 3, 28)),
      DateTime(2024, 2, 29),
    );
    expect(ProgressRange.values.map((r) => r.select(rows, now).length), [
      5,
      4,
      6,
      7,
      8,
      9,
    ]);
    final history = exerciseHistory(
      ProgressRange.all.select(rows, now),
    )['高位下拉']!;
    expect(history.length, 8);
    expect(history.last.sets.last.kg, 40);
    expect(history.first.sets.first.kg, 80);
  });

  test('历史场次可读取持久化备注，空备注不产生展示内容', () {
    final records = [
      row(2025, 1, 3, 10, 40, 'b'),
      TrainingSet(
        '高位下拉',
        45,
        8,
        DateTime(2025, 1, 3, 10, 30),
        workout: 'b',
        finished: DateTime(2025, 1, 3, 11),
        note: '握距更窄，动作更稳',
      ),
      TrainingSet('高位下拉', 30, 8, DateTime(2025, 1, 3, 7), workout: 'a'),
    ];
    final visits = exerciseHistory(records)['高位下拉']!;
    expect(visits.firstWhere((visit) => visit.id == 'b').note, '握距更窄，动作更稳');
    expect(visits.firstWhere((visit) => visit.id == 'a').note, isNull);
  });

  testWidgets('训练日详情按场次展示备注，没有备注的场次不占位', (t) async {
    await mount(t, records: [rows[1].noted('最后一组稍慢'), rows[2], rows[3]]);
    await tap(t, find.bySemanticsLabel(RegExp('2025 年 1 月 3 日')));
    expect(find.textContaining('第 2 场'), findsNothing);
    await tap(t, find.text('关闭'));
    await tap(t, find.text('查看月历'));
    await tap(t, find.textContaining('3 组 ·'));
    expect(find.textContaining('训练备注'), findsOneWidget);
    final note = find.text('训练备注：最后一组稍慢');
    expect(
      t.getTopLeft(note).dy,
      greaterThan(t.getTopLeft(find.textContaining('第 2 场')).dy),
    );
    expect(
      t.getTopLeft(note).dy,
      lessThan(t.getTopLeft(find.textContaining('第 1 场')).dy),
    );
  });

  for (final brightness in Brightness.values) {
    testWidgets('历史训练备注窄屏大字只读且完整显示 $brightness', (t) async {
      await t.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => t.binding.setSurfaceSize(null));
      const note = '保持握距，最后一组控制下放速度。\n下次训练继续保持，注意动作节奏。';
      final records = [rows[1].noted(note)];
      await t.pumpWidget(
        MaterialApp(
          theme: FloorTheme.theme(brightness),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.4),
              disableAnimations: true,
            ),
            child: WorkoutSummary(
              visits: Workout.group(records),
              rows: records,
              figure: DemoFigure.male,
              options: const GymOptions(),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final legacy = find.text('训练备注：$note');
      await t.ensureVisible(legacy);
      await t.pumpAndSettle();
      expect(legacy, findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('保存备注'), findsNothing);
      expect(find.text('分享训练卡'), findsOneWidget);
      expect(records.single.note, note);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('切周跟手、不可向未来、空周可继续、场次和肌群同步', (t) async {
    await mount(t);
    expect(find.text('12/30   –   1/5'), findsOneWidget);
    expect(find.bySemanticsLabel('3 组 · 1 个训练日'), findsOneWidget);
    await swipe(t, -140);
    expect(find.text('12/30   –   1/5'), findsOneWidget);
    final drag = await t.startGesture(const Offset(60, 180));
    await drag.moveBy(const Offset(30, 0));
    await drag.moveBy(const Offset(95, 0));
    await t.pump();
    expect(find.text('12/23   –   12/29'), findsOneWidget);
    expect(t.getTopLeft(find.text('12/30   –   1/5')).dx, greaterThan(90));
    await drag.up();
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('0 组 · 0 个训练日'), findsOneWidget);
    await swipe(t, 140);
    expect(t.widget<BodyMap>(find.byType(BodyMap)).counts[Muscle.back], 1);
    await tap(t, find.text('21'));
    expect(find.text('高位下拉'), findsOneWidget);
    await tap(t, find.text('关闭'));
    await swipe(t, 140);
    expect(find.bySemanticsLabel('0 组 · 0 个训练日'), findsOneWidget);
    await swipe(t, 140);
    expect(find.text('12/2   –   12/8'), findsOneWidget);
    await swipe(t, -140);
    expect(find.text('12/9   –   12/15'), findsOneWidget);
    await tap(t, find.text('12/9   –   12/15'));
    expect(find.text('12/30   –   1/5'), findsOneWidget);
    await tap(t, find.bySemanticsLabel(RegExp('2025 年 1 月 3 日')));
    expect(find.text('高位下拉'), findsNWidgets(2));
    await tap(t, find.text('高位下拉').first);
    await tap(t, find.text('高位下拉').last);
    expect(find.textContaining('第 2 场'), findsNothing);
    for (final kg in [30, 35, 40]) {
      expect(find.text('$kg kg', findRichText: true), findsOneWidget);
    }
    expect(find.textContaining('999'), findsNothing);
  });

  testWidgets('训练月历跨年到闰日、回看后定位到该周，窄屏大字可用', (t) async {
    await mount(t, scale: 1.8);
    await tap(t, find.text('2025 年 1 月'));
    expect(find.byType(TrainingCalendar), findsOneWidget);
    expect(
      t
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.chevron_right),
          )
          .onPressed,
      isNull,
    );
    await tap(t, find.byTooltip('上个月'));
    expect(find.text('2024 年 12 月'), findsOneWidget);
    await tap(t, find.byTooltip('下个月'));
    for (var i = 0; i < 11; i++) {
      await tap(t, find.byTooltip('上个月'));
    }
    await tap(t, find.bySemanticsLabel('2024 年 2 月 29 日，训练日'));
    await tap(t, find.text('1 组'));
    await tap(t, find.text('高位下拉'));
    expect(find.text('8 kg × 8 次'), findsOneWidget);
    await tap(t, find.byType(CloseButton));
    await tap(t, find.textContaining('查看这周'));
    expect(find.bySemanticsLabel('1 组 · 1 个训练日'), findsOneWidget);
    await tap(t, find.text('2/26   –   3/3'));
    await t.dragFrom(const Offset(160, 420), const Offset(14, -220));
    await t.pumpAndSettle();
    expect(find.text('12/30   –   1/5'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('进展筛选更新次数、趋势和展开列表，兼容大字', (t) async {
    await mount(t, progress: true, scale: 1.6);
    await tap(t, find.text('高位下拉'));
    expect(find.textContaining('4 次训练'), findsOneWidget);
    for (final (range, count) in [
      ('近 1 个月', 3),
      ('近 3 个月', 5),
      ('近半年', 6),
      ('近 1 年', 7),
      ('全部', 8),
    ]) {
      await tap(t, find.byTooltip('选择统计范围'));
      await tap(t, find.text(range).last);
      expect(find.textContaining('$count 次训练'), findsOneWidget);
      expect(find.text(range == '全部' ? '1 回调' : '1 上升'), findsOneWidget);
    }
    expect(find.text('80 kg'), findsOneWidget);
    expect(find.text('999 kg'), findsNothing);
    expect(find.text('35 kg'), findsNothing);
    expect(t.takeException(), isNull);
  });
  testWidgets('空记录仍可切周和查看未训练日期', (t) async {
    await mount(t, records: []);
    await swipe(t, 140);
    await tap(t, find.text('23'));
    expect(find.text('当天没有训练记录'), findsOneWidget);
  });

  testWidgets('同一场跨周只计窗口内的组', (t) async {
    final records = [
      row(2024, 12, 29, 23, 10, 'night'),
      row(2024, 12, 30, 1, 20, 'night'),
    ];
    await mount(t, records: records);
    expect(find.bySemanticsLabel('1 组 · 1 个训练日'), findsOneWidget);
    await swipe(t, 140);
    await tap(t, find.text('29'));
    await tap(t, find.text('高位下拉'));
    expect(find.text('10 kg', findRichText: true), findsOneWidget);
    expect(find.text('20 kg', findRichText: true), findsNothing);
  });

  testWidgets('八周无记录时可切换全部，趋势芯片跟随范围', (t) async {
    await mount(t, progress: true, records: [rows.last, rows[7]]);
    expect(find.text('所选时段没有训练记录'), findsOneWidget);
    await tap(t, find.byTooltip('选择统计范围'));
    await tap(t, find.text('全部').last);
    await tap(t, find.text('1 回调'));
    expect(find.text('高位下拉'), findsOneWidget);
    await tap(t, find.byTooltip('选择统计范围'));
    await tap(t, find.text('近 1 年').last);
    expect(find.text('所选时段没有回调的动作'), findsOneWidget);
    await tap(t, find.text('查看全部 1 个动作'));
    expect(find.text('首次'), findsOneWidget);
  });
}
