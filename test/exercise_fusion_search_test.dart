import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/exercise_catalog.dart';

void main() {
  test('组合检索按主练部位筛选，胸托划船仍能按动作名找到', () {
    final row = catalogEntry('胸托哑铃划船')!;
    final chest = catalog.where((e) => matchesExercise(e, '', '胸部', '哑铃'));
    for (final q in ['哑铃 胸', '胸部，哑铃', '哑铃+胸肌', '胸、哑铃', '胸哑铃', '哑铃胸']) {
      final rows = groupExercises(catalog, search: q);
      expect(rows.expand((r) => r.members), unorderedEquals(chest), reason: q);
      expect(matchesExerciseSearch(row, q), isFalse, reason: q);
    }
    expect(matchesExerciseSearch(row, '哑铃 背'), isTrue);
    expect(matchesExerciseSearch(row, '胸托 哑铃 划船'), isTrue);
    expect(matchesExerciseSearch(row, '胸托哑铃划船'), isTrue);
    expect(groupExercises(catalog, search: '哑铃 胸 背'), isEmpty);
  });

  test('腹和核心、臀腿和各自的俗称沿用图鉴的主练分类', () {
    for (final entry in {
      '腹': {GuideCategory.abs},
      '腹部': {GuideCategory.abs},
      '腹肌': {GuideCategory.abs},
      '核心': {GuideCategory.abs},
      '臀腿': {GuideCategory.glutes, GuideCategory.legs},
      '腿臀': {GuideCategory.glutes, GuideCategory.legs},
      '大腿': {GuideCategory.legs},
      '屁股': {GuideCategory.glutes},
      '肩膀': {GuideCategory.shoulders},
      '背肌': {GuideCategory.back},
      '手臂': {GuideCategory.biceps, GuideCategory.triceps},
    }.entries) {
      final rows = groupExercises(catalog, search: entry.key);
      expect(
        rows.expand((r) => r.members),
        unorderedEquals(
          catalog.where((e) => entry.value.contains(guideCategory(e))),
        ),
        reason: entry.key,
      );
    }
  });

  test('器械、部位、肌群和中英文别名可混合输入', () {
    for (final entry in {
      '哑铃 胸部 上斜': '上斜哑铃卧推',
      '龙门架背部划船': '坐姿绳索划船',
      '固定器械 背肌': '宽握高位下拉',
      '哑铃臀腿': '哑铃弓步蹲',
      '背阔肌 高位下拉机': '高位下拉',
      '背 助力引体': '辅助引体向上',
      '肩膀 拉脸': '绳索面拉',
      '腿 RDL': '杠铃罗马尼亚硬拉',
      '背部 WIDE Grip Lat-Pulldown': '宽握高位下拉',
    }.entries) {
      final e = catalogEntry(entry.value)!;
      expect(matchesExerciseSearch(e, entry.key), isTrue, reason: entry.key);
    }
    // 搜索别名不扩大器械筛选条件。
    expect(matchesExercise(catalogEntry('宽握高位下拉')!, '', null, '固定器械'), isFalse);
  });

  test('空搜索可按最近训练排序，组内及其余推荐保持原顺序', () {
    final choices = [
      for (final name in ['杠铃深蹲', '平板杠铃卧推', '哑铃弯举', '高位下拉', '宽握高位下拉'])
        catalogEntry(name)!,
    ];
    const recent = ['旧动作', '宽握高位下拉', '平板杠铃卧推', '宽握高位下拉', '高位下拉'];
    final original = groupExercises(choices, recent: recent);
    expect(original.map((g) => g.preferred.name), [
      '杠铃深蹲',
      '平板杠铃卧推',
      '哑铃弯举',
      '宽握高位下拉',
    ]);
    final wall = groupExercises(
      choices,
      recent: recent,
      search: '  ',
      recentFirst: true,
      includeVariants: true,
    );
    expect(wall.map((g) => g.preferred.name), [
      '宽握高位下拉',
      '平板杠铃卧推',
      '杠铃深蹲',
      '哑铃弯举',
    ]);
    expect(wall.first.members.map((e) => e.name), ['高位下拉', '宽握高位下拉']);
    expect(
      groupExercises(
        catalog,
        recentFirst: true,
        includeVariants: true,
      ).map((g) => g.title),
      groupExercises(catalog).map((g) => g.title),
    );
  });

  test('明确搜索变式时只首选命中的练法，图墙仍能切到同组其他练法', () {
    const query = 'Wide Grip Lat Pulldown';
    const recent = ['窄握高位下拉', '负重引体向上'];
    final plain = groupExercises(catalog, search: query, recent: recent);
    expect(plain.single.members.single.name, '宽握高位下拉');
    final wall = groupExercises(
      catalog,
      search: query,
      recent: recent,
      recentFirst: true,
      includeVariants: true,
    );
    expect(wall.single.preferred.name, '宽握高位下拉');
    expect(wall.single.title, '高位下拉');
    expect(wall.single.members, hasLength(5));
    expect(wall.single.members.first.name, '高位下拉');
    final family = groupExercises(
      catalog,
      search: '高位下拉',
      recent: recent,
      includeVariants: true,
    );
    expect(family.first.preferred.name, '窄握高位下拉');
    expect(
      groupExercises(catalog, search: '不存在的动作', includeVariants: true),
      isEmpty,
    );
  });

  test('图墙补全变式只使用已筛选的动作，不带回隐藏器械', () {
    final available = catalog.where((e) => matchesExercise(e, '', '背部', '单杠'));
    final rows = groupExercises(
      available,
      search: 'Weighted Pull Ups',
      recent: ['引体向上'],
      includeVariants: true,
    );
    expect(rows.single.preferred.name, '负重引体向上');
    expect(rows.single.members.map((e) => e.name), contains('引体向上'));
    expect(rows.single.members.map((e) => e.name), isNot(contains('辅助引体向上')));
    expect(
      groupExercises(available, search: '助力引体', includeVariants: true),
      isEmpty,
    );
  });

  test('同名自定义器械和历史名称保持独立，不按组名或搜索别名改写', () {
    const custom = Exercise('助力引体', '肩部', '自定义');
    final choices = exerciseChoices(['卧推', '旧胸推'], machines: [custom]);
    final rows = groupExercises(
      choices,
      search: '助力引体',
      recent: ['负重引体向上'],
      includeVariants: true,
    );
    expect(rows.first.members.single, same(custom));
    expect(rows.last.preferred.name, '辅助引体向上');
    expect(rows.last.members, hasLength(9));
    expect(exerciseName('助力引体'), '助力引体');
    expect(matchesExerciseSearch(choices.last, '胸'), isTrue);
    final bench = groupExercises(choices, search: '卧推', includeVariants: true);
    expect(
      bench.singleWhere((g) => g.title == legacyBench).members.single.stableId,
      isNull,
    );
  });
}
