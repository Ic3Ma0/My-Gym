import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

final appUpdate = AppUpdate();

class AppUpdate extends ChangeNotifier {
  static const _channel = MethodChannel('45lb/update');
  String version = '…';
  String message = '';
  bool probing = false;
  String route = '';
  String? next;
  String notes = '';
  int size = 0;
  int progress = 0;
  int bytes = 0;
  int speed = 0;
  bool verifying = false;
  bool optimized = false;
  bool cached = false;
  bool retry = false;
  Timer? _silence;

  String get transfer {
    if (verifying) return '正在校验安装包…';
    if (speed == 0) return bytes == 0 ? '正在连接…' : '正在下载，等待数据…';
    final rate = speed >= 1048576
        ? '${(speed / 1048576).toStringAsFixed(1)} MB/s'
        : '${(speed / 1024).ceil()} KB/s';
    final seconds = ((size - bytes) / speed).ceil();
    if (seconds < 2 || seconds > 7200) return rate;
    final left = seconds < 60 ? '$seconds 秒' : '${(seconds / 60).ceil()} 分钟';
    return '$rate · 约剩 $left';
  }

  void receive(int received, int perSecond) {
    if (!downloading || cancelling || verifying || size <= 0) return;
    bytes = received.clamp(0, size);
    speed = perSecond;
    probing = false;
    route = '';
    progress = bytes * 100 ~/ size;
    _silence?.cancel();
    _silence = Timer(const Duration(seconds: 3), () {
      speed = 0;
      notifyListeners();
    });
    notifyListeners();
  }

  @override
  void dispose() {
    _silence?.cancel();
    super.dispose();
  }

  bool busy = false;
  bool downloading = false;
  bool ready = false;
  bool expanded = false;
  bool cancelling = false;

  Future<void> start() async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'progress' && downloading && !cancelling) {
        final data = call.arguments as Map;
        receive(data['bytes'] as int, data['speed'] as int);
      } else if (call.method == 'route' && downloading && !cancelling) {
        probing = call.arguments == 'probe';
        route = switch (call.arguments) {
          'probe' => '正在测速，自动选择线路…',
          'github' => 'GitHub 线路',
          'mirror' => '备用线路',
          'switchGithub' => '原线路不稳定，已切换至 GitHub',
          'switchMirror' => '原线路不稳定，已切换至备用线路',
          _ => '',
        };
        speed = 0;
        notifyListeners();
      } else if (call.method == 'verifying' && downloading && !cancelling) {
        verifying = true;
        _silence?.cancel();
        notifyListeners();
      }
    });
    try {
      version = await _channel.invokeMethod<String>('version') ?? '未知';
      await run('check', auto: true);
    } catch (_) {
      version = '未知';
      notifyListeners();
    }
  }

  Future<void> cancel() async {
    if (!downloading || cancelling) return;
    cancelling = true;
    notifyListeners();
    try {
      await _channel.invokeMethod<void>('cancel');
    } on PlatformException {
      message = '取消失败，请稍后重试';
    }
  }

  Future<void> run(String action, {bool auto = false}) async {
    if (busy) return;
    busy = true;
    downloading = action == 'download';
    probing = false;
    route = '';
    progress = bytes = speed = 0;
    verifying = false;
    message = auto || downloading
        ? ''
        : action == 'check' || action == 'universal'
        ? '正在检查…'
        : '正在校验安装包…';
    notifyListeners();
    try {
      if (action == 'check' || action == 'universal') {
        final data = await _channel.invokeMapMethod<String, dynamic>(
          action,
          auto,
        );
        next = data?['version'];
        notes = data?['notes'] ?? '';
        size = data?['size'] ?? 0;
        optimized = data?['optimized'] == true;
        cached = data?['cached'] == true;
        retry = data?['resume'] == true;
        expanded = !auto && next != null;
        ready = false;
        message = auto || next != null ? '' : '已是最新版本';
      } else if (downloading) {
        ready =
            await _channel.invokeMethod<bool>('download') == true &&
            !cancelling;
        retry = !ready;
        message = ready ? '校验通过，请在系统中确认更新' : '下载已取消';
      } else {
        final opened = await _channel.invokeMethod<bool>('install');
        message = opened == true ? '如已取消，可重新安装' : '允许 My Gym 安装应用后，返回点「安装更新」';
      }
    } catch (e) {
      if (auto) return;
      final code = e is PlatformException ? e.code : '';
      if (downloading) retry = true;
      if (code == 'invalid') {
        ready = cached = retry = false;
      }
      message = switch (code) {
        'cancel' => '下载已取消',
        'invalid' => '更新校验失败，已拦截。请重新检查或下载',
        'space' => '存储空间不足，请腾出空间后重试',
        'network' => downloading ? '下载中断，请检查网络后继续' : '连接失败，请检查网络后重试',
        _ => '操作失败，请稍后重试',
      };
    } finally {
      _silence?.cancel();
      busy = downloading = cancelling = verifying = false;
      notifyListeners();
    }
  }
}

class UpdateCard extends StatelessWidget {
  const UpdateCard(this.update, {super.key});
  final AppUpdate update;

  static bool get supported => Platform.isAndroid;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: update,
    builder: (context, _) {
      final u = update;
      final next = u.next;
      final light = Theme.of(context).brightness == Brightness.light;
      return Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              leading: Badge(
                isLabelVisible: next != null,
                backgroundColor: Colors.red,
                child: const Icon(Icons.system_update),
              ),
              title: const Text('检查更新'),
              subtitle: Text('当前版本 ${u.version}'),
              trailing: const Icon(Icons.refresh),
              onTap: u.busy ? null : () => u.run('check'),
            ),
            if (u.message.isNotEmpty || next != null && u.expanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (next != null && u.expanded) ...[
                      Text(
                        '新版 $next · ${(u.size / 1048576).toStringAsFixed(1)} MB',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (u.optimized) const Text('已匹配本机架构'),
                      if (u.notes.isNotEmpty &&
                          !u.downloading &&
                          !u.ready &&
                          !u.retry)
                        Text(u.notes),
                      const SizedBox(height: 12),
                    ],
                    if (u.message.isNotEmpty)
                      Semantics(liveRegion: true, child: Text(u.message)),
                    if (u.downloading) ...[
                      if (u.route.isNotEmpty && !u.verifying) Text(u.route),
                      if (!u.probing || u.verifying) Text(u.transfer),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: u.verifying ? null : u.progress / 100,
                      ),
                      TextButton(
                        onPressed: u.cancelling ? null : u.cancel,
                        child: Text(
                          u.cancelling
                              ? '正在取消…'
                              : u.verifying
                              ? '取消'
                              : '取消下载 · ${u.progress}%',
                        ),
                      ),
                    ] else if (next != null && u.expanded)
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: light
                              ? const Color(0xff38393b)
                              : null,
                          foregroundColor: light ? Colors.white : null,
                          minimumSize: const Size(0, 48),
                        ),
                        onPressed: u.busy
                            ? null
                            : () => u.run(u.ready ? 'install' : 'download'),
                        child: Text(
                          u.ready
                              ? '安装更新'
                              : u.cached
                              ? '校验已下载的安装包'
                              : u.retry
                              ? '继续下载'
                              : '下载更新',
                        ),
                      ),
                    if (u.optimized && u.expanded && !u.busy && !u.ready)
                      TextButton(
                        onPressed: () => u.run('universal'),
                        child: const Text('改用通用包'),
                      ),
                  ],
                ),
              ),
          ],
        ),
      );
    },
  );
}
