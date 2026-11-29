// 匯出「撥盤／找同盤型」結果給 PWA 對跑（mobile/chart_type_test.mjs）
//   dart run tool/export_chart_type.dart   → ../app/fixtures/chart_type.json
import 'dart:convert';
import 'dart:io';
import '../lib/chart_type.dart';
import '../lib/ziwei.dart' as zw;

// [盤型（未修正）, 門派設定, 查詢起年, 迄年, 代表生辰參考年]
final cases = <List<Object>>[
  [const ChartType(yearGan: 7, yearZhi: 5, gender: '男', month: 5, hourZhi: 8, ziweiIndex: 9), <String, String>{}, 1900, 2100, 1990],
  [const ChartType(yearGan: 0, yearZhi: 3, gender: '女', month: 1, hourZhi: 0, ziweiIndex: 2), <String, String>{}, 1920, 2040, 1980],
  [const ChartType(yearGan: 2, yearZhi: 2, gender: '女', month: 12, hourZhi: 11, ziweiIndex: 6), {'yearSwitch': '立春'}, 1900, 2050, 1960],
  [const ChartType(yearGan: 3, yearZhi: 3, gender: '男', month: 6, hourZhi: 4, ziweiIndex: 1), {'leap': '本月'}, 1900, 2100, 1987],
  [const ChartType(yearGan: 3, yearZhi: 3, gender: '男', month: 7, hourZhi: 4, ziweiIndex: 1), {'leap': '下月'}, 1900, 2100, 1987],
  [const ChartType(yearGan: 9, yearZhi: 11, gender: '女', month: 8, hourZhi: 6, ziweiIndex: 11), {'leap': '月中'}, 1600, 1700, 1650],
];

void main() {
  final out = <Map<String, dynamic>>[];
  List<Object> hit(h) => [h.y, h.m, h.d, h.hourZhi, h.lunar.year, h.lunar.month, h.lunar.day, h.lunar.isLeap];
  for (final k in cases) {
    final raw = k[0] as ChartType;
    final school = zw.School.fromJson({...const zw.School().toJson(), ...(k[1] as Map)});
    final t = raw.normalized();
    final rep = representativeOf(t, aroundYear: k[4] as int, school: school);
    out.add({
      'input': [raw.toJson(), k[1], k[2], k[3], k[4]],
      'normalized': t.toJson(),
      'key': t.key,
      'label': t.label,
      'ming': t.mingIndex,
      'shen': t.shenIndex,
      'bureau': t.bureau,
      'rawValid': raw.valid,
      'ziweiDays': {for (final e in ChartType.ziweiDays(t.bureau).entries) '${e.key}': e.value},
      'yearZhiOptions': ChartType.yearZhiOptions(t.yearGan),
      'representative': rep == null ? null : hit(rep),
      'same': [for (final h in findSameType(t, fromYear: k[2] as int, toYear: k[3] as int, school: school)) hit(h)],
    });
  }
  // 共盤分組：12 筆（含時辰不詳的 null），盤型取自上面各組，順序打散
  final types = [for (final k in cases) (k[0] as ChartType).normalized()];
  final pick = [0, 2, 0, null, 3, 4, 2, 0, 5, null, 3, 1];
  final items = [
    for (var i = 0; i < pick.length; i++) {'id': 'r$i', 'type': pick[i] == null ? null : types[pick[i]!].toJson()}
  ];
  final groups = sharedTypeGroups<Map<String, dynamic>>(
      items, (r) => r['type'] == null ? null : ChartType.fromJson(r['type'] as Map<String, dynamic>));
  final dayPairs = [
    for (final a in [1, 5, 13, 17, 29, 30])
      for (final b in [1, 13, 25, 17, 30, 6]) [a, b, sameDayStars(a, b)]
  ];
  final f = File('../app/fixtures/chart_type.json');
  f.writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
    'cases': out,
    'shared': {
      'items': items,
      'groups': {for (final e in groups.entries) e.key: [for (final r in e.value) r['id']]},
      'dayPairs': dayPairs,
    },
  }));
  stdout.writeln('${f.path}: ${out.length} cases');
}
