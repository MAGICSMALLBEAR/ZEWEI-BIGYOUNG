// 匯出事件回驗閉環（規則命中率）給 PWA 對跑（mobile/rule_hits_test.mjs）
//   dart run tool/export_rule_hits.dart   → ../app/fixtures/rule_hits.json
// 事件、生辰全為虛構；用固定亂數產生，涵蓋有／無月份、吉凶、三張盤、缺欄位與找不到命盤。
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import '../lib/rule_hits.dart';
import '../lib/ziwei.dart' as zw;

const births = {
  'A': [1990, 7, 12, 4, 56, '男'],
  'B': [1985, 2, 20, 23, 30, '女'],
  'C': [1972, 11, 3, 13, 10, '男'],
};

List<Map<String, dynamic>> sampleEvents() {
  final r = Random(20261205);
  final events = <Map<String, dynamic>>[];
  var n = 0;
  for (final entry in births.entries) {
    final by = entry.value[0] as int;
    for (var k = 0; k < 14; k++) {
      n++;
      events.add({
        'id': 'e$n',
        'profile': entry.key,
        'title': '事件$n',
        'year': by + 18 + r.nextInt(30),
        if (r.nextInt(3) > 0) 'month': 1 + r.nextInt(12),
        'palace': zw.palaceNames[r.nextInt(12)],
        'direction': r.nextBool() ? '吉' : '凶',
      });
    }
  }
  events.addAll([
    {'id': 'x1', 'profile': 'A', 'title': '沒年份', 'palace': '夫妻', 'direction': '吉'},
    {'id': 'x2', 'profile': 'A', 'title': '沒宮位', 'year': 2015, 'direction': '凶'},
    {'id': 'x3', 'profile': 'Z', 'title': '沒有這張盤', 'year': 2015, 'palace': '官祿', 'direction': '吉'},
    {'id': 'x4', 'profile': 'B', 'title': '出生前', 'year': 1970, 'palace': '官祿', 'direction': '吉'},
    {'id': 'x5', 'profile': 'C', 'title': '宮名別寫', 'year': 2001, 'month': 5, 'palace': '僕役宮', 'direction': '凶'},
    {'id': 'x6', 'profile': 'C', 'title': '中性', 'year': 2002, 'palace': '財帛', 'direction': '中'},
  ]);
  return events;
}

void main() {
  final patterns = jsonDecode(File('assets/patterns.json').readAsStringSync()) as Map<String, dynamic>;
  final charts = {
    for (final e in births.entries)
      e.key: zw.chartFromSolar(e.value[0] as int, e.value[1] as int, e.value[2] as int, e.value[3] as int,
          e.value[4] as int, e.value[5] as String),
  };
  final events = sampleEvents();
  final report = ruleHitsReport(events, (p) => charts[p], patData: patterns);
  final noPattern = ruleHitsReport(events.take(10).toList(), (p) => charts[p], window: 3);
  final f = File('../app/fixtures/rule_hits.json');
  f.writeAsStringSync(const JsonEncoder.withIndent(' ').convert(
      {'births': births, 'events': events, 'report': report, 'noPattern': noPattern}));
  stdout.writeln('${f.path}: ${(report['events'] as List).length} 筆事件、${(report['rules'] as List).length} 條規則');
}
