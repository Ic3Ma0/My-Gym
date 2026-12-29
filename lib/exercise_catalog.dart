part 'expanded_catalog.dart';
part 'exercise_equipment.dart';
part 'exercise_families.dart';

const legacyBench = '卧推（未细分）';

enum Difficulty { beginner, intermediate, advanced }

enum ForceType { push, pull }

class ExerciseDetails {
  const ExerciseDetails(
    this.primaryMuscle,
    this.movementPattern, {
    this.unit = '次',
    this.secondaryMuscles = const {},
    this.additionalEquipment = const {},
    this.difficulty,
    this.isCompound,
    this.forceType,
    this.isUnilateral,
  });
  final String primaryMuscle, movementPattern, unit;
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

  bool get expanded => stableId != null && !originalNames.contains(name);
  String get unit => details?.unit ?? '次';
  bool get supportsLoad =>
      (unit == '次' && !_unloadedPullUps.contains(stableId)) ||
      const {'杠铃', '哑铃', '壶铃', '六角杠', '杠铃片', '雪橇'}.contains(equipment);

  bool get requiresPositiveLoad =>
      stableId == 'builtin.016' || stableId == 'builtin.503';
  String get loadLabel => switch (stableId) {
    'builtin.016' => '辅助重量',
    'builtin.503' => '额外负重',
    _ => equipment == '哑铃' ? '单只重量' : '重量',
  };

  // 首次速记的可调录入值，不是训练处方。
  double get presetKg => unit != '次'
      ? 0
      : stableId == 'builtin.503'
      ? 5
      : switch (equipment) {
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
  abs('腹'),
  forearms('前臂'),
  neck('颈部'),
  cardio('有氧');

  const GuideCategory(this.label);
  final String label;
}

GuideCategory? guideCategory(Exercise e) => switch ((e.region, e.name)) {
  ('胸部', _) => GuideCategory.chest,
  ('背部', _) => GuideCategory.back,
  ('腿臀', '杠铃臀推' || '器械臀推' || '坐姿髋外展' || '器械后踢腿') => GuideCategory.glutes,
  ('肩部', _) => GuideCategory.shoulders,
  ('核心', _) => GuideCategory.abs,
  ('前臂', _) => GuideCategory.forearms,
  ('颈部', _) => GuideCategory.neck,
  ('有氧', _) => GuideCategory.cardio,
  ('腿臀', _)
      when e.details?.primaryMuscle == '臀大肌' ||
          e.details?.primaryMuscle == '髋外展肌群' =>
    GuideCategory.glutes,
  ('腿臀', _) => GuideCategory.legs,
  ('手臂', _) when e.details?.primaryMuscle == '肱二头肌' => GuideCategory.biceps,
  ('手臂', _) when e.details?.primaryMuscle == '肱三头肌' => GuideCategory.triceps,
  ('手臂', '杠铃弯举' || '哑铃弯举' || '曲杆弯举' || '牧师凳弯举') => GuideCategory.biceps,
  ('手臂', '绳索下压' || '哑铃过顶臂屈伸' || '坐姿器械臂屈伸') => GuideCategory.triceps,
  _ => null,
};

/// 迁移约定：重排或更名保留原 ID，旧名称加入 aliases，退役 ID 不复用。
/// 旧记录与计划继续按名称读写，扩展动作新组附带 ID，用于识别记录单位。
const originalCatalog = [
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

const catalog = [...originalCatalog, ...expandedCatalog];
final originalNames = originalCatalog.map((e) => e.name).toSet();
const _builtinSuffix = '（内置）';
final _builtinEnding = RegExp(r'（内置(?: [2-9]| [1-9][0-9]+)?）$');

Exercise? catalogEntry(String name) {
  final direct = _byName[name];
  if (direct != null || !name.endsWith('）')) return direct;
  final base = _byName[name.replaceFirst(_builtinEnding, '')];
  if (base == null || !base.expanded) return null;
  return Exercise._(
    base.stableId!,
    name,
    base.region,
    base.equipment,
    base.details,
    base.aliases,
  );
}

String sourceName(String name) {
  final id = catalogEntry(name)?.stableId;
  return _byId[id]?.name ?? name;
}

Exercise _availableLabel(Exercise e, Set<String> personal) {
  var name = e.name + _builtinSuffix;
  for (int n = 2; personal.contains(_key(name)); n++) {
    name = '${e.name}（内置 $n）';
  }
  return catalogEntry(name)!;
}

String measureLabel(String unit) => switch (unit) {
  '秒' => '时长（秒）',
  '米' || '厘米' => '距离（$unit）',
  '度' => '角度（度）',
  _ => '次数',
};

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
    _byId[id] ?? catalogEntry(exerciseName(name)) ?? _byAlias[_key(name)];

String exerciseName(String input) {
  final key = _key(input);
  if (key == '卧推' || key == 'bench press' || key == legacyBench) {
    return legacyBench;
  }
  // New search synonyms may already be names of personal machines.
  final alias = _byAlias[key];
  return alias != null && originalNames.contains(alias.name)
      ? alias.name
      : input.trim();
}

bool sameExerciseName(String a, String b) => _key(a) == _key(b);

// Only the machine records assistance. Band and foot assistance use reps.
const _unloadedPullUps = {
  'builtin.015',
  'builtin.500',
  'builtin.501',
  'builtin.502',
  'builtin.504',
  'builtin.505',
  'builtin.507',
};
bool isBodyweightPullUp(String name) =>
    _unloadedPullUps.contains(catalogEntry(name)?.stableId);
bool isAssistedPullUp(String name) =>
    catalogEntry(name)?.stableId == 'builtin.016';
bool isWeightedPullUp(String name) =>
    catalogEntry(name)?.stableId == 'builtin.503';

bool perDumbbell(String name) => catalogEntry(name)?.equipment == '哑铃';

List<Exercise> exerciseChoices(
  Iterable<String> history, {
  Iterable<Exercise> machines = const [],
}) {
  final personal = machines.map((e) => _key(e.name)).toSet();
  final choices = [
    for (final e in catalog)
      if (personal.contains(_key(e.name)) && e.expanded)
        _availableLabel(e, personal)
      else
        e,
  ];
  final seen = choices.map((e) => _key(e.name)).toSet();
  return [
    ...choices,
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
  return (region == null || region == e.region) &&
      (equipment == null || exerciseFilters(e).contains(equipment)) &&
      matchesExerciseSearch(e, search);
}
