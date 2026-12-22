import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/rest_notification.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  const channel = RestNotification.channel;
  test('实时活动续时刷新同一组，重新打开时沿用剩余时间', () async {
    RestNotification.debugEnabled = true;
    addTearDown(() {
      RestNotification.listen(null);
      RestNotification.debugEnabled = null;
      messenger.setMockMethodCallHandler(channel, null);
    });
    final start = DateTime(2026, 12, 22, 11);
    final state = {
      'workout': 'session',
      'source': 'set',
      'exercise': '卧推',
      'seconds': 30,
      'end': start.millisecondsSinceEpoch + 30000,
      'expires': start.millisecondsSinceEpoch + 3600000,
    };
    final methods = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      methods.add(call.method);
      return jsonEncode(state);
    });
    var opens = 0;
    RestNotification.listen(() => opens++);
    final revision = RestNotification.changes.value;
    for (final event in ['changed', 'open']) {
      await messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall(event)),
        (_) {},
      );
    }
    expect(RestNotification.changes.value, revision + 1);
    expect(opens, 1);
    final clock = await RestNotification.request('open');
    expect(clock?.source, 'set');
    expect(clock?.seconds(start.add(const Duration(seconds: 7))), 23);
    expect(clock?.expired(start.add(const Duration(seconds: 30))), isTrue);
    expect(methods, ['open']);
  });
}
