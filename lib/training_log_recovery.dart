import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// Only raised after the pre-write file has been verified on disk.
class RestoredCorrection extends FileSystemException {
  RestoredCorrection(FileSystemException cause)
    : super(cause.message, cause.path, cause.osError);
}

/// The writer owns the OS lock through reconciliation. Native set files
/// remain independent, so recovery never overwrites the native inbox.
class LogWrite {
  final released = Completer<void>();
  RandomAccessFile? _lock;
  late final File _main;
  File get _journal => File('${_main.path}.correction');
  File get _before => File('${_main.path}.correction.before');
  String? _original, _current;
  bool correcting = false;
  Future<void> Function()? afterCommit;
  bool get active => _original != null;

  static Future<bool> interrupted(File main) =>
      File('${main.path}.correction').exists();

  Future<void> open(File main) async {
    if (_lock != null) return;
    _main = main;
    final lock = await File('${main.path}.writer').open(mode: FileMode.append);
    try {
      await lock.lock(FileLock.exclusive);
      _lock = lock;
      await recover();
    } catch (_) {
      _lock = null;
      await lock.close();
      rethrow;
    }
  }

  Future<void> close() async {
    await _lock?.close();
  }

  Future<String> _digest(File file) async =>
      sha256.convert(await file.readAsBytes()).toString();
  Future<String> _state() async =>
      await _main.exists() ? await _digest(_main) : 'absent';

  Future<void> prepare(String payload) async {
    final current = await _state();
    if (!active) {
      // A flushed, rename-ready copy needs no further data write to undo.
      final bytes = current == 'absent'
          ? utf8.encode('[]')
          : await _main.readAsBytes();
      await _before.writeAsBytes(bytes, flush: true);
      final digest = await _digest(_before);
      if (current != 'absent' && digest != current) throw StateError('记录已变化');
      _original = digest;
      _current = current;
    } else if (await _digest(_before) != _original) {
      throw StateError('恢复副本不完整');
    }
    if (_current != current) throw StateError('记录已变化');
    final next = sha256.convert(utf8.encode(payload)).toString();
    final tmp = File('${_journal.path}.tmp');
    await tmp.writeAsString(
      jsonEncode({'before': _original, 'from': current, 'to': next}),
      flush: true,
    );
    await tmp.rename(_journal.path);
    _current = next;
  }

  Future<void> commit() async {
    if (!active) return;
    if (await _state() != _current) throw StateError('记录已变化');
    // Removing the journal is the commit point. A leftover copy alone
    // must never trigger rollback of an acknowledged correction.
    await _journal.delete();
    _original = null;
    await _discardCopy();
    await afterCommit?.call();
  }

  Future<bool> recover() async {
    if (!await _journal.exists()) return false;
    final record = jsonDecode(await _journal.readAsString()) as Map;
    final current = await _state();
    final before = record['before'] as String;
    if (current != before) {
      if (current != record['from'] && current != record['to']) {
        throw StateError('记录已变化，无法自动恢复');
      }
      if (await _digest(_before) != before) throw StateError('恢复副本不完整');
      await _before.rename(_main.path);
      if (await _state() != before) throw StateError('恢复未完成');
    }
    await _journal.delete();
    _original = null;
    await _discardCopy();
    return true;
  }

  Future<void> _discardCopy() async {
    try {
      if (await _before.exists()) await _before.delete();
    } on FileSystemException {
      // Already committed or restored. No journal references this file.
    }
  }
}
