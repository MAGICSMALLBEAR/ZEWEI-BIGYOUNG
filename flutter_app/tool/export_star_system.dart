// 匯出中州派星系架構深化對照資料給 Python 與 PWA 對跑：
//   dart run tool/export_star_system.dart → ../app/fixtures/star_system.json
import 'dart:convert';
import 'dart:io';
import '../lib/star_system.dart';
import '../lib/ziwei.dart' as zw;

const births = [
  [1990, 7, 12, 4, 56, '男'],
  [1983, 11, 24, 15, 50, '女'],
  [1995, 12, 8, 0, 1, '女'],
  [2024, 2, 5, 12, 0, '男'],
  [1972, 1, 15, 23, 30, '男'],
  [2001, 6, 1, 9, 10, '女'],
];

void main() {
  final cases = <Map<String, dynamic>>[];

  for (final b in births) {
    final c = zw.chartFromSolar(
      b[0] as int,
      b[1] as int,
      b[2] as int,
      b[3] as int,
      b[4] as int,
      b[5] as String,
    );

    final systems = [
      for (var i = 0; i < 12; i++)
        () {
          final s = identifyStarSystem(c, i);
          return {
            'palace': i,
            'systemName': s.systemName,
            'archetype': s.archetype,
            'mainStars': s.mainStars,
            'isBorrowed': s.isBorrowed,
          };
        }(),
    ];

    // 檢查命宮、財帛、官祿、遷移四宮的三方四正量化
    final sanfangPalaces = [c.mingIndex, (c.mingIndex - 4 + 12) % 12, (c.mingIndex - 8 + 12) % 12, (c.mingIndex + 6) % 12];
    final sanfang = [
      for (final p in sanfangPalaces)
        () {
          final ev = evaluateSanfangWeights(c, p);
          return {
            'palace': p,
            'baiguanScore': ev.baiguanScore,
            'shajiScore': ev.shajiScore,
            'netScore': ev.netScore,
            'baiguanTier': ev.baiguanTier,
            'structureGrade': ev.structureGrade,
          };
        }(),
    ];

    final patterns = [
      for (final pt in scanZhongzhouPatterns(c))
        {
          'name': pt.name,
          'auspicious': pt.isAuspicious,
          'palaces': pt.palaces,
          'stars': pt.stars,
        },
    ];

    cases.add({
      'birth': b,
      'systems': systems,
      'sanfang': sanfang,
      'patterns': patterns,
    });
  }

  final out = File('../app/fixtures/star_system.json');
  out.writeAsStringSync(const JsonEncoder.withIndent(' ').convert({'cases': cases}));
  stdout.writeln('${out.path}: ${cases.length} cases generated.');
}
