// 匯出「適合什麼工作」對照資料給 PWA 對跑：
//   dart run tool/export_career.dart   → ../app/fixtures/career.json
import 'dart:convert';
import 'dart:io';
import '../lib/career_fit.dart';
import '../lib/ziwei.dart' as zw;

void main() {
  final kb = {
    for (final e in ((jsonDecode(File('assets/kb.json').readAsStringSync()) as Map)['entries'] as List)
        .cast<Map<String, dynamic>>())
      e['id'] as String: e
  };
  final teachers = ((jsonDecode(File('assets/teachers.json').readAsStringSync()) as Map)['entries'] as List)
      .cast<Map<String, dynamic>>();
  // 含官祿空宮、命宮空宮、雙主星的盤
  const births = [
    [1990, 7, 12, 4, 56, '男'],
    [1985, 2, 20, 23, 30, '女'],
    [1972, 11, 3, 13, 10, '男'],
    [2001, 5, 28, 8, 45, '女'],
    [1966, 3, 8, 6, 0, '男'],
    [1979, 9, 21, 18, 40, '女'],
    [1995, 12, 30, 1, 15, '男'],
    [2010, 6, 1, 10, 0, '女'],
  ];
  final cases = [];
  for (final b in births) {
    final c = zw.chartFromSolar(b[0] as int, b[1] as int, b[2] as int, b[3] as int, b[4] as int, b[5] as String);
    cases.add({'input': b, 'fit': careerFit(c, kb, teachers).toJson()});
  }
  File('../app/fixtures/career.json')
      .writeAsStringSync(const JsonEncoder.withIndent(' ').convert({'cases': cases}));
  stdout.writeln('適合什麼工作 ${cases.length} 張盤');
}
