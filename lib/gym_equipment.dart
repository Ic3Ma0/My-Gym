import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'exercise_catalog.dart';
import 'floor_theme.dart';
import 'local_directory.dart';
import 'workout.dart';

export 'exercise_catalog.dart' show requiredEquipment;

final gymItemImages = {
  '弹力带': 'extra-band-squat',
  '跳箱': 'extra-box-jump',
  '腰带深蹲机': 'extra-belt-squat',
  '垫高台': 'extra-deficit-deadlift',
  '杠铃片': 'extra-plate-forward-lunge',
  '药球': 'extra-walking-lunge-with-twist',
  '支撑架': 'extra-assisted-pistol-squat',
  '西斯深蹲架': 'extra-machine-goblet-sissy-squat',
  '挂片腿屈伸机': 'extra-machine-plate-loaded-leg-extension',
  '站姿腿弯举机': 'extra-hamstring-curl',
  '北欧挺架': 'extra-nordic-hamstring-curl',
  '毛巾': 'extra-towel-slide-leg-curl',
  '挂片式硬拉机': 'extra-lever-romanian-deadlift-plate-loaded',
  '滑盘': 'extra-single-leg-slider-leg-curl',
  '健身球': 'extra-stability-ball-leg-curl',
  '罗马椅': 'extra-machine-45-degree-back-extension',
  '反向挺身机': 'extra-reverse-hyperextension',
  '髋内收机': 'extra-machine-hip-adduction',
  '双杠': 'extra-parallel-bar-dips',
  '下斜推胸机': 'extra-decline-machine-chest-press',
  '挂片卧推机': 'extra-lever-lying-chest-press-plate-loaded',
  '挂片推肩机': 'extra-machine-plate-loaded-front-military-press',
  '侧平举机': 'extra-machine-lateral-raise',
  '木棍': 'extra-broomstick-pass-throughs',
  '背包': 'extra-backpack-curls',
  '牧师凳': 'extra-ez-bar-preacher-curl',
  '臂屈伸机': 'extra-machine-tricep-extension',
  '卷腕器': 'extra-wrist-roller',
  'T杠划船机': 'extra-machine-plate-loaded-t-bar-row',
  '弓形杠铃': 'extra-lying-cambered-barbell-row',
  '分动划船机': 'extra-hammer-strength-iso-lateral-row',
  '负重带': 'extra-weighted-pull-ups',
  '屈臂下拉机': 'extra-machine-lat-pullover',
  '转体机': 'extra-selectorized-torso-rotation-machine',
  '船长椅': 'extra-captains-chair-knee-raise',
  '跳绳': 'extra-jump-rope',
  '悬挂训练带': 'extra-suspension-row',
  '泡沫轴': 'extra-thoracic-extension-over-foam-roller',
  '跑步机': 'extra-treadmill-run',
  '动感单车': 'extra-indoor-cycling-spin-bike',
  '风阻单车': 'extra-assault-bike',
  '椭圆机': 'extra-elliptical',
  '弧步机': 'extra-arc-trainer',
  '楼梯机': 'extra-stair-climber',
  '攀爬机': 'extra-versaclimber',
  '划船机': 'extra-steady-state-rowing-machine',
  '滑雪机': 'extra-ski-erg',
  '战绳': 'extra-battle-ropes',
  '雪橇': 'extra-sled-push-pull',
  '泳池': 'extra-freestyle-swim',
  for (final (name, image) in exerciseMachines.values) name: image,
  '哑铃': 'dumbbell-curl',
  '杠铃': 'barbell',
  '绳索': 'cable-fly',
  '训练凳': 'flat-bench',
  '杠铃架': 'squat-rack',
  '单杠': 'pull-up-bar',
};

Image equipmentArtwork(
  BuildContext context,
  String asset, {
  String? label,
  double? height,
  BoxFit? fit = BoxFit.contain,
}) => Image.asset(
  asset,
  height: height,
  fit: fit,
  semanticLabel: label,
  excludeFromSemantics: label == null,
  color: context.trainingImageTint,
  colorBlendMode: BlendMode.srcATop,
);

String? equipmentImage(Exercise e) =>
    gymItemImages[requiredEquipment(e).firstOrNull];

final gymItems = catalog.expand(requiredEquipment).toSet().toList();

class GymStore {
  const GymStore({this.directory});
  final Directory? directory;

  Future<File> _optionsFile() async =>
      File('${(directory ?? await localDirectory()).path}/gym-options-v1.json');
  Future<GymOptions> readOptions() async {
    final file = await _optionsFile();
    return await file.exists()
        ? GymOptions.fromJson(jsonDecode(await file.readAsString()))
        : const GymOptions();
  }

  Future<void> saveOptions(GymOptions options) async {
    final file = await _optionsFile(), temp = File('${file.path}.tmp');
    await temp.writeAsString(jsonEncode(options.toJson()), flush: true);
    await temp.rename(file.path);
  }

  Future<File> _file() async =>
      File('${(directory ?? await localDirectory()).path}/gym-equipment.json');

  Future<Set<String>> readExcluded() async {
    final file = await _file();
    if (!await file.exists()) return {};
    return (jsonDecode(await file.readAsString()) as List)
        .cast<String>()
        .toSet();
  }

  Future<void> saveExcluded(Set<String> excluded) async {
    final file = await _file();
    final pending = File('${file.path}.tmp');
    await pending.writeAsString(
      jsonEncode(excluded.toList()..sort()),
      flush: true,
    );
    await pending.rename(file.path);
  }
}

class GymEquipmentPage extends StatefulWidget {
  const GymEquipmentPage({
    super.key,
    required this.store,
    required this.excluded,
    this.custom = const [],
  });
  final GymStore store;
  final Set<String> excluded;
  final List<String> custom;

  @override
  State<GymEquipmentPage> createState() => _GymEquipmentPageState();
}

class _GymEquipmentPageState extends State<GymEquipmentPage> {
  late final draft = {...widget.excluded};
  bool saving = false;
  Future<void> save() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await widget.store.saveExcluded(draft);
      if (!mounted) return;
      setState(() => saving = false);
      Navigator.pop(context, draft);
    } catch (_) {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('器械未能保存，请重试')));
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('可用器械'),
        actions: [
          TextButton(onPressed: saving ? null : save, child: const Text('保存')),
        ],
      ),
      body: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('勾选健身房里有的器械，今日训练会据此推荐动作。'),
          ),
          for (final item in [...widget.custom, ...gymItems])
            CheckboxListTile(
              secondary: Builder(
                builder: (_) {
                  final id = gymItemImages[item];
                  return SizedBox(
                    width: 46,
                    child: id == null
                        ? const Icon(Icons.fitness_center_outlined)
                        : equipmentArtwork(
                            context,
                            'assets/equipment-clay/list/$id.webp',
                            fit: null,
                          ),
                  );
                },
              ),
              title: Text(item),
              value: !draft.contains(item),
              onChanged: saving
                  ? null
                  : (enabled) => setState(() {
                      if (enabled == true) {
                        draft.remove(item);
                      } else {
                        draft.add(item);
                      }
                    }),
            ),
        ],
      ),
    ),
  );
}
