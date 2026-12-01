// 匯出結構化命盤文字給 PWA 對跑（mobile/chart_text_test.mjs）
//   dart run tool/export_chart_text.dart   → ../app/fixtures/chart_text.json
import 'dart:convert';
import 'dart:io';
import '../lib/chart_text.dart';
import '../lib/ziwei.dart' as zw;

// [y, m, d, h, mi, 性別, 門派設定, 雙胞胎序, 疊年, 流月, 流日, 流時]
const cases = <List<Object?>>[
  [1990, 7, 12, 4, 56, '男', <String, String>{}, 1, null, null, null, null],
  [1990, 7, 12, 4, 56, '男', <String, String>{}, 1, 2026, 3, 15, 6],
  [1983, 11, 24, 15, 50, '女', {'geng': '陽武陰同', 'leap': '本月'}, 1, 2026, null, null, null],
  [1995, 12, 8, 0, 1, '女', {'brightnessSchool': '中州', 'xiaoxian': '皆順'}, 1, 2001, 5, null, null],
  [2001, 6, 1, 9, 10, '女', <String, String>{}, 2, 2030, null, null, null],
  [1972, 1, 15, 23, 30, '男', {'lateZi': '當日', 'chartMode': '地盤'}, 1, 1980, null, null, null],
  [1966, 2, 20, 12, 0, '女', {'yearSwitch': '立春', 'tianma': '月馬'}, 1, 2026, 1, 1, 0],
  [2023, 3, 5, 10, 0, '男', <String, String>{}, 1, 2023, null, null, null], // 童限（水二局虛歲 1）
];
// AI 回答宮名連結（palaceMentions）的對跑句子
const mentionSample = '命宮與遷移宮對看；大限夫妻宮化忌沖官祿宮，流年財帛宮、小限田宅宮；僕役宮即交友宮，事業宮。本命宮、生命宮。父母兄弟';

const namings = [
  {'palaceFriend': '交友', 'palaceCareer': '官祿'},
  {'palaceFriend': '僕役', 'palaceCareer': '事業'},
];

void main() {
  final out = <Map<String, dynamic>>[];
  for (final n in namings) {
    zw.PalaceNaming.apply(n);
    for (final k in cases) {
      final school = zw.School.fromJson({...const zw.School().toJson(), ...(k[6] as Map)});
      final c = zw.chartFromSolar(k[0] as int, k[1] as int, k[2] as int, k[3] as int, k[4] as int, k[5] as String,
          school: school, twinOrder: k[7] as int);
      final year = k[8] as int?;
      final periods = <zw.Period>[];
      int? age;
      zw.Overlay? ov;
      if (year != null) {
        ov = zw.overlay(c, year);
        age = ov.age;
        periods.addAll([ov.decade, ov.annual, ov.small]);
        if (k[9] != null) {
          periods.add(zw.monthPeriod(c, year, k[9] as int));
          if (k[10] != null) {
            final (dp, _) = zw.dayPeriod(c, year, k[9] as int, k[10] as int);
            periods.add(dp);
            if (k[11] != null) periods.add(zw.hourPeriod(c, dp, k[11] as int));
          }
        }
      }
      out.add({
        'input': k,
        'naming': n,
        'text': chartText(c, periods: periods, year: year, age: age),
        'mentions': [for (final (a, b, i) in palaceMentions(mentionSample, c, ov)) [a, b, i]],
      });
    }
  }
  zw.PalaceNaming.apply(const {});
  final f = File('../app/fixtures/chart_text.json');
  f.writeAsStringSync(const JsonEncoder.withIndent(' ').convert({'mentionSample': mentionSample, 'cases': out}));
  stdout.writeln('${f.path}: ${out.length} cases');
}
