import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/home_metrics.dart';
import 'package:forty_five_lb/home_overview.dart';
import 'package:forty_five_lb/training_log.dart';
import 'package:forty_five_lb/training_overview.dart';
import 'package:forty_five_lb/workout.dart';

void main() {
  final now = DateTime(2027, 1, 3, 12);
  HomeMetrics metrics(List<TrainingSet> rows) =>
      HomeOverview(rows, now, TrainingOverview(rows, now)).metrics;
  TrainingSet set(
    DateTime time, {
    DateTime? start,
    DateTime? end,
    double kg = 50,
  }) => TrainingSet(
    '高位下拉',
    kg,
    8,
    time.toUtc(),
    workout: start?.toUtc().toIso8601String(),
    finished: end?.toUtc(),
  );

  HomeOverview overview(List<TrainingSet> rows) =>
      HomeOverview(rows, now, TrainingOverview(rows, now));
  test('跨年六个七天窗口按本地日期分界，旧记录只进累计，未来记录排除', () {
    final home = overview([
      for (final age in [0, 6, 7, 13, 14, 21, 28, 35, 41, 42, -1])
        set(DateTime(2027, 1, 3 - age), kg: age + 2.0),
    ]);
    expect(home.weekly, [640, 240, 184, 128, 192, 80]);
    expect(home.totalDays, 10);
    expect(home.totalVolume, 1816);
    expect(home.weekEnds.first, DateTime(2026, 11, 29));
    expect(home.comparison, '较前 7 天 ↓ 58.3%');
    expect(home.hasTrend, isTrue);
  });
  test('缺历史、零基数、持平和旧记录间隔分开处理', () {
    final first = set(now);
    final old = now.subtract(const Duration(days: 7));
    expect(overview([first]).hasTrend, isFalse);
    expect(overview([first]).comparison, '前 7 天无记录');
    expect(overview([first, set(old, kg: 0)]).comparison, '前 7 天为 0');
    expect(overview([first, set(old)]).comparison, '较前 7 天持平');
    final home = overview([
      first,
      set(old),
      set(old.add(const Duration(minutes: 14))),
      set(now, start: now.subtract(const Duration(minutes: 5)), end: now),
    ]);
    expect(home.totalTime.estimated, isTrue);
    expect(home.totalTime.duration, const Duration(minutes: 19));
    expect(home.totalDays, 2);
    expect(home.totalVolume, 1600);
  });
  test('空态和单组没有可推断时长，负重按单位转换', () {
    expect(metrics([]).timeText, '—');
    final one = metrics([set(now)]);
    expect(one.timeText, '—');
    expect(one.sessions, 1);
    expect(one.volumeText(const GymOptions(pounds: true)), '881.8');
    expect(metrics([set(now, kg: 0)]).volume, 0);
  });
  test('首页只显示整小时和分钟，详情保留秒', () {
    for (final (seconds, dashboard, detail) in [
      (0, '—', '—'),
      (41, '<1m', '41s'),
      (63, '1m', '1m 3s'),
      (3610, '1h', '1h 10s'),
      (3661, '1h 1m', '1h 1m 1s'),
    ]) {
      final start = now.subtract(Duration(seconds: seconds));
      final result = metrics([set(start, start: start, end: now)]);
      expect(result.dashboardTime, dashboard);
      expect(result.timeText, detail);
    }
  });
  test('同日多场按实际起止统计，不计间隔和未来组', () {
    final a = DateTime(2027, 1, 2, 7), b = DateTime(2027, 1, 2, 18);
    final result = metrics([
      set(a, start: a, end: a.add(const Duration(minutes: 65)), kg: 1000),
      set(b, start: b, end: b.add(const Duration(minutes: 140)), kg: 585),
      set(now.add(const Duration(seconds: 1))),
    ]);
    expect(result.sessions, 2);
    expect(result.timeText, '3h 25m');
    expect(result.timeLabel, '时长');
    expect(result.volumeText(const GymOptions()), '12,680');
  });
  test('跨年跨日场次仅计落在近七天内的时长和组，首日截断', () {
    final a = DateTime(2026, 12, 27, 23, 40),
        end = DateTime(2026, 12, 28, 0, 25);
    final result = metrics([
      set(a, start: a, end: end),
      set(end, start: a, end: end),
    ]);
    expect(result.sessions, 1);
    expect(result.duration, const Duration(minutes: 25));
    expect(result.volume, 400);
  });
  test('进行中和旧记录逐场估算，单组不补分钟', () {
    final a = DateTime(2027, 1, 3, 10);
    final result = metrics([
      set(a, start: a),
      set(a.add(const Duration(minutes: 12)), start: a),
      set(DateTime(2027, 1, 1, 6)),
      set(DateTime(2027, 1, 1, 6, 30)),
      set(DateTime(2027, 1, 2, 6)),
    ]);
    expect(result.timeText, '42m');
    expect(result.timeLabel, '时长（估算）');
    expect(result.sessions, 3);
  });
}
