import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forty_five_lb/app_update.dart';

void main() {
  const channel = MethodChannel('45lb/update');
  const release = {'version': '1.0.1', 'size': 10485760, 'notes': '检查更新'};
  testWidgets('自动检查只显示红点，手动确认、取消、重试及安装授权恢复', (t) async {
    final download = Completer<bool>();
    var attempts = 0;
    var installs = 0;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      switch (call.method) {
        case 'version':
          return '1.0.0';
        case 'check':
          return release;
        case 'download':
          if (++attempts == 1) return await download.future;
          if (attempts == 2) throw PlatformException(code: 'invalid');
          return true;
        case 'cancel':
          download.completeError(PlatformException(code: 'cancel'));
          return null;
        case 'install':
          return ++installs > 1;
      }
      throw StateError(call.method);
    });
    final u = AppUpdate();
    await u.start();
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: SingleChildScrollView(
              child: SizedBox(width: 320, child: UpdateCard(u)),
            ),
          ),
        ),
      ),
    );
    expect(find.text('当前版本 1.0.0'), findsOneWidget);
    expect(t.widget<Badge>(find.byType(Badge)).isLabelVisible, isTrue);
    expect(find.text('下载更新'), findsNothing);
    Future<void> tap(String text) async {
      await t.tap(find.text(text).first);
      await t.pumpAndSettle();
    }

    await tap('检查更新');
    expect(find.textContaining('10.0 MB'), findsOneWidget);
    await tap('下载更新');
    Future<void> route(String value) async {
      await t.binding.defaultBinaryMessenger.handlePlatformMessage(
        '45lb/update',
        const StandardMethodCodec().encodeMethodCall(
          MethodCall('route', value),
        ),
        (_) {},
      );
      await t.pump();
    }

    await route('probe');
    expect(find.textContaining('自动选择线路'), findsOneWidget);
    await route('switchMirror');
    expect(find.textContaining('已切换至备用线路'), findsOneWidget);
    u.receive(2097152, 1048576);
    await t.pump();
    expect(find.text('1.0 MB/s · 约剩 8 秒'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    expect(find.textContaining('MB/s'), findsNothing);
    await tap('取消下载 · 20%');
    expect(find.text('下载已取消'), findsOneWidget);
    await tap('继续下载');
    expect(find.textContaining('已拦截'), findsOneWidget);
    expect(installs, 0);
    await tap('下载更新');
    await tap('安装更新');
    expect(find.textContaining('允许 My Gym'), findsOneWidget);
    await tap('安装更新');
    expect(installs, 2);
  });

  testWidgets('自动失败保持安静，离线手动重试后首发空', (t) async {
    var online = false;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method == 'version') return '1.0.1';
      if (!online) throw PlatformException(code: 'network');
      return null;
    });
    final u = AppUpdate();
    await u.start();
    expect(u.message, isEmpty);
    await u.run('check');
    expect(u.message, contains('网络'));
    online = true;
    await u.run('check');
    expect(u.message, '已是最新版本');
  });
  testWidgets('小屏浅色：优先架构包，可选通用包并复验缓存', (t) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      switch (call.method) {
        case 'check':
          return {...release, 'optimized': true};
        case 'universal':
          return {...release, 'cached': true, 'size': 20971520};
        case 'download':
          throw PlatformException(code: 'space');
      }
      throw StateError(call.method);
    });
    final u = AppUpdate();
    await u.run('check');
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
            child: SingleChildScrollView(
              child: SizedBox(width: 320, child: UpdateCard(u)),
            ),
          ),
        ),
      ),
    );
    expect(find.text('已匹配本机架构'), findsOneWidget);
    await t.tap(find.text('改用通用包'));
    await t.pumpAndSettle();
    expect(find.textContaining('20.0 MB'), findsOneWidget);
    await t.tap(find.text('校验已下载的安装包'));
    await t.pumpAndSettle();
    expect(find.textContaining('存储空间不足'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
