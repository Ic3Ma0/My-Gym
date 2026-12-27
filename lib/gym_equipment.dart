import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'exercise_catalog.dart';
import 'local_directory.dart';
import 'workout.dart';

// Each exercise needs all listed items. Floor also supports bodyweight moves.
const _machines = {
  '壶铃高脚杯深蹲': ('壶铃', 'kettlebell-swing'),
  '六角杠硬拉': ('六角杠', 'trap-bar-deadlift'),
  '地雷架推举': ('地雷架', 'landmine'),
  '曲杆弯举': ('曲杆杠铃', 'ez-bar-curl'),
  '器械臀推': ('臀推机', 'hip-thrust'),
  '坐姿提踵': ('坐姿提踵机', 'seated-calf-raise'),
  '牧师凳弯举': ('牧师凳弯举机', 'preacher-curl'),
  '史密斯深蹲': ('史密斯机', 'smith-squat'),
  '坐姿髋外展': ('坐姿髋外展机', 'hip-abduction'),
  '坐姿腿弯举': ('坐姿腿弯举机', 'seated-leg-curl'),
  '器械反向飞鸟': ('反向飞鸟机', 'rear-delt-fly'),
  '器械后踢腿': ('后踢腿机', 'glute-kickback'),
  '坐姿背伸': ('坐姿背伸机', 'back-extension'),
  '钟摆深蹲': ('钟摆深蹲机', 'pendulum-squat'),
  '坐姿器械臂屈伸': ('坐姿臂屈伸机', 'seated-dip'),
  '胸托 T 杠划船': ('胸托 T 杠划船机', 't-bar-row'),
  '站姿提踵': ('站姿提踵机', 'standing-calf-raise'),

  '坐姿器械推胸': ('坐姿推胸机', 'chest-press'),
  '上斜器械推胸': ('上斜推胸机', 'incline-press'),
  '蝴蝶机夹胸': ('蝴蝶机', 'pec-fly'),
  '器械高位划船': ('高位划船机', 'high-row'),
  '高位下拉': ('高位下拉机', 'lat-pulldown'),
  '辅助引体向上': ('辅助引体机', 'assisted-pull-up'),
  '哈克深蹲': ('哈克深蹲机', 'hack-squat'),
  '器械腿举': ('腿举机', 'leg-press'),
  '坐姿腿屈伸': ('坐姿腿屈伸机', 'leg-extension'),
  '俯卧腿弯举': ('俯卧腿弯举机', 'lying-leg-curl'),
  '器械推肩': ('坐姿推肩机', 'shoulder-press'),
  '器械卷腹': ('坐姿卷腹机', 'ab-crunch'),
  '坐姿绳索划船': ('坐姿划船机', 'seated-row'),
};

List<String> requiredEquipment(Exercise e) {
  if (e.expanded) return e.equipmentSet.where((v) => v != '自重').toList();
  final machine = _machines[e.name];
  if (machine != null) return [machine.$1];
  if (e.name == '引体向上' || e.name == '悬垂举腿') return ['单杠'];
  return [
    if (e.equipment != '自重') e.equipment,
    if (e.name.contains('卧推') ||
        e.name == '杠铃臀推' ||
        e.name == '单臂哑铃划船' ||
        e.name == '坐姿哑铃推举')
      '训练凳',
    if (e.name == '杠铃深蹲' || e.name.contains('杠铃卧推')) '杠铃架',
  ];
}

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
  for (final (name, image) in _machines.values) name: image,
  '哑铃': 'dumbbell-curl',
  '杠铃': 'barbell',
  '绳索': 'cable-fly',
  '训练凳': 'flat-bench',
  '杠铃架': 'squat-rack',
  '单杠': 'pull-up-bar',
};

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
                        : Image.asset('assets/equipment-clay/list/$id.webp'),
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
