part of 'exercise_catalog.dart';

/// 只合并选择入口。记组、历史和进展仍使用用户选中的具体动作。
class ExerciseFamily {
  const ExerciseFamily._(this.title, this.members, this.preferred);

  final String title;
  final List<Exercise> members;
  final Exercise preferred;
}

// 数字是 builtin.NNN 的固定后缀，不是目录下标。顺序决定首次选择和变式列表。
const _familyIds = {
  '高位下拉': [14, 513, 514, 515, 516],
  '引体向上': [15, 16, 503, 500, 501, 502, 504, 505, 507],
  '坐姿划船': [12, 479, 482],
  '杠铃划船': [10, 450, 452, 453, 456, 454],
  '哑铃划船': [11, 457, 469, 470],
  '器械划船': [13, 489, 490, 491, 493],
  '俯卧撑': [
    9,
    285,
    286,
    287,
    288,
    289,
    290,
    291,
    292,
    293,
    294,
    295,
    296,
    297,
    300,
    301,
    644,
    647,
  ],
  '杠铃卧推': [1, 2, 245, 246, 247, 249, 250],
  '哑铃卧推': [3, 4, 259, 260, 261, 263],
  '史密斯卧推': [251, 252, 253, 254],
  '壶铃卧推': [264, 265],
  '绳索卧推': [272, 273, 274],
  '器械推胸': [5, 6, 308],
  '哑铃飞鸟': [267, 268, 269, 270, 351, 360, 361, 362],
  '绳索夹胸': [8, 314, 315, 316],
  '杠铃深蹲': [17, 58, 60, 59, 61, 80],
  '哑铃深蹲': [67, 68, 72, 69, 71, 70, 76],
  '腿举': [22, 128, 129, 130],
  '罗马尼亚硬拉': [18, 156, 157, 158, 160, 161, 164, 165, 166, 167, 168, 176, 189],
  '杠铃硬拉': [149, 151, 152, 153, 155],
  '臀桥': [190, 191, 192, 193, 194, 202],
  '臀推': [19, 43, 196, 197, 198, 199, 200, 201],
  '提踵': [44, 55, 83, 131, 230, 231, 232, 236, 237, 238, 240],
  '直立划船': [366, 367, 368, 369, 370, 371],
  '反向划船': [475, 621],
  '直臂下拉': [522, 523],
  '侧平举': [28, 342, 344, 345, 346, 347, 348, 349, 350, 352, 553],
  '哑铃推举': [27, 325, 327, 328, 329, 330],
  '杠铃推举': [26, 320, 321],
  '弯举': [31, 32, 42, 45, 396, 397, 401],
  '农夫行走': [182, 183, 184],
  '绳索下压': [33, 426, 427, 429],
  '仰卧臂屈伸': [279, 280, 281],
  '卷腹': [35, 37, 38, 531, 532],
  '背伸': [51, 206, 207, 208, 209],
};

final _variants = {
  for (final family in _familyIds.entries)
    for (final (index, id) in family.value.indexed)
      'builtin.${id.toString().padLeft(3, '0')}': (
        title: family.key,
        index: index,
      ),
};

// 只供查找，不加入训练记录的名称解析表。
const _searchAliases = {
  'builtin.012': ['坐姿划船', '坐姿拉背', '坐姿水平划船'],
  'builtin.014': ['高位拉背', '下拉机', '背阔下拉'],
  'builtin.016': ['辅助引体', '助力引体', '助力引体机', '引体向上辅助'],
  'builtin.022': ['倒蹬', '蹬腿机'],
  'builtin.017': ['后蹲'],
  'builtin.029': ['拉脸'],
  'builtin.010': ['俯身杠铃划船'],
  'builtin.001': ['平板卧推'],
};

// 部位词匹配主练分类，不能把「胸托哑铃划船」里的「胸」当成胸部训练。
const _partNames = {
  GuideCategory.chest: {'胸', '胸部', '胸肌'},
  GuideCategory.back: {'背', '背部', '背肌'},
  GuideCategory.legs: {'腿', '腿部', '大腿', '臀腿', '腿臀'},
  GuideCategory.glutes: {'臀', '臀部', '屁股', '臀腿', '腿臀'},
  GuideCategory.shoulders: {'肩', '肩部', '肩膀'},
  GuideCategory.biceps: {'二头', '肱二头', '手臂'},
  GuideCategory.triceps: {'三头', '肱三头', '手臂'},
  GuideCategory.abs: {'腹', '腹肌', '腹部', '核心'},
  GuideCategory.forearms: {'前臂'},
  GuideCategory.neck: {'颈', '颈部', '脖子'},
  GuideCategory.cardio: {'有氧'},
};
final _partWords = _partNames.values.expand((words) => words).toSet();

bool _matchesPart(Exercise e, String word) =>
    e.region == word || (_partNames[guideCategory(e)]?.contains(word) ?? false);

final _separators = RegExp(r'[\s·•/_（）()、，,+\-]+');
final _wordBreaks = RegExp(r'[\s·•/、，,+]+');
final _chinese = RegExp(r'^[\u4e00-\u9fff]{3,21}$');
String _compact(String input) {
  final text = input.toLowerCase().replaceAll(_separators, '');
  // 自建名称可以只包含符号，这种输入不能当成空搜索。
  return text.isEmpty ? input.trim() : text;
}

final _terms = Expando<List<String>>();

