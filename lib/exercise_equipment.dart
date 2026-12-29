part of 'exercise_catalog.dart';

// Each exercise needs all listed items. Floor also supports bodyweight moves.
const exerciseMachines = {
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
  final machine = exerciseMachines[e.name];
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

// Keep both broad catalog filters (固定器械) and specific equipment (高位下拉机).
Set<String> exerciseFilters(Exercise e) => {
  ...e.equipmentSet,
  if (e.stableId != null) ...requiredEquipment(e),
  if (e.stableId == 'builtin.479' || e.stableId == 'builtin.482') '坐姿划船机',
};

// List general categories before specific machines to keep the menu navigable.
Set<String> equipmentFilters(Iterable<Exercise> choices) => {
  for (final e in choices) e.equipment,
  for (final e in choices) ...exerciseFilters(e),
};
