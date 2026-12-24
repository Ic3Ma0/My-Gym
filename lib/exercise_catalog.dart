const legacyBench = '卧推（未细分）';

enum Difficulty { beginner, intermediate, advanced }

enum ForceType { push, pull }

class ExerciseDetails {
  const ExerciseDetails(
    this.primaryMuscle,
    this.movementPattern, {
    this.secondaryMuscles = const {},
    this.additionalEquipment = const {},
    this.difficulty,
    this.isCompound,
    this.forceType,
    this.isUnilateral,
  });
  final String primaryMuscle, movementPattern;
  final Set<String> secondaryMuscles, additionalEquipment;
  final Difficulty? difficulty;
  final bool? isCompound, isUnilateral;
  final ForceType? forceType;
}

class Exercise {
  const Exercise(
    this.name,
    this.region,
    this.equipment, [
    this.aliases = const [],
  ]) : stableId = null,
       details = null;
  const Exercise._(
    String id,
    this.name,
    this.region,
    this.equipment,
    this.details, [
    this.aliases = const [],
  ]) : stableId = id;
  final String? stableId;
  final ExerciseDetails? details;
  Set<String> get equipmentSet =>
      Set.unmodifiable({equipment, ...?details?.additionalEquipment});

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

/// 迁移约定：重排或更名保留原 ID，旧名称加入 aliases，退役 ID 不复用。
/// 记录、计划、备份仍读写名称，不回填 ID；自定义动作和未细分卧推没有内置 ID。
const catalog = [
  Exercise._(
    'builtin.001',
    '平板杠铃卧推',
    '胸部',
    '杠铃',
    ExerciseDetails(
      '胸大肌',
      '卧推',
      secondaryMuscles: {'肱三头肌', '三角肌前束'},
      additionalEquipment: {'训练凳'},
      difficulty: Difficulty.intermediate,
      isCompound: true,
      forceType: ForceType.push,
    ),
    ['杠铃平板卧推', 'flat barbell bench press'],
  ),
  Exercise._(
    'builtin.002',
    '上斜杠铃卧推',
    '胸部',
    '杠铃',
    ExerciseDetails(
      '胸大肌',
      '卧推',
      secondaryMuscles: {'肱三头肌', '三角肌前束'},
      additionalEquipment: {'训练凳'},
      difficulty: Difficulty.intermediate,
      isCompound: true,
      forceType: ForceType.push,
    ),
    ['杠铃上斜卧推', 'incline barbell bench press'],
  ),
  Exercise._(
    'builtin.003',
    '平板哑铃卧推',
    '胸部',
    '哑铃',
    ExerciseDetails(
      '胸大肌',
      '卧推',
      secondaryMuscles: {'肱三头肌', '三角肌前束'},
      additionalEquipment: {'训练凳'},
      difficulty: Difficulty.intermediate,
      isCompound: true,
      forceType: ForceType.push,
    ),
    ['哑铃平板卧推', 'flat dumbbell bench press'],
  ),
  Exercise._(
    'builtin.004',
    '上斜哑铃卧推',
    '胸部',
    '哑铃',
    ExerciseDetails(
      '胸大肌',
      '卧推',
      secondaryMuscles: {'肱三头肌', '三角肌前束'},
      additionalEquipment: {'训练凳'},
      difficulty: Difficulty.intermediate,
      isCompound: true,
      forceType: ForceType.push,
    ),
    ['哑铃上斜卧推', 'incline dumbbell bench press'],
  ),
  Exercise._(
    'builtin.005',
    '坐姿器械推胸',
    '胸部',
    '固定器械',
    ExerciseDetails(
      '胸大肌',
      '推胸',
      secondaryMuscles: {'肱三头肌', '三角肌前束'},
      difficulty: Difficulty.beginner,
      isCompound: true,
      forceType: ForceType.push,
    ),
    ['坐姿推胸'],
  ),
  Exercise._(
    'builtin.006',
    '上斜器械推胸',
    '胸部',
    '固定器械',
    ExerciseDetails(
      '胸大肌',
      '推胸',
      secondaryMuscles: {'肱三头肌', '三角肌前束'},
      difficulty: Difficulty.beginner,
      isCompound: true,
      forceType: ForceType.push,
    ),
  ),
  Exercise._(
    'builtin.007',
    '蝴蝶机夹胸',
    '胸部',
    '固定器械',
    ExerciseDetails('胸大肌', '水平内收', isCompound: false),
  ),
  Exercise._(
    'builtin.008',
    '绳索夹胸',
    '胸部',
    '绳索',
    ExerciseDetails('胸大肌', '水平内收', isCompound: false),
  ),
  Exercise._(
    'builtin.009',
    '俯卧撑',
    '胸部',
    '自重',
    ExerciseDetails(
      '胸大肌',
      '水平推',
      secondaryMuscles: {'肱三头肌', '三角肌前束'},
      isCompound: true,
      forceType: ForceType.push,
    ),
  ),
  Exercise._(
    'builtin.010',
    '杠铃俯身划船',
    '背部',
    '杠铃',
    ExerciseDetails(
      '上背部肌群',
      '水平拉',
      secondaryMuscles: {'肱二头肌'},
      difficulty: Difficulty.intermediate,
      isCompound: true,
      forceType: ForceType.pull,
    ),
  ),
  Exercise._(
    'builtin.011',
    '单臂哑铃划船',
    '背部',
    '哑铃',
    ExerciseDetails(
      '上背部肌群',
      '水平拉',
      secondaryMuscles: {'肱二头肌'},
      difficulty: Difficulty.intermediate,
      isUnilateral: true,
      isCompound: true,
      forceType: ForceType.pull,
    ),
  ),
  Exercise._(
    'builtin.012',
    '坐姿绳索划船',
    '背部',
    '绳索',
    ExerciseDetails(
      '上背部肌群',
      '水平拉',
      secondaryMuscles: {'肱二头肌'},
      isCompound: true,
      forceType: ForceType.pull,
    ),
  ),
  Exercise._(
    'builtin.013',
    '器械高位划船',
    '背部',
    '固定器械',
    ExerciseDetails(
      '上背部肌群',
      '水平拉',
      secondaryMuscles: {'肱二头肌'},
      isCompound: true,
      forceType: ForceType.pull,
    ),
  ),
  Exercise._(
    'builtin.014',
    '高位下拉',
    '背部',
    '绳索',
    ExerciseDetails(
      '背阔肌',
      '垂直拉',
      secondaryMuscles: {'肱二头肌'},
      isCompound: true,
      forceType: ForceType.pull,
    ),
  ),
  Exercise._(
    'builtin.015',
    '引体向上',
    '背部',
    '自重',
    ExerciseDetails(
      '背阔肌',
      '垂直拉',
      secondaryMuscles: {'肱二头肌'},
      difficulty: Difficulty.advanced,
      isCompound: true,
      forceType: ForceType.pull,
    ),
  ),
  Exercise._(
    'builtin.016',
    '辅助引体向上',
    '背部',
    '固定器械',
    ExerciseDetails(
      '背阔肌',
      '垂直拉',
      secondaryMuscles: {'肱二头肌'},
      isCompound: true,
      forceType: ForceType.pull,
    ),
  ),
  Exercise._(
    'builtin.017',
    '杠铃深蹲',
    '腿臀',
    '杠铃',
    ExerciseDetails(
      '臀肌',
      '深蹲',
      difficulty: Difficulty.intermediate,
      isCompound: true,
      forceType: ForceType.push,
    ),
  ),
  Exercise._(
    'builtin.018',
    '杠铃罗马尼亚硬拉',
    '腿臀',
    '杠铃',
    ExerciseDetails(
      '臀肌',
      '髋铰链',
      difficulty: Difficulty.intermediate,
      isCompound: true,
      forceType: ForceType.pull,
    ),
  ),
  Exercise._('builtin.019', '杠铃臀推', '腿臀', '杠铃', ExerciseDetails('臀大肌', '髋伸')),
  Exercise._(
    'builtin.020',
    '哑铃弓步蹲',
    '腿臀',
    '哑铃',
    ExerciseDetails(
      '臀肌',
      '弓步',
      isUnilateral: true,
      isCompound: true,
      forceType: ForceType.push,
    ),
  ),
  Exercise._(
    'builtin.021',
    '哈克深蹲',
    '腿臀',
    '固定器械',
    ExerciseDetails('臀肌', '深蹲', isCompound: true, forceType: ForceType.push),
  ),
  Exercise._(
    'builtin.022',
    '器械腿举',
    '腿臀',
    '固定器械',
    ExerciseDetails('臀肌', '腿举', isCompound: true, forceType: ForceType.push),
  ),
  Exercise._(
    'builtin.023',
    '坐姿腿屈伸',
    '腿臀',
    '固定器械',
    ExerciseDetails('股四头肌', '膝伸', isCompound: false, forceType: ForceType.push),
  ),
  Exercise._(
    'builtin.024',
    '俯卧腿弯举',
    '腿臀',
    '固定器械',
    ExerciseDetails('腘绳肌', '膝屈', isCompound: false, forceType: ForceType.pull),
  ),
  Exercise._(
    'builtin.025',
    '徒手深蹲',
    '腿臀',
    '自重',
    ExerciseDetails(
      '股四头肌、臀大肌',
      '深蹲',
      difficulty: Difficulty.beginner,
      isCompound: true,
      forceType: ForceType.push,
    ),
  ),
  Exercise._(
    'builtin.026',
    '站姿杠铃推举',
    '肩部',
    '杠铃',
    ExerciseDetails('三角肌', '垂直推', isCompound: true, forceType: ForceType.push),
  ),
  Exercise._(
    'builtin.027',
    '坐姿哑铃推举',
    '肩部',
    '哑铃',
    ExerciseDetails('三角肌', '垂直推', isCompound: true, forceType: ForceType.push),
  ),
  Exercise._(
    'builtin.028',
    '哑铃侧平举',
    '肩部',
    '哑铃',
    ExerciseDetails('三角肌', '肩外展', isCompound: false),
  ),
  Exercise._(
    'builtin.029',
    '绳索面拉',
    '肩部',
    '绳索',
    ExerciseDetails(
      '三角肌后束、上背部肌群',
      '水平拉',
      isCompound: true,
      forceType: ForceType.pull,
    ),
  ),
  Exercise._(
    'builtin.030',
    '器械推肩',
    '肩部',
    '固定器械',
    ExerciseDetails('三角肌', '垂直推', isCompound: true, forceType: ForceType.push),
  ),
  Exercise._(
    'builtin.031',
    '杠铃弯举',
    '手臂',
    '杠铃',
    ExerciseDetails('肱二头肌', '肘屈', isCompound: false, forceType: ForceType.pull),
  ),
  Exercise._(
    'builtin.032',
    '哑铃弯举',
    '手臂',
    '哑铃',
    ExerciseDetails('肱二头肌', '肘屈', isCompound: false, forceType: ForceType.pull),
  ),
  Exercise._(
    'builtin.033',
    '绳索下压',
    '手臂',
    '绳索',
    ExerciseDetails('肱三头肌', '肘伸', isCompound: false, forceType: ForceType.push),
  ),
  Exercise._(
    'builtin.034',
    '哑铃过顶臂屈伸',
    '手臂',
    '哑铃',
    ExerciseDetails('肱三头肌', '肘伸', isCompound: false, forceType: ForceType.push),
  ),
  Exercise._('builtin.035', '卷腹', '核心', '自重', ExerciseDetails('腹肌', '躯干屈曲')),
  Exercise._('builtin.036', '悬垂举腿', '核心', '自重', ExerciseDetails('腹肌', '髋屈')),
  Exercise._(
    'builtin.037',
    '跪姿绳索卷腹',
    '核心',
    '绳索',
    ExerciseDetails('腹肌', '躯干屈曲'),
  ),
  Exercise._(
    'builtin.038',
    '器械卷腹',
    '核心',
    '固定器械',
    ExerciseDetails('腹肌', '躯干屈曲'),
  ),
  Exercise._(
    'builtin.039',
    '壶铃高脚杯深蹲',
    '腿臀',
    '壶铃',
    ExerciseDetails('股四头肌', '深蹲', isCompound: true, forceType: ForceType.push),
  ),
  Exercise._(
    'builtin.040',
    '六角杠硬拉',
    '腿臀',
    '六角杠',
    ExerciseDetails(
      '臀大肌、股四头肌',
      '髋铰链',
      isCompound: true,
      forceType: ForceType.pull,
    ),
  ),
  Exercise._(
    'builtin.041',
    '地雷架推举',
    '肩部',
    '地雷架',
    ExerciseDetails(
      '三角肌前束',
      '斜向推',
      isCompound: true,
      forceType: ForceType.push,
    ),
  ),
  Exercise._(
    'builtin.042',
    '曲杆弯举',
    '手臂',
    '曲杆杠铃',
    ExerciseDetails('肱二头肌', '肘屈', isCompound: false, forceType: ForceType.pull),
  ),
  Exercise._('builtin.043', '器械臀推', '腿臀', '固定器械', ExerciseDetails('臀大肌', '髋伸')),
  Exercise._(
    'builtin.044',
    '坐姿提踵',
    '腿臀',
    '固定器械',
    ExerciseDetails('比目鱼肌', '跖屈', isCompound: false, forceType: ForceType.push),
  ),
  Exercise._(
    'builtin.045',
    '牧师凳弯举',
    '手臂',
    '固定器械',
    ExerciseDetails('肱二头肌', '肘屈', isCompound: false, forceType: ForceType.pull),
  ),
  Exercise._(
    'builtin.046',
    '史密斯深蹲',
    '腿臀',
    '固定器械',
    ExerciseDetails('股四头肌', '深蹲', isCompound: true, forceType: ForceType.push),
  ),
  Exercise._(
    'builtin.047',
    '坐姿髋外展',
    '腿臀',
    '固定器械',
    ExerciseDetails('臀中肌', '髋外展', isCompound: false),
  ),
  Exercise._(
    'builtin.048',
    '坐姿腿弯举',
    '腿臀',
    '固定器械',
    ExerciseDetails('腘绳肌', '膝屈', isCompound: false, forceType: ForceType.pull),
  ),
  Exercise._(
    'builtin.049',
    '器械反向飞鸟',
    '肩部',
    '固定器械',
    ExerciseDetails('三角肌后束', '水平外展', isCompound: false),
  ),
  Exercise._(
    'builtin.050',
    '器械后踢腿',
    '腿臀',
    '固定器械',
    ExerciseDetails('臀大肌', '髋伸', isUnilateral: true, isCompound: false),
  ),
  Exercise._(
    'builtin.051',
    '坐姿背伸',
    '背部',
    '固定器械',
    ExerciseDetails('竖脊肌', '躯干伸展'),
  ),
  Exercise._(
    'builtin.052',
    '钟摆深蹲',
    '腿臀',
    '固定器械',
    ExerciseDetails('股四头肌', '深蹲', isCompound: true, forceType: ForceType.push),
  ),
  Exercise._(
    'builtin.053',
    '坐姿器械臂屈伸',
    '手臂',
    '固定器械',
    ExerciseDetails('肱三头肌', '肘伸', isCompound: false, forceType: ForceType.push),
  ),
  Exercise._(
    'builtin.054',
    '胸托 T 杠划船',
    '背部',
    '固定器械',
    ExerciseDetails(
      '背阔肌',
      '水平拉',
      secondaryMuscles: {'肱二头肌'},
      isCompound: true,
      forceType: ForceType.pull,
    ),
  ),
  Exercise._(
    'builtin.055',
    '站姿提踵',
    '腿臀',
    '固定器械',
    ExerciseDetails('腓肠肌', '跖屈', isCompound: false, forceType: ForceType.push),
  ),
];

String _key(String s) => s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

final _byId = {for (final e in catalog) e.stableId!: e};
final _byName = {for (final e in catalog) e.name: e};
final _byAlias = {
  for (final e in catalog)
    for (final a in e.aliases) _key(a): e,
};

Exercise? exerciseById(String id) => _byId[id];

/// 仅显式的 ID 字段按 ID 查找，避免吞掉同名自定义动作。
Exercise? resolveExercise(String name, {String? id}) =>
    _byId[id] ?? _byName[exerciseName(name)];

String exerciseName(String input) {
  final key = _key(input);
  if (key == '卧推' || key == 'bench press' || key == legacyBench) {
    return legacyBench;
  }
  return _byAlias[key]?.name ?? input.trim();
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
