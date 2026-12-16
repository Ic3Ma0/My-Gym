import 'dart:io';

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'design_system.dart';

import 'exercise_catalog.dart';
import 'gym_equipment.dart';
import 'local_directory.dart';
import 'system_workout.dart';
import 'workout.dart';

class AddMachinePage extends StatefulWidget {
  const AddMachinePage({super.key, required this.options, required this.store});
  final GymOptions options;
  final GymStore store;
  @override
  State<AddMachinePage> createState() => _AddMachinePageState();
}

class _AddMachinePageState extends State<AddMachinePage> {
  String name = '', region = '胸部', weight = '0';
  Uint8List? photo;
  bool saving = false;
  String? error;
  Future<void> pick() async {
    try {
      final image = await workoutChannel.invokeMethod<Uint8List>('photo');
      if (mounted && image != null) setState(() => photo = image);
    } catch (_) {
      if (mounted) setState(() => error = '无法读取照片，请重新选择');
    }
  }

  Future<void> save() async {
    final n = exerciseName(name);
    final w = double.tryParse(weight);
    if (n.isEmpty ||
        n == legacyBench ||
        catalog.any((x) => sameExerciseName(x.name, n)) ||
        widget.options.machineName(n) != null ||
        w == null ||
        !w.isFinite ||
        w < 0) {
      setState(() => error = '请输入未被使用的器械名称和有效起始重量');
      return;
    }
    setState(() => saving = true);
    File? copy;
    try {
      if (photo != null) {
        final dir = await localDirectory();
        copy = File(
          '${dir.path}/machine-${DateTime.now().microsecondsSinceEpoch}.img',
        );
        await copy.writeAsBytes(photo!, flush: true);
      }
      final machine = CustomMachine(
        region,
        widget.options.toKg(w),
        copy?.path.split('/').last ?? '',
      );
      final next = widget.options.withChanges({
        'custom': {...widget.options.toJson()['custom'], n: machine.toJson()},
      });
      await widget.store.saveOptions(next);
      if (mounted) Navigator.pop(context, next);
    } catch (_) {
      if (copy != null && await copy.exists()) await copy.delete();
      if (mounted) {
        setState(() {
          saving = false;
          error = '未能保存器械，请重试';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('添加我的器械')),
    body: AbsorbPointer(
      absorbing: saving,
      child: ListView(
        padding: const EdgeInsets.all(GymDesign.gutter),
        children: [
          TextField(
            maxLength: 60,
            decoration: const InputDecoration(labelText: '器械名称'),
            onChanged: (v) => name = v,
          ),
          DropdownButtonFormField<String>(
            initialValue: region,
            decoration: const InputDecoration(labelText: '主练部位'),
            items: [
              for (final r in [
                '胸部',
                '背部',
                '肩部',
                '腿臀',
                '臀部',
                '大腿后侧',
                '小腿',
                '手臂',
                '核心',
              ])
                DropdownMenuItem(value: r, child: Text(r)),
            ],
            onChanged: (v) => setState(() => region = v!),
          ),
          const SizedBox(height: GymDesign.gap),
          TextFormField(
            initialValue: weight,
            decoration: InputDecoration(
              labelText: '起始重量（${widget.options.unit}）',
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (v) => weight = v,
          ),
          if (photo != null) Image.memory(photo!, height: 150),
          TextButton.icon(
            onPressed: pick,
            icon: const Icon(Icons.photo_outlined),
            label: Text(photo == null ? '选择器械照片' : '更换照片'),
          ),
          if (error != null)
            Semantics(
              liveRegion: true,
              child: Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: GymDesign.gap),
          FilledButton(
            onPressed: saving ? null : save,
            child: Text(saving ? '保存中…' : '保存器械'),
          ),
        ],
      ),
    ),
  );
}
