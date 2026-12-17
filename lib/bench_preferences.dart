import 'dart:io';

import 'local_directory.dart';

class BenchPreferences {
  const BenchPreferences({this.directory});
  final Directory? directory;
  static Future<void>? _pending;

  Future<File> get _file async =>
      File('${(directory ?? await localDirectory()).path}/bench-collapsed.txt');

  Future<bool> read() async {
    await _pending;
    try {
      return await (await _file).readAsString() == '1';
    } on PathNotFoundException {
      return false;
    }
  }

  Future<void> save(bool collapsed) {
    final write = (_pending ?? Future<void>.value()).then((_) async {
      final file = await _file;
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(collapsed ? '1' : '0', flush: true);
      await temp.rename(file.path);
    });
    final completed = write.catchError((_) {});
    _pending = completed;
    completed.then((_) {
      if (_pending == completed) _pending = null;
    });
    return write;
  }
}
