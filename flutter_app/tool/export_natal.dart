// 匯出本命版主題的對照資料給 PWA 對跑：
//   dart run tool/export_natal.dart   → ../app/fixtures/natal_topics.json
import 'dart:convert';
import 'dart:io';
import '../lib/natal_topics.dart';
import '../lib/ziwei.dart' as zw;

void main() {
  Map<String, dynamic> read(String f) => jsonDecode(File('assets/$f').readAsStringSync()) as Map<String, dynamic>;
  final config = read('natal_topics.json');
  final kb = {for (final e in (read('kb.json')['entries'] as List).cast<Map<String, dynamic>>()) e['id'] as String: e};
  final teachers = (read('teachers.json')['entries'] as List).cast<Map<String, dynamic>>();
  final patterns = read('patterns.json');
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
    for (final t in natalTopicList(config)) {
      cases.add({
        'input': b,
        'topic': natalTopic(c, t['id'] as String, config: config, kb: kb, teachers: teachers, patterns: patterns).toJson(),
      });
    }
  }
  File('../app/fixtures/natal_topics.json').writeAsStringSync(jsonEncode({'cases': cases}));
  stdout.writeln('本命主題 ${cases.length} 組');
}
