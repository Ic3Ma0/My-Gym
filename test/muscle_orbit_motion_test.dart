import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/muscle_orbit.dart';

void main() {
  const pi = math.pi;
  late OrbitSurfaceState camera;
  late List<String> commands;
  Future<void> mount(WidgetTester t) async {
    commands = [];
    await t.pumpWidget(OrbitSurface(send: commands.add));
    camera = t.state(find.byType(OrbitSurface));
  }

  testWidgets('正背半圈经过侧面，起止减速，重复点选不重启', (t) async {
    await mount(t);
    camera.turnTo(0);
    expect(commands, isEmpty);
    camera.turnTo(pi);
    await t.pump();
    final frames = [camera.yaw];
    for (var i = 1; i <= 20; i++) {
      await t.pump(const Duration(milliseconds: 25));
      frames.add(camera.yaw);
      if (i == 5) camera.turnTo(pi);
      expect(frames.last, greaterThan(frames[i - 1]));
    }
    expect(frames[10], closeTo(pi / 2, .01));
    expect(frames[1], lessThan(frames[10] - frames[9]));
    expect(pi - frames[19], lessThan(frames[10] - frames[9]));
    expect(frames.last, pi);
    camera.turnTo(0);
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));
    expect(camera.yaw, closeTo(pi / 2, .01));
    await t.pumpAndSettle();
    expect(camera.yaw, 0);
  });

  testWidgets('跨零取短弧，连续改向从当前帧出发，保留局部视野', (t) async {
    await mount(t);
    camera.reset(350 * pi / 180);
    camera.zoom = 2;
    camera.pan = const Offset(.1, -.2);
    camera.turnTo(pi / 2);
    await t.pump();
    await t.pump(const Duration(milliseconds: 180));
    final current = camera.yaw;
    expect(current, greaterThan(2 * pi));
    expect(current, lessThan(2.5 * pi));
    camera.turnTo(0);
    expect(camera.yaw, current);
    await t.pump();
    await t.pump(const Duration(milliseconds: 75));
    expect(camera.yaw, inExclusiveRange(2 * pi, current));
    await t.pump(const Duration(milliseconds: 200));
    expect(camera.yaw, 0);
    expect(commands.last, 'view(0.0,0.0,2.0,0.1,-0.2)');
    await t.tapAt(const Offset(400, 300));
    expect(commands.last, 'pick(0.5,0.5)');
  });

  testWidgets('转动中单指和双指可接管，复位取消动画并还原全身', (t) async {
    await mount(t);
    camera.pitch = .4;
    camera.turnTo(pi);
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));
    expect(camera.pitch, closeTo(.2, .002));
    final angle = camera.yaw;
    final a = await t.startGesture(const Offset(300, 300));
    await t.pump(const Duration(seconds: 1));
    expect(camera.yaw, angle);
    await a.moveBy(const Offset(32, 0));
    expect(camera.yaw, closeTo(angle + pi / 18, .001));
    await a.up();
    camera.turnTo(0);
    await t.pump();
    await t.pump(const Duration(milliseconds: 90));
    final interrupted = camera.yaw;
    final b = await t.startGesture(const Offset(350, 300), pointer: 2);
    final c = await t.startGesture(const Offset(450, 300), pointer: 3);
    await c.moveBy(const Offset(100, 0));
    await b.up();
    await c.up();
    await t.pumpAndSettle();
    expect(camera.yaw, interrupted);
    expect(camera.zoom, 2);
    expect(commands.where((v) => v.startsWith('pick')), isEmpty);
    camera.turnTo(pi);
    await t.pump();
    await t.pump(const Duration(milliseconds: 120));
    camera.reset(0);
    await t.pumpAndSettle();
    expect(commands.last, 'view(0.0,0.0,1.0,0.0,0.0)');
  });
}
