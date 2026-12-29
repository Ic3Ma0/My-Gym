import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/exercise_catalog.dart';
import 'package:forty_five_lb/exercise_library.dart';
import 'package:forty_five_lb/exercise_variants.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/main.dart';
import 'package:forty_five_lb/quick_set_panel.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_figure_store.dart';
import 'memory_training_stores.dart';

void main() {
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  final yesterday = DateTime.now().subtract(const Duration(days: 1));
  TrainingSet set(String name, double kg, int reps, [int minutes = 0]) =>
      TrainingSet(
        name,
        kg,
        reps,
        yesterday.subtract(Duration(minutes: minutes)),
        exerciseId: catalogEntry(name)!.stableId,
        workout: 'prior',
        finished: yesterday,
      );

  Future<void> floor(WidgetTester t, MemoryLog log) async {
    await t.pumpWidget(
      TrainingApp(
        key: UniqueKey(),
        log: log,
        gymStore: MemoryGym()
          ..options = const GymOptions(floorSelection: {TrainingFocus.back}),
        figureStore: MemoryFigureStore(DemoFigure.male),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.text('Floor'));
  }

  Future<void> search(WidgetTester t, String text) async {
    await t.drag(find.byType(ListView).first, const Offset(0, 800));
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('搜索动作'));
    await t.enterText(find.byType(TextField), text);
    await t.pumpAndSettle();
  }

  QuickSetPanel panel(WidgetTester t) =>
      t.widget<QuickSetPanel>(find.byType(QuickSetPanel));

  testWidgets('副标题空间不足时整组重量和次数换到下一行', (t) async {
    const name = '宽握高位下拉';
    await t.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 148,
            child: exerciseDetail(
              catalogEntry(name)!,
              set(name, 35, 12),
              const GymOptions(),
              color: Colors.grey,
              title: '高位下拉',
            ),
          ),
        ),
      ),
    );
    expect(find.text('宽握高位下拉\n上次 35 kg × 12 次'), findsOneWidget);
  });

  testWidgets('Floor 点组名沿用最近记录，切换练法分开保存，重新进入仍可查找', (t) async {
    final log = MemoryLog()
      ..rows = [set('宽握高位下拉', 35, 12), set('高位下拉', 40, 10, 2)];
    await floor(t, log);
    expect(find.text('宽握高位下拉 · 上次 35 kg × 12 次'), findsOneWidget);
    await tap(t, find.text('高位下拉'));
    expect(panel(t).name, '宽握高位下拉');
    expect(panel(t).kg, 35);
    expect(panel(t).reps, 12);
    await t.pageBack();
    await t.pumpAndSettle();
    await search(t, '高位下拉');
    await tap(t, find.bySemanticsLabel('高位下拉，5 种练法'));
    final sheet = find.byType(BottomSheet);
    expect(
      find.descendant(of: sheet, matching: find.text('上次 40 kg × 10 次')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheet, matching: find.text('上次 35 kg × 12 次')),
      findsOneWidget,
    );
    await tap(t, find.descendant(of: sheet, matching: find.text('高位下拉')).last);
    expect(panel(t).name, '高位下拉');
    await tap(t, find.bySemanticsLabel('记下第 1 组 · 40 kg × 10 次'));
    expect(log.rows.map((r) => r.exercise), ['高位下拉', '宽握高位下拉', '高位下拉']);
    await floor(t, log);
    await tap(t, find.text('高位下拉'));
    expect(panel(t).name, '高位下拉');
    expect(panel(t).completed, 1);
    await t.pageBack();
    await t.pumpAndSettle();
    await search(t, '坐姿划船');
    await tap(t, find.text('坐姿绳索划船'));
    expect(panel(t).name, '坐姿绳索划船');
    expect(log.rows.length, 3);
  });

  testWidgets('自重只记次，负重和辅助分开输入，减少辅助即时反馈，保留旧组', (t) async {
    final log = MemoryLog()
      ..rows = [
        set('引体向上', 7.5, 8),
        set('辅助引体向上', 30, 12, 1),
        set('负重引体向上', 10, 6, 2),
      ];
    Future<void> open(String name) async {
      await t.pumpWidget(
        MaterialApp(
          home: TrainingPage(
            key: UniqueKey(),
            log: log,
            figure: DemoFigure.male,
            initialExercise: name,
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    await open('辅助引体向上');
    expect(find.textContaining('填写机器配重').hitTestable(), findsOneWidget);
    await open('引体向上');
    expect(find.byKey(const ValueKey('weight')), findsNothing);
    await tap(t, find.bySemanticsLabel('记下第 1 组 · 自重 × 8 次'));
    expect(log.rows.first.kg, 0);
    expect(log.rows[1].kg, 7.5);
    await open('负重引体向上');
    expect(find.text('额外负重 kg'), findsOneWidget);
    await tap(t, find.bySemanticsLabel('记下第 1 组 · 负重 10 kg × 6 次'));
    expect(log.rows.first.exerciseId, 'builtin.503');
    await open('辅助引体向上');
    expect(find.text('辅助重量 kg'), findsOneWidget);
    await tap(t, find.byTooltip('减少重量'));
    await tap(t, find.bySemanticsLabel('记下第 1 组 · 辅助 25 kg × 12 次'));
    expect(find.text('同样 12 次，少用 5 kg 辅助'), findsOneWidget);
    expect(log.rows.first.exercise, '辅助引体向上');
    expect(log.rows.first.kg, 25);
    expect(log.rows.first.reps, 12);
  });

  for (final name in ['负重引体向上', '辅助引体向上']) {
    testWidgets('$name 零重量不会误存，修正后可继续记组', (t) async {
      final log = MemoryLog();
      await t.pumpWidget(
        MaterialApp(
          home: TrainingPage(
            log: log,
            figure: DemoFigure.male,
            initialExercise: name,
          ),
        ),
      );
      await t.pumpAndSettle();
      final record = find.bySemanticsLabel(RegExp('记下第 1 组'));
      final label = name == '负重引体向上' ? '额外负重' : '重量';
      await tap(t, find.byTooltip('减少$label'));
      expect(panel(t).kg, 0);
      await tap(t, record);
      expect(
        find.textContaining('请填写${catalogEntry(name)!.loadLabel}'),
        findsOneWidget,
      );
      expect(log.rows, isEmpty);
      await tap(t, find.byTooltip('增加$label'));
      expect(find.textContaining('请填写'), findsNothing);
      await tap(t, record);
      expect(log.rows.single.kg, 5);
      expect(log.rows.single.exercise, name);
      expect(log.rows.single.requiresPositiveLoad, isTrue);
      if (catalogEntry(name)!.expanded) {
        expect(log.rows.single.exerciseId, catalogEntry(name)!.stableId);
      }
    });
  }

  testWidgets('旧版零辅助不能直接复制，补上重量后仍可添加', (t) async {
    const name = '辅助引体向上';
    final original = TrainingSet(name, 0, 8, DateTime.now(), workout: 'today');
    final log = MemoryLog()..rows = [original];
    await floor(t, log);
    await tap(t, find.bySemanticsLabel(RegExp('^$name，今日已练')));
    final copy = find.byTooltip('再来一组').first;
    await tap(t, copy);
    expect(find.textContaining('请先补上辅助重量'), findsOneWidget);
    expect(log.rows, [original]);
    await tap(t, find.byTooltip('增加重量'));
    await tap(t, copy);
    expect(log.rows, hasLength(2));
    expect(log.rows.every((s) => s.assisted && s.kg > 0), isTrue);
  });

  testWidgets('小屏大字深色减少动画，9 种引体可滚动并选择；器械过滤不串组', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            textScaler: TextScaler.linear(1.6),
          ),
          child: child!,
        ),
        home: const ExerciseLibrary(choices: catalog),
      ),
    );
    await t.enterText(find.byType(TextField), '引体向上');
    await t.pumpAndSettle();
    await tap(t, find.bySemanticsLabel('引体向上，9 种练法'));
    final sheet = find.byType(BottomSheet);
    await t.scrollUntilVisible(
      find.text('L形引体向上'),
      230,
      scrollable: find
          .descendant(of: sheet, matching: find.byType(Scrollable))
          .last,
    );
    await t.pumpAndSettle();
    expect(find.text('L形引体向上').hitTestable(), findsOneWidget);
    await tap(t, find.descendant(of: sheet, matching: find.byTooltip('关闭')));
    await t.enterText(find.byType(TextField), '高位下拉机');
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('高位下拉，5 种练法'), findsOneWidget);
    expect(find.bySemanticsLabel('引体向上，9 种练法'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
