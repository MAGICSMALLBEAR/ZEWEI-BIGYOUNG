// 匯出自訂十干四化（門派 customSihua）對跑資料：正規化規則、生年四化落宮、大限與流年四化
//   dart run tool/export_custom_sihua.dart   → ../app/fixtures/custom_sihua.json
// 由 mobile/custom_sihua_test.mjs 與 app/test_custom_sihua.py 讀取比對。
import 'dart:convert';
import 'dart:io';
import '../lib/ziwei.dart' as zw;

const rawInputs = [
  '',
  '庚:太陽,武曲,太陰,天同',
  '癸:破軍,巨門,太陽,貪狼;甲:廉貞,破軍,武曲,太陽',
  '甲:廉貞,破軍,武曲,太陽;甲:廉貞,破軍,文曲,太陽',
  '丙:天同,天機,文昌,廉貞;丁:太陰,太陰,天機,巨門',
  '戊:貪狼,太陰,擎羊,天機',
  '甲乙:廉貞,破軍,武曲,太陽; :紫微,天機,太陽,武曲;己:武曲,貪狼,天梁',
  '  壬 : 天梁 , 紫微 , 天府 , 武曲 ',
];

const customs = [
  '庚:太陽,武曲,太陰,天同',
  '甲:廉貞,破軍,文曲,太陽;乙:天機,天梁,紫微,太陰;丙:天同,天機,文昌,廉貞;丁:太陰,天同,天機,巨門;戊:貪狼,太陰,太陽,天機;'
      '己:武曲,貪狼,天梁,文曲;庚:太陽,武曲,天府,天同;辛:巨門,太陽,文曲,文昌;壬:天梁,紫微,天府,武曲;癸:破軍,巨門,太陰,貪狼',
];

const births = [
  [1990, 7, 12, 4, 56, '男'], // 庚午
  [1984, 2, 10, 10, 0, '女'], // 甲子
  [1993, 3, 3, 15, 30, '男'], // 癸酉
  [1998, 8, 8, 8, 8, '女'], // 戊寅
];

void main() {
  final normalize = [for (final r in rawInputs) [r, zw.normalizeCustomSihua(r)]];
  final cases = <Map<String, dynamic>>[];
  for (final custom in customs) {
    for (final b in births) {
      final school = zw.School(customSihua: zw.normalizeCustomSihua(custom));
      final c = zw.chartFromSolar(b[0] as int, b[1] as int, b[2] as int, b[3] as int, b[4] as int, b[5] as String,
          school: school);
      final ov = zw.overlay(c, 2026);
      cases.add({
        'input': b,
        'custom': custom,
        'birth': [for (final p in c.palaces) Map.fromEntries(p.sihuaMarks.entries.toList()..sort((x, y) => x.key.compareTo(y.key)))],
        'quads': [for (var g = 0; g < 10; g++) zw.sihuaQuad(g, c.geng, c.school)],
        'decade': ov.decade.sihuaMap,
        'annual': ov.annual.sihuaMap,
      });
    }
  }
  final f = File('../app/fixtures/custom_sihua.json');
  f.writeAsStringSync(const JsonEncoder.withIndent(' ').convert({'normalize': normalize, 'cases': cases}));
  stdout.writeln('${f.path}: ${normalize.length} normalize, ${cases.length} cases');
}
