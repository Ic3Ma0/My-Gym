import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/muscle_orbit.dart';
import 'package:forty_five_lb/muscle_map.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('着色器编号与分级包含协同半组', () {
    expect(
      orbitTiers({
        Muscle.chest: .5,
        Muscle.back: 3,
        Muscle.abs: 4,
        Muscle.calves: 5,
      }),
      [0, 1, 2, 0, 0, 0, 3, 0, 0, 0, 3],
    );
  });
  testWidgets('点选、环绕一周、俯仰限位、双指局部放大平移和复位', (t) async {
    final commands = <String>[];
    final key = GlobalKey<OrbitSurfaceState>();
    await t.pumpWidget(OrbitSurface(key: key, send: commands.add));
    List<double> view() => commands.last
        .substring(5, commands.last.length - 1)
        .split(',')
        .map(double.parse)
        .toList();
    await t.tapAt(const Offset(400, 300));
    expect(commands.single, 'pick(0.5,0.5)');
    commands.clear();
    for (var i = 0; i < 4; i++) {
      await t.dragFrom(const Offset(100, 400), const Offset(288, -200));
    }
    expect(math.cos(view()[0]), closeTo(1, .00001));
    expect(view()[1], closeTo(48 * math.pi / 180, .00001));
    await t.dragFrom(const Offset(400, 100), const Offset(0, 450));
    expect(view()[1], closeTo(-48 * math.pi / 180, .00001));
    final a = await t.startGesture(const Offset(350, 150), pointer: 10);
    final b = await t.startGesture(const Offset(450, 150), pointer: 11);
    await a.moveTo(const Offset(150, 150));
    await b.moveTo(const Offset(650, 150));
    expect(view().sublist(2), [2.5, 0, .375]);
    await a.moveTo(const Offset(500, 580));
    await b.moveTo(const Offset(790, 580));
    expect(view().last, .75);
    expect(view()[3], lessThanOrEqualTo(.38));
    await a.moveTo(const Offset(770, 580));
    expect(view().sublist(2), [1, 0, 0]);
    await b.up();
    await a.up();
    expect(commands.where((v) => v.startsWith('pick')), isEmpty);
    key.currentState!.reset(0);
    expect(view(), [0, 0, 1, 0, 0]);
  });
  testWidgets('女性形象保留正反面图和缩放', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: MuscleOrbit(
          counts: const {},
          hasModel: false,
          onSelect: (_) => fail('误触'),
          flat: const Text('正反面'),
        ),
      ),
    );
    expect(find.text('正反面'), findsOneWidget);
    expect(
      t.widget<InteractiveViewer>(find.byType(InteractiveViewer)).maxScale,
      2.5,
    );
    expect(find.byType(OrbitSurface), findsNothing);
  });
}
