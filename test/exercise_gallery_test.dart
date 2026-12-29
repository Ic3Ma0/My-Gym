import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/design_system.dart';
import 'package:forty_five_lb/exercise_atlas.dart';
import 'package:forty_five_lb/exercise_catalog.dart';
import 'package:forty_five_lb/exercise_library.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/quick_set_panel.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_page.dart';
import 'package:forty_five_lb/workout.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_training_stores.dart';

void main() {
  final now = DateTime(2026, 12, 29, 12);
  final prev = now.subtract(const Duration(days: 1));
  final wide = TrainingSet(
    '宽握高位下拉',
    35,
    12,
    prev,
    workout: 'a',
    finished: prev,
    exerciseId: 'builtin.513',
  );
  final standard = TrainingSet(
    '高位下拉',
    40,
    10,
    prev.subtract(const Duration(minutes: 2)),
    workout: 'a',
    finished: prev,
  );
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.tap(f);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  final input = find.byType(TextField);
  Finder gallery(String name) => find.descendant(
    of: find.byType(CustomScrollView),
    matching: find.text(name),
  );
  Future<void> mount(
    WidgetTester t,
    Widget page, {
    Size size = const Size(390, 844),
    double scale = 1,
  }) async {
    await t.binding.setSurfaceSize(size);
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        theme: GymDesign.theme(Brightness.dark),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: page,
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('图墙从最近练法开始，切三列、点背部、收起与组合搜索保留条件', (t) async {
    await mount(
      t,
      ExerciseLibrary(
        choices: catalog,
        latest: {wide.exercise: wide, standard.exercise: standard},
      ),
    );
    final a = gallery('宽握高位下拉');
    final b = gallery('平板杠铃卧推');
    final c = gallery('平板哑铃卧推');
    expect(t.getCenter(a).dx, lessThan(t.getCenter(b).dx));
    expect(t.getCenter(c).dy, greaterThan(t.getCenter(b).dy));
    expect(t.getTopLeft(input).dy, greaterThan(700));
    expect(find.text('35 kg × 12 次'), findsOneWidget);
    final images = find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Image, skipOffstage: false),
      skipOffstage: false,
    );
    final prepared = t.widgetList<Image>(images).map((i) => i.image).toSet();
    await tap(t, find.byTooltip('切成三列'));
    expect(t.getCenter(c).dy, t.getCenter(b).dy);
    final visible = t
        .widgetList<Image>(images.hitTestable())
        .map((i) => i.image);
    expect(visible.length, greaterThanOrEqualTo(9));
    expect(prepared, containsAll(visible), reason: '切列时可见的动作应复用已准备的缩略图');
    await tap(t, find.bySemanticsLabel('展开肌群图'));
    await tap(t, find.bySemanticsLabel('选择背部'));
    expect(find.textContaining('背部 · '), findsOneWidget);
    expect(a, findsOneWidget);
    expect(b, findsNothing);
    await tap(t, find.text('收起'));
    expect(find.byType(ExerciseAtlas), findsNothing);
    expect(b, findsNothing);
    await t.enterText(input, '哑铃 胸');
    await t.pumpAndSettle();
    expect(find.text('没有匹配的动作'), findsOneWidget);
    await tap(t, find.text('清空筛选'));
    expect(t.widget<TextField>(input).controller!.text, '哑铃 胸');
    expect(c, findsOneWidget);
    expect(gallery('胸托哑铃划船'), findsNothing);
  });
  testWidgets('训练内切换沿用同场，拖动或关闭不重设草稿，回车选择与近期搜索可复用', (t) async {
    final log = MemoryLog()..rows = [wide, standard];
    final key = GlobalKey<TrainingPageState>();
    await mount(
      t,
      TrainingPage(
        key: key,
        log: log,
        figure: DemoFigure.male,
        initialExercise: '高位下拉',
        currentTime: () => now,
      ),
    );
    QuickSetPanel panel() =>
        t.widget<QuickSetPanel>(find.byType(QuickSetPanel));
    final session = key.currentState!.workoutId;
    panel().onWeight(45);
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('换动作'));
    final handle = find.bySemanticsLabel('展开图鉴');
    final top = t.getCenter(handle).dy;
    await t.drag(handle, const Offset(0, -145));
    await t.pumpAndSettle();
    final full = find.bySemanticsLabel('缩到半屏');
    expect(t.getCenter(full).dy, lessThan(top - 100));
    await tap(t, full);
    expect(t.getCenter(handle).dy, closeTo(top, 1));
    await tap(t, find.byTooltip('关闭'));
    expect(panel().kg, 45);
    await tap(t, find.byTooltip('换动作'));
    await t.enterText(input, 'pulldown');
    await t.pumpAndSettle();
    expect(gallery('宽握高位下拉'), findsOneWidget);
    expect(t.widget<TextField>(input).focusNode!.hasFocus, isTrue);
    expect(t.testTextInput.isVisible, isTrue);
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    expect(input, findsNothing);
    expect(panel().name, '宽握高位下拉');
    expect(panel().kg, 35);
    expect(panel().reps, 12);
    await tap(t, find.bySemanticsLabel('记下第 1 组 · 35 kg × 12 次'));
    expect(log.rows.first.workout, session);
    expect(log.rows.first.exerciseId, wide.exerciseId);
    await tap(t, find.byTooltip('换动作'));
    await tap(t, input);
    await tap(t, find.widgetWithText(TextButton, 'pulldown'));
    expect(t.widget<TextField>(input).controller!.text, 'pulldown');
    await tap(t, find.bySemanticsLabel('高位下拉，5 种练法'));
    await tap(t, find.text('上次 40 kg × 10 次'));
    expect(panel().name, '高位下拉');
    expect(panel().kg, 40);
    expect(panel().reps, 10);
    expect(key.currentState!.workoutId, session);
    key.currentState!.undo();
    await t.pumpAndSettle();
    expect(log.rows, [wide, standard]);
    await tap(t, find.byTooltip('换动作'));
    await tap(t, input);
    await tap(t, find.text('清除'));
    expect(find.text('pulldown'), findsNothing);
    expect(log.rows, [wide, standard]);
  });
  testWidgets('换动作屏蔽不可用器械，小屏大字、键盘与无结果操作不溢出', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetViewInsets);
    await mount(
      t,
      ExerciseLibrary.training(
        figure: DemoFigure.female,
        options: const GymOptions(),
        latest: {wide.exercise: wide},
        logged: const {},
        excluded: const {'高位下拉机'},
        session: ExerciseSearchSession(),
      ),
      scale: 1.8,
      size: const Size(320, 568),
    );
    await tap(t, find.byTooltip('切成三列'));
    await t.enterText(input, '高位下拉');
    await t.pumpAndSettle();
    expect(gallery(wide.exercise), findsNothing);
    t.view.viewInsets = const FakeViewPadding(bottom: 270);
    await t.enterText(input, 'none-exact-未命中');
    await t.pumpAndSettle();
    expect(find.text('没有匹配的动作'), findsOneWidget);
    expect(t.getBottomLeft(input).dy, lessThanOrEqualTo(298));
    await tap(t, find.byTooltip('清空搜索'));
    expect(gallery(wide.exercise), findsNothing);
    await t.enterText(input, '哑铃');
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
