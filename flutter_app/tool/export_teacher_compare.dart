// 匯出三師說法對照的選取結果給 PWA 對跑（mobile/teacher_compare_test.mjs）
//   dart run tool/export_teacher_compare.dart   → ../app/fixtures/teacher_compare_pick.json
import 'dart:convert';
import 'dart:io';
import '../lib/teacher_compare_data.dart';
import '../lib/ziwei.dart' as zw;

const births = [
  [1990, 7, 12, 4, 56, '男'],
  [1985, 2, 20, 23, 30, '女'],
  [1972, 11, 3, 13, 10, '男'],
  [2001, 5, 28, 8, 45, '女'],
];

void main() {
  final tc = TeacherCompare(jsonDecode(File('assets/teacher_compare.json').readAsStringSync()) as Map<String, dynamic>);
  final picks = [
    for (final b in births)
      () {
        final c = zw.chartFromSolar(b[0] as int, b[1] as int, b[2] as int, b[3] as int, b[4] as int, b[5] as String);
        return {
          'input': b,
          'palaces': {
            for (final p in c.palaces) p.name: [for (final it in tc.forPalace(p.name, p.stars, p.sihuaMarks)) it['key']],
          },
        };
      }(),
  ];
  final filters = [
    for (final v in [null, ...teacherCompareVerdicts])
      for (final q in ['', '天機', '夫妻', '固執', '化忌'])
        {'verdict': v, 'query': q, 'keys': [for (final it in tc.filter(verdict: v, query: q)) it['key']]},
  ];
  final f = File('../app/fixtures/teacher_compare_pick.json');
  f.writeAsStringSync(const JsonEncoder.withIndent(' ').convert({'picks': picks, 'filters': filters}));
  stdout.writeln('${f.path}: ${picks.length} 張盤、${filters.length} 組篩選');
}
