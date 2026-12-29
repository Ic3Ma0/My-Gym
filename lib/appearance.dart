import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'local_directory.dart';

class AppearanceStore {
  const AppearanceStore({this.directory});
  final Directory? directory;

  Future<File> _file() async =>
      File('${(directory ?? await localDirectory()).path}/appearance.txt');

  Future<ThemeMode> read() async {
    try {
      final name = (await (await _file()).readAsString()).trim();
      return ThemeMode.values.where((mode) => mode.name == name).firstOrNull ??
          ThemeMode.light;
    } on FileSystemException {
      return ThemeMode.light;
    }
  }

  Future<void> save(ThemeMode mode) async {
    final file = await _file();
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(mode.name, flush: true);
    await temp.rename(file.path);
  }
}

class Appearance extends InheritedWidget {
  const Appearance({
    super.key,
    required this.mode,
    required this.select,
    required super.child,
  });

  final ThemeMode mode;
  final ValueChanged<ThemeMode> select;

  @override
  bool updateShouldNotify(Appearance oldWidget) => mode != oldWidget.mode;
}

class AppearancePicker extends StatelessWidget {
  const AppearancePicker({super.key, this.onSelected});

  final VoidCallback? onSelected;

  @override
  Widget build(BuildContext context) {
    final appearance = context.dependOnInheritedWidgetOfExactType<Appearance>();
    if (appearance == null) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('外观', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final item in const {
                  ThemeMode.light: '浅色',
                  ThemeMode.dark: '深色',
                  ThemeMode.system: '跟随系统',
                }.entries)
                  ChoiceChip(
                    label: Text(item.value),
                    selected: appearance.mode == item.key,
                    onSelected: (_) {
                      appearance.select(item.key);
                      onSelected?.call();
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
