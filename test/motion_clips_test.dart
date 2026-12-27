import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/bench_motion.dart';
import 'package:forty_five_lb/exercise_catalog.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/pose_demo.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('内置动作按形象选择本地片段，不替换器械、姿势或缺失的性别', () {
    final data = File('assets/motion-b/catalog.js').readAsStringSync();
    final clips = jsonDecode(data.substring('const clips='.length)) as Map;
    final seen = <String>{};
    for (final e in originalCatalog) {
      for (final figure in DemoFigure.values) {
        final id = motionClip(e.name, figure);
        final fallback = {
          '曲杆弯举',
          '跪姿绳索卷腹',
          '器械卷腹',
          '哈克深蹲',
          '牧师凳弯举',
          '坐姿器械推胸',
          '坐姿髋外展',
          '俯卧腿弯举',
          '哑铃过顶臂屈伸',
          '胸托 T 杠划船',
          '坐姿器械臂屈伸',
          '器械反向飞鸟',
          if (figure == DemoFigure.male) ...{
            '器械臀推',
            '坐姿提踵',
            '坐姿哑铃推举',
            '单臂哑铃划船',
            '钟摆深蹲',
            '引体向上',
            '辅助引体向上',
          } else ...{
            '坐姿腿屈伸',
            '坐姿腿弯举',
            '坐姿绳索划船',
          },
        }.contains(e.name);
        expect(id == null, fallback, reason: '${e.name} $figure');
        if (id == null) continue;
        final key = '$id-${figure.name}';
        expect(seen.add(key), isTrue);
        expect(clips.containsKey(key), isTrue, reason: key);
      }
    }
    expect(seen, hasLength(76));
    expect(motionClip('自定义动作', DemoFigure.male), isNull);
    for (final key in clips.keys) {
      final [List weights, List files] = clips[key] as List;
      expect(weights.where((x) => x > 0), isNotEmpty);
      expect(files, contains(key));
      for (final id in files) {
        expect(File('assets/motion-b/$id.js').lengthSync(), greaterThan(0));
      }
    }
  });

  testWidgets('不可用时连续切换动作和形象，回退同名同形象原演示', (t) async {
    for (final name in ['平板杠铃卧推', '俯卧撑', '哈克深蹲', '哑铃弯举', '器械腿举']) {
      for (final figure in DemoFigure.values) {
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BenchMotion(name: name, figure: figure, compact: true),
            ),
          ),
        );
        await t.pump();
        final demo = t.widget<PoseDemo>(find.byType(PoseDemo));
        expect(demo.figure, figure);
        expect(demo.demo, poseDemos[name]);
      }
    }
  });
}
