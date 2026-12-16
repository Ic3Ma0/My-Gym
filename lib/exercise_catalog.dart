const legacyBench = '卧推（未细分）';

class Exercise {
  const Exercise(
    this.name,
    this.region,
    this.equipment, [
    this.aliases = const [],
  ]);
  final String name, region, equipment;
  final List<String> aliases;

  // 首次速记的可调录入值，不是训练处方。
  double get presetKg => switch (equipment) {
    '杠铃' => 20,
    '哑铃' || '固定器械' || '绳索' => 5,
    _ => 0,
  };
}

// 指导页的浏览分类比速记中的「部位」更细，不改变原有记录或筛选。
enum GuideCategory {
  chest('胸'),
  back('背'),
  legs('腿'),
  glutes('臀'),
  shoulders('肩'),
  biceps('二头'),
  triceps('三头'),
  abs('腹');

  const GuideCategory(this.label);
  final String label;
}

GuideCategory? guideCategory(Exercise e) => switch ((e.region, e.name)) {
  ('胸部', _) => GuideCategory.chest,
  ('背部', _) => GuideCategory.back,
  ('腿臀', '杠铃臀推' || '器械臀推' || '坐姿髋外展' || '器械后踢腿') => GuideCategory.glutes,
  ('腿臀', _) => GuideCategory.legs,
  ('肩部', _) => GuideCategory.shoulders,
  ('核心', _) => GuideCategory.abs,
  ('手臂', '杠铃弯举' || '哑铃弯举' || '曲杆弯举' || '牧师凳弯举') => GuideCategory.biceps,
  ('手臂', '绳索下压' || '哑铃过顶臂屈伸' || '坐姿器械臂屈伸') => GuideCategory.triceps,
  _ => null,
};

const catalog = [
  Exercise('平板杠铃卧推', '胸部', '杠铃', ['杠铃平板卧推', 'flat barbell bench press']),
  Exercise('上斜杠铃卧推', '胸部', '杠铃', ['杠铃上斜卧推', 'incline barbell bench press']),
  Exercise('平板哑铃卧推', '胸部', '哑铃', ['哑铃平板卧推', 'flat dumbbell bench press']),
  Exercise('上斜哑铃卧推', '胸部', '哑铃', ['哑铃上斜卧推', 'incline dumbbell bench press']),
  Exercise('坐姿器械推胸', '胸部', '固定器械', ['坐姿推胸']),
  Exercise('上斜器械推胸', '胸部', '固定器械'),
  Exercise('蝴蝶机夹胸', '胸部', '固定器械'),
  Exercise('绳索夹胸', '胸部', '绳索'),
  Exercise('俯卧撑', '胸部', '自重'),
  Exercise('杠铃俯身划船', '背部', '杠铃'),
  Exercise('单臂哑铃划船', '背部', '哑铃'),
  Exercise('坐姿绳索划船', '背部', '绳索'),
  Exercise('器械高位划船', '背部', '固定器械'),
  Exercise('高位下拉', '背部', '绳索'),
  Exercise('引体向上', '背部', '自重'),
  Exercise('辅助引体向上', '背部', '固定器械'),
  Exercise('杠铃深蹲', '腿臀', '杠铃'),
  Exercise('杠铃罗马尼亚硬拉', '腿臀', '杠铃'),
  Exercise('杠铃臀推', '腿臀', '杠铃'),
  Exercise('哑铃弓步蹲', '腿臀', '哑铃'),
  Exercise('哈克深蹲', '腿臀', '固定器械'),
  Exercise('器械腿举', '腿臀', '固定器械'),
  Exercise('坐姿腿屈伸', '腿臀', '固定器械'),
  Exercise('俯卧腿弯举', '腿臀', '固定器械'),
  Exercise('徒手深蹲', '腿臀', '自重'),
  Exercise('站姿杠铃推举', '肩部', '杠铃'),
  Exercise('坐姿哑铃推举', '肩部', '哑铃'),
  Exercise('哑铃侧平举', '肩部', '哑铃'),
  Exercise('绳索面拉', '肩部', '绳索'),
  Exercise('器械推肩', '肩部', '固定器械'),
  Exercise('杠铃弯举', '手臂', '杠铃'),
  Exercise('哑铃弯举', '手臂', '哑铃'),
  Exercise('绳索下压', '手臂', '绳索'),
  Exercise('哑铃过顶臂屈伸', '手臂', '哑铃'),
  Exercise('卷腹', '核心', '自重'),
  Exercise('悬垂举腿', '核心', '自重'),
  Exercise('跪姿绳索卷腹', '核心', '绳索'),
  Exercise('器械卷腹', '核心', '固定器械'),
  Exercise('壶铃高脚杯深蹲', '腿臀', '壶铃'),
  Exercise('六角杠硬拉', '腿臀', '六角杠'),
  Exercise('地雷架推举', '肩部', '地雷架'),
  Exercise('曲杆弯举', '手臂', '曲杆杠铃'),
  Exercise('器械臀推', '腿臀', '固定器械'),
  Exercise('坐姿提踵', '腿臀', '固定器械'),
  Exercise('牧师凳弯举', '手臂', '固定器械'),
  Exercise('史密斯深蹲', '腿臀', '固定器械'),
  Exercise('坐姿髋外展', '腿臀', '固定器械'),
  Exercise('坐姿腿弯举', '腿臀', '固定器械'),
  Exercise('器械反向飞鸟', '肩部', '固定器械'),
  Exercise('器械后踢腿', '腿臀', '固定器械'),
  Exercise('坐姿背伸', '背部', '固定器械'),
  Exercise('钟摆深蹲', '腿臀', '固定器械'),
  Exercise('坐姿器械臂屈伸', '手臂', '固定器械'),
  Exercise('胸托 T 杠划船', '背部', '固定器械'),
  Exercise('站姿提踵', '腿臀', '固定器械'),
];

String _key(String s) => s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
String exerciseName(String input) {
  final key = _key(input);
  if (key == '卧推' || key == 'bench press' || key == legacyBench) {
    return legacyBench;
  }
  for (final e in catalog) {
    if (e.aliases.any((a) => _key(a) == key)) return e.name;
  }
  return input.trim();
}

bool sameExerciseName(String a, String b) => _key(a) == _key(b);

bool perDumbbell(String name) =>
    catalog.any((e) => e.name == name && e.equipment == '哑铃');

List<Exercise> exerciseChoices(
  Iterable<String> history, {
  Iterable<Exercise> machines = const [],
}) {
  final seen = catalog.map((e) => _key(e.name)).toSet();
  return [
    ...catalog,
    for (final machine in machines)
      if (seen.add(_key(machine.name))) machine,
    for (final n in history.map(exerciseName))
      if (seen.add(_key(n)))
        n == legacyBench
            ? const Exercise(legacyBench, '胸部', '未分类', ['bench press'])
            : Exercise(n, '未分类', '未分类'),
  ];
}

bool matchesExercise(
  Exercise e,
  String search,
  String? region,
  String? equipment,
) {
  final q = _key(search);
  return (region == null || region == e.region) &&
      (equipment == null || equipment == e.equipment) &&
      [e.name, ...e.aliases].any((n) => _key(n).contains(q));
}
