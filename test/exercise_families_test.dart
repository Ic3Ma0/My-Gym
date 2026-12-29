import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/exercise_catalog.dart';

void main() {
  test('680 个动作只折叠 35 个明确分组，所有具体动作和身份原样保留', () {
    final rows = groupExercises(catalog);
    final groups = rows.where((g) => g.members.length > 1);
    expect(groups, hasLength(35));
    expect(groups.expand((g) => g.members), hasLength(204));
    expect(rows.expand((g) => g.members), unorderedEquals(catalog));
    expect(rows.first.title, '杠铃卧推');
    expect(rows.first.preferred, same(catalogEntry('平板杠铃卧推')));
    expect(rows.every((g) => g.members.first == g.preferred), isTrue);
    expect(groupExercises([]), isEmpty);
  });

  test('保持外层排序，变式顺序和默认选择不受推荐排序影响', () {
    final rows = groupExercises([
      for (final name in [
        '宽握引体向上',
        '单臂高位下拉',
        '负重引体向上',
        '引体向上',
        '高位下拉',
        '辅助引体向上',
      ])
        catalogEntry(name)!,
    ]);
    expect(rows.map((f) => f.title), ['引体向上', '高位下拉']);
    expect(rows.first.members.map((e) => e.name), [
      '引体向上',
      '辅助引体向上',
      '负重引体向上',
      '宽握引体向上',
    ]);
    expect(rows.first.preferred.name, '引体向上');
    expect(rows.last.preferred.name, '高位下拉');
  });

  test('最近记录不打乱推荐，搜组名沿用上次，明确搜变式优先于上次', () {
    const recent = ['对握高位下拉', '负重引体向上', '宽握高位下拉', '对握高位下拉'];
    final rows = groupExercises(catalog, recent: recent);
    expect(
      rows.map((g) => g.title),
      groupExercises(catalog).map((g) => g.title),
    );
    expect(rows.singleWhere((g) => g.title == '引体向上').preferred.name, '负重引体向上');
    final sameScore = groupExercises(
      [catalogEntry('哑铃弯举')!, catalogEntry('哑铃深蹲推举')!],
      search: '哑铃',
      recent: ['哑铃深蹲推举'],
    );
    expect(sameScore.first.preferred.name, '哑铃深蹲推举');
    final family = groupExercises(
      catalog,
      search: '高位下拉',
      recent: recent,
    ).first;
    expect(family.preferred.name, '对握高位下拉');
    expect(family.members, hasLength(5));
    final single = groupExercises(
      catalog,
      search: '宽握高位下拉',
      recent: recent,
    ).first;
    expect(single.title, '宽握高位下拉');
    expect(single.members.single.name, '宽握高位下拉');
    expect(
      groupExercises(
        catalog,
        search: '辅助引体向上',
        recent: recent,
      ).first.preferred.name,
      '辅助引体向上',
    );
  });

  test('预筛后不再补入隐藏变式，未命中时不返回整组', () {
    final available = catalog.where(
      (e) => matchesExercise(e, '', '背部', '辅助引体机'),
    );
    final rows = groupExercises(available, search: '引体向上', recent: ['负重引体向上']);
    expect(rows.single.members.single.name, '辅助引体向上');
    expect(rows.single.preferred.name, '辅助引体向上');
    expect(groupExercises(available, search: '负重引体向上'), isEmpty);
    expect(
      groupExercises(catalog, search: '宽握 高位下拉').first.members.single.name,
      '宽握高位下拉',
    );
  });

  test('空格、反向输入、别名、器械、肌群都可搜索，不改变存档解析', () {
    for (final entry in {
      '卧推 杠铃': '平板杠铃卧推',
      '卧推杠铃': '平板杠铃卧推',
      '  FLAT Barbell_Bench-Press  ': '平板杠铃卧推',
      '高位下拉机': '高位下拉',
      '坐姿划船机': '坐姿单臂绳索划船',
      '腿部': '杠铃深蹲',
      '臀部': '杠铃臀推',
      '背阔肌': '高位下拉',
      '助力引体机': '辅助引体向上',
      '坐姿拉背': '坐姿绳索划船',
      '倒蹬': '器械腿举',
      'RDL': '杠铃罗马尼亚硬拉',
      '龙门架 夹胸': '绳索夹胸',
      '训练凳 平板卧推': '平板杠铃卧推',
    }.entries) {
      final e = catalogEntry(entry.value)!;
      expect(matchesExerciseSearch(e, entry.key), isTrue, reason: entry.key);
      expect(
        matchesExercise(e, entry.key, null, null),
        isTrue,
        reason: entry.key,
      );
      expect(
        groupExercises(catalog, search: entry.key).expand((g) => g.members),
        contains(e),
        reason: entry.key,
      );
    }
    expect(exerciseName('倒蹬'), '倒蹬');
    expect(groupExercises(catalog, search: '哑铃划船').first.title, '哑铃划船');
    expect(groupExercises(catalog, search: '哑铃划船').first.members, hasLength(4));
    expect(groupExercises(catalog, search: '没有这个动作'), isEmpty);
  });

  test('自定义与历史记录不按标题或相似名称合并，不继承内置动作别名', () {
    const personal = Exercise('暂停杠铃深蹲', '肩部', '自定义');
    final choices = exerciseChoices(
      ['卧推', '杠铃卧推', 'builtin.014'],
      machines: [personal],
    );
    final rows = groupExercises(choices, recent: [personal.name]);
    final custom = rows.singleWhere((g) => g.title == personal.name);
    expect(custom.members.single, same(personal));
    expect(custom.preferred, same(personal));
    expect(rows.where((g) => g.title == '杠铃卧推'), hasLength(2));
    expect(
      rows.singleWhere((g) => g.title == legacyBench).members.single.stableId,
      isNull,
    );
    expect(
      rows.singleWhere((g) => g.title == 'builtin.014').members.single.stableId,
      isNull,
    );
    final squats = rows.singleWhere((g) => g.title == '杠铃深蹲');
    expect(squats.preferred.name, '杠铃深蹲');
    expect(squats.members.map((e) => e.name), contains('暂停杠铃深蹲（内置）'));
    expect(matchesExerciseSearch(personal, '停顿深蹲'), isFalse);
    expect(matchesExerciseSearch(personal, '（）'), isFalse);
    expect(
      matchesExerciseSearch(const Exercise('（）', '背部', '自定义'), '（）'),
      isTrue,
    );
    expect(
      groupExercises(choices, search: '停顿深蹲').single.members.single.stableId,
      'builtin.058',
    );
    expect(
      groupExercises(choices, search: personal.name).first.preferred,
      same(personal),
    );
  });
}
