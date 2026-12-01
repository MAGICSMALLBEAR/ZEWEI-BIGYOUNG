// 匯出格局成立條件文字給 PWA 對跑（mobile/pattern_text_test.mjs）
//   dart run tool/export_pattern_text.dart   → ../app/fixtures/pattern_text.json
import 'dart:convert';
import 'dart:io';
import '../lib/patterns.dart';

void main() {
  final data = jsonDecode(File('assets/patterns.json').readAsStringSync()) as Map<String, dynamic>;
  final groups = {
    for (final e in (data['groups'] as Map).entries) e.key as String: (e.value as List).cast<String>(),
  };
  // 內建規則沒用到的寫法也測（自訂格局可能用到）
  final extra = [
    {'anchor': '天機', 'anchor_zhi': ['子', '午'], 'anchor_palace': ['命宮'], 'cond': [
      {'zhi': ['寅', '申']},
      {'not': {'zhi': ['卯']}},
      {'and': [{'in': 'opp', 'any': ['巨門']}, {'in': 'self', 'all': ['@昌曲', '天魁']}]},
      {'not': {'and': [{'in': 'opp', 'any': ['巨門']}, {'in': 'anhe', 'all': ['化權']}]}},
      {'not': {'or': [{'in': 'sanfang', 'any': ['@火鈴']}, {'pair': 'self_opp', 'a': ['擎羊'], 'b': ['陀羅']}]}},
      {'not': {'pair': 'flank', 'a': ['@羊陀'], 'b': ['化忌']}},
      {'not': {'in': 'szz', 'count': ['@煞忌'], 'min': 2}},
      {'not': {'in': 'self', 'all': ['左輔', '右弼']}},
      {'in': 'self_opp', 'count': ['@六吉']},
      {'in': 'self', 'any': ['@不存在的群組']},
    ]},
  ];
  final cases = [
    for (final p in [...(data['patterns'] as List), ...extra])
      {'pattern': p, 'lines': patternConditionLines(p as Map, groups)},
  ];
  final f = File('../app/fixtures/pattern_text.json');
  f.writeAsStringSync(const JsonEncoder.withIndent(' ').convert({'groups': groups, 'cases': cases}));
  stdout.writeln('${f.path}: ${cases.length} cases');
}
