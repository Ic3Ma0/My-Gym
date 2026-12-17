import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

final appUpdate = AppUpdate();

class AppUpdate extends ChangeNotifier {
  static const _channel = MethodChannel('45lb/update');
  String version = '…';
  String message = '';
  String? next;
  String notes = '';
  int size = 0;
  int progress = 0;
  bool busy = false;
  bool downloading = false;
  bool ready = false;
  bool expanded = false;
  bool cancelling = false;

  Future<void> start() async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'progress' && downloading && !cancelling) {
        progress = call.arguments as int;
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
    progress = 0;
    message = auto || downloading
        ? ''
        : action == 'check'
        ? '正在检查…'
        : '正在校验安装包…';
    notifyListeners();
    try {
      if (action == 'check') {
        final data = await _channel.invokeMapMethod<String, dynamic>(
          'check',
          auto,
        );
        next = data?['version'];
        notes = data?['notes'] ?? '';
        size = data?['size'] ?? 0;
        expanded = !auto && next != null;
        ready = false;
        message = auto || next != null ? '' : '已是最新版本';
      } else if (downloading) {
        ready =
            await _channel.invokeMethod<bool>('download') == true &&
            !cancelling;
        message = ready ? '校验通过，请在系统中确认更新' : '下载已取消';
      } else {
        final opened = await _channel.invokeMethod<bool>('install');
        message = opened == true ? '如已取消，可重新安装' : '允许 My Gym 安装应用后，返回点「安装更新」';
      }
    } catch (e) {
      if (auto) return;
      final code = e is PlatformException ? e.code : '';
      if (code == 'invalid') ready = false;
      message = switch (code) {
        'cancel' => '下载已取消',
        'invalid' => '更新校验失败，已拦截。请重新检查或下载',
        'network' => '连接失败，请检查网络后重试',
        _ => '操作失败，请稍后重试',
      };
    } finally {
      busy = downloading = cancelling = false;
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
                      if (u.notes.isNotEmpty) Text(u.notes),
                      const SizedBox(height: 12),
                    ],
                    if (u.message.isNotEmpty)
                      Semantics(liveRegion: true, child: Text(u.message)),
                    if (u.downloading) ...[
                      LinearProgressIndicator(value: u.progress / 100),
                      TextButton(
                        onPressed: u.cancelling ? null : u.cancel,
                        child: Text(
                          u.cancelling ? '正在取消…' : '取消下载 · ${u.progress}%',
                        ),
                      ),
                    ] else if (next != null && u.expanded)
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xff38393b),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 48),
                        ),
                        onPressed: u.busy
                            ? null
                            : () => u.run(u.ready ? 'install' : 'download'),
                        child: Text(u.ready ? '安装更新' : '下载更新'),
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