List<String> _searchTerms(Exercise e) {
  final id = e.stableId;
  final gear = exerciseFilters(e);
  return <String>[
    e.name,
    ...e.aliases,
    if (id != null) ...?expandedSearch[exerciseById(id)!.name],
    ...?_searchAliases[id],
    if (_variants[id] case final variant?) variant.title,
    if (e.region == '腿臀')
      guideCategory(e) == GuideCategory.glutes ? '臀部' : '腿部'
    else
      e.region,
    if (guideCategory(e) case final category?) category.label,
    if (e.details case final details?) details.primaryMuscle,
    ...gear,
    if (gear.contains('绳索')) '龙门架',
    if (e.equipment.endsWith('机')) '固定器械',
  ].map(_compact).toList();
}

class _ExerciseQuery {
  _ExerciseQuery(String search)
    : text = _compact(search),
      words = search
          .trim()
          .split(_wordBreaks)
          .map(_compact)
          .where((w) => w.isNotEmpty)
          .toList();

  final String text;
  final List<String> words;

  int score(Exercise e) {
    if (text.isEmpty) return 1;
    final terms = _terms[e] ??= _searchTerms(e);
    final name = terms.first;
    // 搜组名时整组同分，例如「高位下拉」沿用上次练法。
    if (_variants[e.stableId]?.title == text) return 8;
    if (name == text) return 9;
    if (_partWords.contains(text)) {
      if (_matchesPart(e, text)) return 7;
      // 自建和未分类的旧动作仍可按原名片段查找。
      if (e.stableId != null) return 0;
    }
    if (words.length > 1 &&
        words.any((w) => _partWords.contains(w) && !_matchesPart(e, w))) {
      return 0;
    }
    if (terms.contains(text)) return 7;
    if (name.contains(text)) return 6;
    if (terms.any((t) => t.contains(text))) return 5;
    bool matches(String word) => _partWords.contains(word)
        ? _matchesPart(e, word)
        : terms.any((t) => t.contains(word));
    if (words.length > 1) return words.every(matches) ? 4 : 0;
    // 无空格的组合（如「卧推杠铃」「哑铃胸」「龙门架夹胸」）也可跨字段。
    // 只允许部位单字独立成词，避免把任意汉字拼成命中。
    if (_chinese.hasMatch(text)) {
      final reached = List.filled(text.length + 1, false)..[0] = true;
      for (var start = 0; start < text.length; start++) {
        if (!reached[start]) continue;
        for (var end = start + 1; end <= text.length; end++) {
          final word = text.substring(start, end);
          if (word.length == 1 && !_partWords.contains(word)) continue;
          if (matches(word)) reached[end] = true;
        }
      }
      if (reached.last) return 2;
    }
    return 0;
  }
}

bool matchesExerciseSearch(Exercise e, String query) =>
    query.isEmpty || _ExerciseQuery(query).score(e) > 0;

/// [choices] 已按部位和可用器械过滤，[recent] 仅传入实际记组的名称，最近在前。
/// [recentFirst] 让图墙在空搜索时也按最近训练排序，默认保持推荐顺序。
/// [includeVariants] 保留命中组内的其余可选练法，不影响首选练法的匹配。
List<ExerciseFamily> groupExercises(
  Iterable<Exercise> choices, {
  String search = '',
  Iterable<String> recent = const [],
  bool recentFirst = false,
  bool includeVariants = false,
}) {
  final query = _ExerciseQuery(search);
  final visits = <String, int>{};
  for (final name in recent) {
    visits.putIfAbsent(_key(name), () => visits.length);
  }
  final groups = <Object, List<Exercise>>{};
  final scores = <Exercise, int>{};
  for (final e in choices) {
    final score = query.score(e);
    final title = _variants[e.stableId]?.title;
    if (score == 0 && (!includeVariants || title == null)) continue;
    scores[e] = score;
    // 自建或历史名称可能等于组名，不能按标题把它并入内置组。
    final key = title ?? e;
    (groups[key] ??= []).add(e);
  }
  int last(Exercise e) =>
      visits.isEmpty ? 0 : visits[_key(e.name)] ?? visits.length;
  int position(Exercise e) => _variants[e.stableId]?.index ?? 0;
  final ranked = <({ExerciseFamily family, int score, int last, int order})>[];
  for (final members in groups.values) {
    if (members.length > 1) {
      members.sort((a, b) => position(a).compareTo(position(b)));
    }
    var preferred = members.first;
    for (final e in members.skip(1)) {
      if (scores[e]! > scores[preferred]! ||
          scores[e] == scores[preferred] && last(e) < last(preferred)) {
        preferred = e;
      }
    }
    if (scores[preferred] == 0) continue;
    final title = members.length == 1
        ? preferred.name
        : _variants[preferred.stableId]?.title ?? preferred.name;
    ranked.add((
      family: ExerciseFamily._(title, List.unmodifiable(members), preferred),
      score: scores[preferred]!,
      last: last(preferred),
      order: ranked.length,
    ));
  }
  if (query.text.isNotEmpty || (recentFirst && visits.isNotEmpty)) {
    ranked.sort((a, b) {
      final score = b.score.compareTo(a.score);
      if (score != 0) return score;
      final recency = a.last.compareTo(b.last);
      return recency != 0 ? recency : a.order.compareTo(b.order);
    });
  }
  return [for (final item in ranked) item.family];
}
