import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:forty_five_lb/bench_motion.dart';
import 'package:forty_five_lb/exercise_catalog.dart';
import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/pose_demo.dart';
import 'package:forty_five_lb/gym_equipment.dart';

void main() {
  test('新旧离线索引不冲突，每段引用的哈希与实际随包骨架相符', () {
    String script(String id) =>
        File('assets/motion-b/$id.js').readAsStringSync().trim();
    final old = jsonDecode(script('catalog').split('=').last) as Map;
    final extra = script('extra-index');
    final added = jsonDecode(
      extra.substring('Object.assign(clips,'.length, extra.length - 1),
    ) as Map;
    expect(old.length, 108);
    expect(old.keys.toSet().intersection(added.keys.toSet()), isEmpty);
    Uint8List unpack(String name, String file) {
      final js = script(name);
      final data = jsonDecode(js.substring('register('.length, js.length - 1));
      return Uint8List.fromList(zlib.decode(base64Decode(data[file])));
    }

    final hashes = <String, String>{};
    for (final MapEntry(:key, :value) in {...old, ...added}.entries) {
      final deps = value[1] as List;
      final clip = unpack(deps[1], 'clips/$key.bin');
      final offset = ByteData.sublistView(clip).getUint32(4, Endian.little);
      final h = jsonDecode(utf8.decode(clip.sublist(8, offset)));
      final rig = h['rig'] as String;
      expect(deps, contains(rig));
      expect(
        h['rigHash'],
        hashes.putIfAbsent(
          rig,
          () => sha256.convert(unpack(rig, 'rigs/$rig.bin')).toString(),
        ),
        reason: key,
      );
    }
  });
  test('扩展目录逐形象匹配审查表，所有依赖在包内且无未引用片段', () {
    final root = Directory('assets/motion-b');
    final source = File('${root.path}/extra-index.js')
        .readAsStringSync()
        .trim();
    final clips = jsonDecode(
      source.substring('Object.assign(clips,'.length, source.length - 1),
    ) as Map;
    final rows = File('tools/catalog/coverage.tsv').readAsLinesSync().skip(1);
    final found = <String>{};
    final assets = <String>{'extra-index.js'};
    expect(rows.length, expandedCatalog.length);
    for (final row in rows) {
      final parts = row.split('\t');
      final id = parts[0], name = parts[1];
      final e = catalogEntry(name)!;
      expect(e.aliases.first, id);
      for (final figure in DemoFigure.values) {
        final code = '$id-${figure.name}';
        final status = parts[figure == DemoFigure.male ? 2 : 3];
        expect(status, isNot(anyOf('pending', 'load error', '')));
        final path = exerciseThumbnail(name, figure);
        if (path != null) expect(File(path).existsSync(), isTrue, reason: path);
        if (status != 'ok') {
          expect(motionClip(name, figure), isNull);
          expect(
            path,
            equipmentImage(e) == null
                ? isNull
                : startsWith('assets/equipment-clay/list/'),
          );
          continue;
        }
        expect(motionClip(name, figure), id);
        expect(path, 'assets/exercise-thumbnails/extra-$code.webp');
        expect(found.add(code), isTrue);
        final deps = clips[code][1] as List;
        expect(deps.first, figure.name);
        expect(deps, contains('extra-$code'));
        for (final dep in deps) {
          expect(
            File('${root.path}/$dep.js').existsSync(),
            isTrue,
            reason: code,
          );
          if (dep.startsWith('extra-')) assets.add('$dep.js');
        }
      }
    }
    expect(found, clips.keys.toSet());
    expect(
      root
          .listSync()
          .map((f) => f.uri.pathSegments.last)
          .where((n) => n.startsWith('extra-'))
          .toSet(),
      assets,
    );
  });
}
