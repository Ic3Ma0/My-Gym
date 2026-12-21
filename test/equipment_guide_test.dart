import 'memory_training_stores.dart';

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/navigation_home.dart';
import 'package:forty_five_lb/gym_equipment.dart';
import 'package:material_ui/material_ui.dart';

class _GuideBundle extends CachingAssetBundle {
  _GuideBundle(this.catalog);
  final ByteData catalog;
  @override
  Future<ByteData> load(String key) async =>
      key == 'assets/equipment-clay/manifest.json'
      ? catalog
      : await rootBundle.load(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('36 项器械各有已打包的高清图和列表图', () async {
    final rows = (jsonDecode(
      await rootBundle.loadString('assets/equipment-clay/manifest.json'),
    ) as List).cast<Map<String, dynamic>>();
    final assets = (await AssetManifest.loadFromAssetBundle(rootBundle))
        .listAssets()
        .toSet();
    expect(rows.length, 36);
    expect(rows.map((r) => r['id']).toSet(), hasLength(36));
    for (final row in rows) {
      for (final field in ['list_webp', 'png']) {
        expect(assets, contains('assets/equipment-clay/${row[field]}'));
      }
    }
  });

  test('可用器械清单中的每一项都有已打包的专属缩略图', () async {
    final assets = (await AssetManifest.loadFromAssetBundle(rootBundle))
        .listAssets()
        .toSet();
    for (final name in gymItems) {
      final id = gymItemImages[name];
      expect(id, isNotNull, reason: name);
      expect(
        assets,
        contains('assets/equipment-clay/list/$id.webp'),
        reason: name,
      );
    }
    expect(gymItemImages['训练凳'], 'flat-bench');
    expect(gymItemImages['杠铃架'], 'squat-rack');
    expect(gymItemImages['单杠'], 'pull-up-bar');
  });

  testWidgets('首页进入双列器械卡片，跳组查看大图，返回保留位置', (t) async {
    final data = await t.runAsync(
      () => rootBundle.load('assets/equipment-clay/manifest.json'),
    );
    await t.binding.setSurfaceSize(const Size(390, 750));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final bundle = _GuideBundle(data!);
    await t.pumpWidget(
      MaterialApp(
        builder: (_, child) =>
            DefaultAssetBundle(bundle: bundle, child: child!),
        home: NavigationHome(
          log: MemoryLog(),
          gymStore: MemoryGym(),
          figure: DemoFigure.male,
          onSaveFigure: (_) async {},
        ),
      ),
    );
    expect(
      t
          .widgetList<NavigationDestination>(find.byType(NavigationDestination))
          .map((d) => d.label),
      ['Floor', 'Week', 'Home', 'Progress'],
    );
    await t.tap(find.byTooltip('个人中心'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('动作库与器械图鉴'));
    await t.pumpAndSettle();
    await t.tap(find.text('动作库与器械图鉴'));
    await t.pumpAndSettle();
    await t.tap(find.text('器械图鉴'));
    await t.pumpAndSettle();
    final first = find.text('哑铃');
    expect(
      first,
      findsOneWidget,
      reason: t
          .widgetList<Text>(find.byType(Text))
          .map((w) => w.data)
          .join('，'),
    );
    final second = find.text('直杠杠铃');
    expect(t.getCenter(first).dy, t.getCenter(second).dy);
    expect(t.getCenter(first).dx, lessThan(t.getCenter(second).dx));
    await t.tap(find.widgetWithText(ActionChip, '固定器械与绳索'));
    await t.pumpAndSettle();
    final card = find.text('坐姿推胸机').hitTestable();
    final position = t.getCenter(card);
    await t.tap(card);
    await t.pumpAndSettle();
    final fullImage = t.widget<Image>(
      find.descendant(
        of: find.byType(InteractiveViewer),
        matching: find.byType(Image),
      ),
    );
    expect(
      (fullImage.image as AssetImage).assetName,
      'assets/equipment-clay/chest-press.png',
    );
    await t.pageBack();
    await t.pumpAndSettle();
    expect(t.getCenter(card), position);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('动作指导'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('个人中心'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.text('Floor'));
    await t.pumpAndSettle();
    expect(find.text('今日训练'), findsOneWidget);
    expect(find.text('动作指南'), findsNothing);
  });
}
