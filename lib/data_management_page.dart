import 'dart:convert';
import 'dart:isolate';

import 'package:material_ui/material_ui.dart';

import 'data_backup.dart';
import 'local_directory.dart';
import 'system_workout.dart';
import 'training_log.dart';
import 'today_training_plan.dart';
import 'workout.dart';

// Keep photo encoding, checksums, parsing and disk writes off the UI isolate.
// The foreground log lock also excludes normal saves during the transaction.
Future<BackupPreview> _preview(BackupStore store, List<int>? bytes) =>
    Isolate.run(() async {
      final local = await store.snapshot();
      if (Workout.active(local.rows, DateTime.now()) != null) {
        throw StateError('请先结束当前训练');
      }
      final incoming = bytes == null
          ? await store.previous()
          : GymBackup.decode(utf8.decode(bytes));
      return BackupPreview(local, incoming);
    });

Future<(int, List<int>)> _export(BackupStore store, bool csv) =>
    Isolate.run(() async {
      final backup = await store.snapshot();
      return (
        backup.rows.length,
        utf8.encode(csv ? backup.csv() : backup.encode()),
      );
    });

Future<void> _commit(BackupStore store, BackupPreview preview, bool restore) =>
    Isolate.run(() => store.apply(preview, restore: restore));

class DataManagementPage extends StatefulWidget {
  const DataManagementPage({
    super.key,
    required this.log,
    required this.training,
    required this.onChanged,
  });
  final TrainingLog log;
  final bool training;
  final Future<void> Function(GymBackup) onChanged;
  @override
  State<DataManagementPage> createState() => _DataManagementPageState();
}

class _DataManagementPageState extends State<DataManagementPage> {
  bool busy = false;
  String status = '';
  Future<void> run(String action) async {
    if (busy) return;
    setState(() {
      busy = true;
      status = '处理中…';
    });
    try {
      final root = widget.log.directory ?? await localDirectory();
      final store = BackupStore(TrainingLog(directory: root), root);
      if (action == 'json' || action == 'csv') {
        final (count, bytes) = await widget.log.withBackupLock(
          () => _export(store, action == 'csv'),
        );
        if (bytes.length > 64 * 1024 * 1024) {
          throw StateError('文件超过 64 MB，无法导出');
        }
        final saved = await workoutChannel.invokeMethod<bool>('saveData', {
          'type': action,
          'bytes': bytes,
        });
        status = saved == true ? '已导出 $count 组训练记录' : '已取消保存';
        return;
      }
      if (widget.training) throw StateError('请结束训练后从首页导入');
      if (action == 'previous' && !await store.hasPrevious()) {
        throw StateError('还没有自动备份');
      }
      List<int>? bytes;
      if (action != 'previous') {
        bytes = await workoutChannel.invokeMethod<List<int>>('openData');
        if (bytes == null) {
          status = '已取消选择';
          return;
        }
      }
      final preview = await widget.log.withBackupLock(
        () => _preview(store, bytes),
      );
      final local = preview.local, incoming = preview.incoming;
      if (!mounted) return;
      final restore = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(action == 'previous' ? '自动备份预览' : '导入预览'),
          scrollable: true,
          content: Text(
            '本机 ${local.rows.length} 组 · 备份 ${incoming.rows.length} 组\n新增 ${preview.added} · 重复 ${preview.duplicates} · 冲突 ${preview.conflicts}\n自定义器械 ${incoming.options.custom.length} 项，冲突 ${preview.machineConflicts} 项\n\n安全合并仅添加新记录和新器械，保留本机配置，跳过冲突。\n\n完整恢复将覆盖全部训练、备注、器械与照片、计划、形象及偏好。操作前会自动备份当前数据。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('完整恢复…'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('确认安全合并'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (restore == null ||
          (restore &&
              await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      scrollable: true,
                      title: const Text('确认覆盖本机数据？'),
                      content: Text(
                        '本机 ${local.rows.length} 组将替换为 ${incoming.rows.length} 组。可从「找回导入前数据」恢复上一次副本。',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(c),
                          child: const Text('取消'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(c, true),
                          child: const Text('确认覆盖'),
                        ),
                      ],
                    ),
                  ) !=
                  true)) {
        status = '已取消，本机数据未更改';
        return;
      }
      if (!mounted) return;
      final result = restore ? incoming : preview.merged;
      await widget.log.withBackupLock(() async {
        // A process can die after publishing a set but before rotating its
        // notification. Retire only consumed tokens before freeing filenames.
        final ids = {
          for (final row in local.rows) ?row.eventId,
          for (final row in result.rows) ?row.eventId,
        };
        if (ids.isNotEmpty) {
          await workoutChannel.invokeMethod('retireRecordedLock', {
            'ids': ids.toList(),
          });
        }
        await _commit(store, preview, restore);
      });
      TodayTrainingPlan.changes.value++;
      await widget.onChanged(result);
      status = restore
          ? '已恢复 ${result.rows.length} 组'
          : '已合并，新增 ${preview.added} 组，跳过 ${preview.conflicts} 组冲突';
      if (restore && (local.options.remind || result.options.remind)) {
        try {
          await configureReminders(result.options);
        } catch (_) {
          status += '，系统训练提醒未能同步';
        }
      }
    } on FormatException {
      status = '备份损坏或版本不兼容，请重新选择';
    } on StateError catch (e) {
      status = e.message;
    } catch (_) {
      status = '操作失败，请检查文件和可用空间后重试';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('数据管理')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('备份包含训练备注与器械照片，文件未加密。请选择本机位置并妥善保管。'),
            if (status.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Semantics(liveRegion: true, child: Text(status)),
              ),
            if (busy) const LinearProgressIndicator(),
            for (final (id, icon, title, detail) in [
              ('json', Icons.save_alt, '导出完整备份', 'JSON · 训练、计划、器械与所有偏好'),
              ('open', Icons.folder_open, '导入备份', '先预览，再合并或完整恢复'),
              ('previous', Icons.history, '找回导入前数据', '查看最近一次自动备份'),
              (
                'csv',
                Icons.table_chart_outlined,
                '导出训练记录',
                'CSV · 用表格查看，不能用于恢复',
              ),
            ])
              Card(
                child: ListTile(
                  leading: Icon(icon),
                  title: Text(title),
                  subtitle: Text(detail),
                  onTap: busy ? null : () => run(id),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
