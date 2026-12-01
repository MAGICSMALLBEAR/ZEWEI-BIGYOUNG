// 匯出真太陽時校正步驟文字給 PWA 對跑（mobile/solar_steps_test.mjs）
//   dart run tool/export_solar_steps.dart   → ../app/fixtures/solar_steps.json
import 'dart:convert';
import 'dart:io';
import '../lib/extra.dart';

// [年, 月, 日, 時, 分, 經度, 地區, 時差(小時，null＝依地區), 地名]
const cases = <List<Object?>>[
  [1990, 7, 12, 4, 56, 121.52, '台灣', null, '台北'],
  [1979, 7, 1, 6, 58, 121.52, '台灣', null, '台北'], // 台灣日光節約
  [1944, 3, 3, 12, 0, 120.68, '台灣', null, '台中'], // 日治 UTC+9
  [1995, 12, 31, 23, 50, 126.98, '', 9.0, '首爾'], // 跨日
  [1985, 6, 15, 8, 30, -74.0, '', -4.0, '紐約'], // 西經、夏令時間
  [2001, 2, 10, 1, 2, 87.62, '', 6.0, ''], // 時區非整點以外的西邊
  [1970, 11, 3, 14, 0, 120.0, '', null, ''],
];

void main() {
  final out = [
    for (final k in cases)
      () {
        final clock = DateTime.utc(k[0] as int, k[1] as int, k[2] as int, k[3] as int, k[4] as int);
        final r = trueSolar(clock, longitude: k[5] as double, region: k[6] as String, offsetHours: k[7] as double?);
        return {'input': k, 'steps': trueSolarSteps(clock, k[5] as double, r, place: k[8] as String)};
      }(),
  ];
  final f = File('../app/fixtures/solar_steps.json');
  f.writeAsStringSync(const JsonEncoder.withIndent(' ').convert({'cases': out}));
  stdout.writeln('${f.path}: ${out.length} cases');
}
