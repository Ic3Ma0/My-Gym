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
    GymOptions progressOptions = const GymOptions(),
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
                    options: progressOptions,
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

  Future<void> selectRange(WidgetTester t, String label) async {
    await tap(t, find.byTooltip('选择统计范围'));
    final item = find.widgetWithText(PopupMenuItem<ProgressRange>, label);
    await t.ensureVisible(item);
    await t.pumpAndSettle();
    expect(item.hitTestable(), findsOneWidget);
    await t.tap(item.hitTestable());
    await t.pumpAndSettle();
    expect(find.text(label), findsOneWidget);
  }

  testWidgets('进展筛选更新次数、趋势和场次详情，兼容大字', (t) async {
    await mount(t, progress: true, scale: 1.6);
    final dates = find.bySemanticsLabel('2024 · 11/9 – 2025/1/3');
    expect(dates, findsOneWidget);
    expect(t.getRect(dates).right, lessThanOrEqualTo(300));
    final colors = Theme.of(t.element(dates)).colorScheme;
    for (final label in ['2024', '11/9', '– 2025/1/3']) {
      final text = find.descendant(of: dates, matching: find.text(label));
      final style = t.widget<Text>(text).style!;
      expect(style.fontFamily, brandFont);
      expect(style.fontSize, 16);
      expect(style.fontWeight, FontWeight.w600);
      expect(style.color, colors.onSurface);
      expect(t.getRect(text).right, lessThanOrEqualTo(300));
      expect(t.getRect(text).height, closeTo(16 * 1.25 * 1.6, 1));
    }
    final dot = find.descendant(of: dates, matching: find.byType(DecoratedBox));
    final decoration = t.widget<DecoratedBox>(dot).decoration as BoxDecoration;
    expect(decoration.shape, BoxShape.circle);
    expect(decoration.color, colors.tertiary);
    expect(t.getSize(dot), const Size.square(4));
    for (final (range, count, change) in [
      ('近 8 周', 4, '+233%'),
      ('近 1 个月', 3, '+167%'),
      ('近 3 个月', 5, '+300%'),
      ('近半年', 6, '+344%'),
      ('近 1 年', 7, '+400%'),
      ('全部', 8, '-50%'),
    ]) {
      if (count != 4) await selectRange(t, range);
      expect(find.text(change), findsOneWidget);
      await tap(t, find.text('高位下拉'));
      expect(find.textContaining('$count 次训练'), findsOneWidget);
      if (count == 8) {
        expect(find.text('80 kg'), findsOneWidget);
        expect(find.textContaining('999 kg'), findsNothing);
        expect(find.text('35 kg'), findsNothing);
        expect(find.text('第 1 组 · 35 kg × 8 次'), findsOneWidget);
      }
      await tap(t, find.byTooltip('返回'));
      expect(find.text(range), findsOneWidget);
    }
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

  testWidgets('八周无记录时可切换全部，进步开关跟随范围', (t) async {
    await mount(t, progress: true, records: [rows.last, rows[7]]);
    expect(find.text('所选时段没有训练记录'), findsOneWidget);
    await selectRange(t, '全部');
    expect(find.text('-89%'), findsOneWidget);
    await tap(t, find.text('只看进步'));
    expect(find.text('暂无进步记录'), findsOneWidget);
    await selectRange(t, '近 1 年');
    expect(find.text('暂无进步记录'), findsOneWidget);
    await tap(t, find.text('查看所有变化'));
    expect(find.text('仅 1 场'), findsOneWidget);
  });
  TrainingSet visit(
    String name,
    int ago,
    double kg,
    int reps, [
    int minute = 0,
  ]) {
    final day = DateTime(now.year, now.month, now.day - ago, 9, minute);
    return TrainingSet(
      name,
      kg,
      reps,
      day,
      workout: 'visit-$ago',
      finished: day.add(const Duration(hours: 1)),
    );
  }

  Future<void> hit(WidgetTester t, Finder control) async {
    await t.ensureVisible(control);
    await t.pumpAndSettle();
    expect(control.hitTestable(), findsOneWidget);
    await t.tap(control.hitTestable());
    await t.pumpAndSettle();
  }

  testWidgets('单场详情按区分隔，切换指标和返回保留逐组记录', (t) async {
    await mount(
      t,
      progress: true,
      scale: 1.6,
      records: [for (var i = 0; i < 3; i++) visit('蝴蝶机夹胸', 1, 5, 8, i)],
    );
    await hit(t, find.text('蝴蝶机夹胸'));
    final sheet = find.byType(BottomSheet);
    final lines = find.descendant(of: sheet, matching: find.byType(Divider));
    expect(lines, findsNWidgets(3));
    for (final (i, above, below) in [
      (0, '1 次训练', '重量'),
      (1, '记录这个动作', '逐组记录'),
      (2, '第 3 组', '全部场次'),
    ]) {
      final y = t.getCenter(lines.at(i)).dy;
      expect(y, greaterThan(t.getBottomLeft(find.textContaining(above)).dy));
      expect(y, lessThan(t.getTopLeft(find.textContaining(below)).dy));
    }
    await hit(t, find.text('次数'));
    expect(find.text('仅 1 场 · 24 次'), findsOneWidget);
    expect(find.text('第 3 组 · 5 kg × 8 次'), findsOneWidget);
    await hit(t, find.byTooltip('返回'));
    expect(sheet, findsNothing);
    expect(find.text('近 8 周'), findsOneWidget);
  });

  testWidgets('进展横滑和详情返回保留位置，清除无匹配部位后全部完整可见且可点击', (t) async {
    const bench = '平板杠铃卧推';
    await mount(
      t,
      progress: true,
      records: [visit(bench, 1, 60, 8), visit('高位下拉', 1, 50, 8)],
    );
    final all = find.bySemanticsLabel('全部');
    final start = t.getRect(all);
    final core = find.bySemanticsLabel('核心');
    Future<void> click(Finder target) async {
      expect(target.hitTestable(), findsOneWidget);
      await t.tap(target.hitTestable());
      await t.pumpAndSettle();
    }

    await t.drag(find.bySemanticsLabel('腿部'), const Offset(-230, 0));
    await t.pumpAndSettle();
    final scrolled = t.getRect(core);
    expect(all.hitTestable(), findsNothing);
    await click(find.text(bench));
    await click(find.byTooltip('返回'));
    expect(t.getRect(core), scrolled);
    await click(core);
    expect(t.getRect(core), scrolled);
    expect(find.text('暂无训练记录'), findsOneWidget);
    await click(find.text('查看全部动作'));
    expect(find.text(bench), findsOneWidget);
    expect(find.text('高位下拉'), findsOneWidget);
    expect(t.getRect(all), start);
    expect(
      t.getSemantics(all),
      isSemantics(isSelected: true, hasTapAction: true),
    );
    final tile = find.descendant(of: all, matching: find.byType(Container));
    final decoration = t.widget<Container>(tile).decoration! as BoxDecoration;
    expect(decoration.color, const Color(0xff362e20));
    expect(decoration.border?.top.color, const Color(0xffcca040));
    await click(find.bySemanticsLabel('胸部'));
    expect(find.text('高位下拉'), findsNothing);
    await click(all);
    expect(find.text('高位下拉'), findsOneWidget);
  });

  testWidgets('进展无数据保留范围与部位入口，没有样例和说明占位', (t) async {
    await mount(t, progress: true, records: []);
    expect(find.textContaining('记下第一组后'), findsOneWidget);
    expect(find.textContaining('先看重量'), findsNothing);
    expect(find.textContaining('模拟数据'), findsNothing);
    expect(find.byTooltip('选择统计范围').hitTestable(), findsOneWidget);
    for (final label in [
      '全部',
      '胸部',
      '背部',
      '腿部',
      '肩部',
      '二头肌',
      '三头肌',
      '臀部',
      '核心',
    ]) {
      await hit(t, find.bySemanticsLabel(label));
    }
  });

  testWidgets('进展区分加重、零基数、持平、组数不同、减次与旧动作', (t) async {
    await mount(
      t,
      progress: true,
      records: [
        visit('卧推', 5, 0, 10),
        visit('卧推', 1, 10, 8),
        visit('高位下拉', 5, 50, 8),
        visit('高位下拉', 1, 50, 8),
        visit('杠铃深蹲', 5, 50, 8),
        visit('杠铃深蹲', 1, 50, 8),
        visit('杠铃深蹲', 1, 50, 8, 1),
        visit('平板哑铃卧推', 5, 20, 10),
        visit('平板哑铃卧推', 1, 20, 8),
        visit('历史自创动作', 5, 20, 8),
        visit('历史自创动作', 1, 25, 8),
      ],
    );
    for (final label in [
      '+10 kg',
      '持平',
      '重量持平',
      '-2 次',
      '未分类',
      '+25%',
      '历史自创动作',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    await hit(t, find.byType(Switch));
    expect(find.text('+10 kg'), findsOneWidget);
    expect(find.text('+25%'), findsOneWidget);
    for (final label in ['高位下拉', '杠铃深蹲', '平板哑铃卧推']) {
      expect(find.text(label), findsNothing);
    }
    await hit(t, find.bySemanticsLabel('腿部'));
    expect(find.text('暂无进步记录'), findsOneWidget);
    await hit(t, find.text('查看所有变化'));
    expect(find.text('杠铃深蹲'), findsOneWidget);
    await hit(t, find.bySemanticsLabel('肩部'));
    expect(find.text('暂无训练记录'), findsOneWidget);
    await hit(t, find.text('查看全部动作'));
    expect(find.text('历史自创动作'), findsOneWidget);
  });

  testWidgets('折叠及部位、范围、进步联动，末组同重量仅比较该重量总次数，详情返回保留选择', (t) async {
    const bench = '平板杠铃卧推';
    await mount(
      t,
      progress: true,
      records: [
        visit(bench, 45, 70, 8),
        visit(bench, 20, 20, 20),
        visit(bench, 20, 60, 5, 1),
        visit(bench, 20, 60, 6, 2),
        visit(bench, 10, 85, 6),
        visit(bench, 1, 60, 9),
        visit(bench, 1, 60, 8, 1),
        visit('高位下拉', 10, 20, 10),
        visit('高位下拉', 1, 30, 8),
        visit('上斜杠铃卧推', 1, 30, 8),
      ],
    );
    expect(find.text('-14%'), findsOneWidget);
    await hit(t, find.text('胸'));
    expect(find.text(bench), findsNothing);
    expect(find.text('高位下拉'), findsOneWidget);
    await hit(t, find.bySemanticsLabel('胸部'));
    expect(find.text(bench), findsOneWidget);
    expect(find.text('高位下拉'), findsNothing);
    await hit(t, find.text('只看进步'));
    expect(find.text('暂无进步记录'), findsOneWidget);
    await selectRange(t, '近 1 个月');
    expect(find.text('60 kg × 17 次'), findsOneWidget);
    expect(find.text('+6 次'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    await hit(t, find.text(bench));
    expect(find.text('11 次 → 17 次'), findsOneWidget);
    await hit(t, find.byKey(const ValueKey('progress-visit-chart')));
    expect(find.text('第 1 组 · 85 kg × 6 次'), findsOneWidget);
    await hit(t, find.text('重量'));
    expect(find.text('60 kg → 60 kg'), findsOneWidget);
    await hit(t, find.text('预估 1RM'));
    expect(find.text('≈ 72 kg → ≈ 78 kg'), findsOneWidget);
    await hit(t, find.text('2024/12/14 · 09:02'));
    expect(find.text('第 1 组 · 20 kg × 20 次'), findsOneWidget);
    await hit(t, find.byTooltip('返回'));
    expect(find.text('近 1 个月'), findsOneWidget);
    expect(find.text('+6 次'), findsOneWidget);
    expect(find.text('高位下拉'), findsNothing);
    expect(find.text('上斜杠铃卧推'), findsNothing);
    expect(t.widget<Switch>(find.byType(Switch)).value, isTrue);
  });

  testWidgets('自定义器械按主练部位归组，零基数和当前值沿用磅制', (t) async {
    await mount(
      t,
      progress: true,
      progressOptions: const GymOptions(
        pounds: true,
        custom: {'自定义臀推': CustomMachine('臀部', 10, '')},
      ),
      records: [visit('自定义臀推', 10, 0, 8), visit('自定义臀推', 1, 10, 8)],
    );
    await hit(t, find.bySemanticsLabel('臀部'));
    expect(find.text('自定义臀推'), findsOneWidget);
    expect(find.text('22 lb'), findsOneWidget);
    expect(find.text('+22 lb'), findsOneWidget);
  });
}
