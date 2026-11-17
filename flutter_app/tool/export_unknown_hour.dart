// 匯出「時辰不詳」整理結果給 PWA 對跑（mobile/unknown_hour_test.mjs）
//   dart run tool/export_unknown_hour.dart   → ../app/fixtures/unknown_hour.json
import 'dart:convert';
import 'dart:io';
import '../lib/unknown_hour.dart';
import '../lib/ziwei.dart' as zw;

// [y, m, d, 性別, 門派設定, 雙胞胎序]
const cases = <List<Object>>[
  [1990, 7, 12, '男', <String, String>{}, 1],
  [1983, 11, 24, '女', {'geng': '陽武陰同'}, 1],
  [1995, 12, 8, '女', {'tianma': '月馬', 'leap': '本月'}, 1],
  [2001, 6, 1, '男', <String, String>{}, 2],
  [1966, 2, 20, '女', {'yearSwitch': '立春'}, 1],
  [2023, 3, 5, '男', {'chartMode': '人盤'}, 1],
];

void main() {
  final out = <Map<String, dynamic>>[];
  for (final k in cases) {
    final school = zw.School.fromJson({...const zw.School().toJson(), ...(k[4] as Map)});
    final u = unknownHour(k[0] as int, k[1] as int, k[2] as int, k[3] as String,
        school: school, twinOrder: k[5] as int);
    List<Object> t(Tally x) => [for (final e in x) [e.$1, e.$2]];
    out.add({
      'input': k,
      'ming': [for (final c in u.charts) c.mingIndex],
      'fixed': {for (final e in u.fixedStars.entries) '${e.key}': e.value},
      'sihua': [for (final s in u.sihua) [s.$1, s.$2, t(s.$3)]],
      'palaces': [for (final p in u.palaces) [p.$1, t(p.$2)]],
      'text': unknownHourText(u, k[3] as String),
    });
  }
  final f = File('../app/fixtures/unknown_hour.json');
  f.writeAsStringSync(const JsonEncoder.withIndent(' ').convert({'cases': out}));
  stdout.writeln('${f.path}: ${out.length} cases');
}
