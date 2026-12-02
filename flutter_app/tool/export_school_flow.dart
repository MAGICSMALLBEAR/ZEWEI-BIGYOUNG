/// 匯出「門派設定、雙胞胎立極、流月／流日／流時」對照資料，給 Python 與 JS 引擎對跑。
///
/// 用法：dart run tool/export_school_flow.dart  → 寫入 ../app/fixtures/school_flow.json
/// 基準為 Flutter 版引擎（0.10.0 起，依大耕入門班 p013、p021–022，簡少年 Ch19）。
library;

import 'dart:convert';
import 'dart:io';

import '../lib/shensha.dart';
import '../lib/ziwei.dart';

Map<String, Object?> chartJson(Chart c) => {
      'lunar': [c.lunar.year, c.lunar.month, c.lunar.day, c.lunar.isLeap],
      'month': c.month,
      'year_gz': '${ganChars[c.yearGan]}${zhiChars[c.yearZhi]}',
      'ming': c.mingIndex,
      'shen': c.shenIndex,
      'bureau': c.bureau,
      'ziwei': c.ziweiIndex,
      'direction': c.dayunDirection,
      'palaces': [
        for (final p in c.palaces)
          {
            'name': p.name,
            'gan': p.gan,
            'stars': [...p.stars]..sort(),
            'sihua': p.sihuaMarks,
            'brightness': p.brightness,
            'decade': p.decade,
          }
      ],
    };

Map<String, Object?> periodJson(Period p) => {
      'label': p.label,
      'gan': p.gan,
      'zhi': p.zhi,
      'ming': p.mingIndex,
      'sihua': p.sihuaMap,
      'stars': p.stars,
    };

void main() {
  const schools = [
    School(),
    School(lateZi: '當日'),
    School(leap: '下月'),
    School(leap: '本月'),
    School(geng: '陽武陰同'),
    School(geng: '陽武陰同', lateZi: '當日', leap: '月中'),
    School(gui: '破巨陽貪'),
    School(yearSwitch: '立春'),
    School(brightnessSchool: '中州'),
    School(kuiyue: '文墨寅午'),
    School(chartMode: '地盤'),
    School(chartMode: '人盤'),
  ];

  // 出生資料：一般、晚子時、庚年、立春當日交節前後、閏月月初與月底
  final births = <List<Object>>[
    [1990, 7, 12, 4, 56, '男'],
    [1985, 3, 2, 23, 30, '女'],
    [2000, 2, 10, 23, 10, '男'], // 庚辰年初、晚子時
    [1980, 8, 20, 13, 0, '女'], // 庚申年
    [1962, 2, 13, 0, 30, '女'],
    [2023, 12, 31, 23, 59, '男'], // 跨年晚子時
    [2024, 2, 4, 10, 0, '男'], // 2024 立春前（16:27 前）
    [2024, 2, 4, 20, 0, '男'], // 2024 立春後（16:27 後）
  ];
  for (final (y, m, d) in [(1990, 5, 3), (1990, 5, 20), (2004, 2, 16), (2006, 7, 1), (2012, 4, 15), (2017, 6, 28), (2020, 4, 9), (2023, 2, 30)]) {
    try {
      final s = solarFromLunar(y, m, d, leap: true);
      births.add([s.year, s.month, s.day, 10, 15, (d % 2 == 0) ? '男' : '女']);
    } on ArgumentError {
      // 該閏月沒有三十：跳過
    }
  }

  final charts = <Map<String, Object?>>[];
  for (final b in births) {
    for (final school in schools) {
      for (final twin in [1, 2]) {
        final c = chartFromSolar(b[0] as int, b[1] as int, b[2] as int,
            b[3] as int, b[4] as int, b[5] as String,
            school: school, twinOrder: twin);
        charts.add({
          'input': b,
          'school': school.toJson(),
          'twin': twin,
          'chart': chartJson(c),
          'shensha': shenshaOf(c),
        });
      }
    }
  }

  // 流月／流日／流時：取幾張盤、幾個流年（含閏月年）
  final flows = <Map<String, Object?>>[];
  for (final b in births.take(4)) {
    for (final school in [
      const School(),
      const School(leap: '下月'),
      const School(leap: '本月', geng: '陽武陰同'),
      const School(flowStarLevel: '完整十流曜', gui: '破巨陽貪'),
      const School(flowStarLevel: '完整十流曜', kuiyue: '文墨寅午'),
    ]) {
      final c = chartFromSolar(b[0] as int, b[1] as int, b[2] as int,
          b[3] as int, b[4] as int, b[5] as String,
          school: school);
      for (final year in [2020, 2023, 2026]) {
        final lp = leapMonthOf(year);
        final months = <Map<String, Object?>>[];
        final monthKeys = [for (var m = 1; m <= 12; m++) (m, false), if (lp != null) (lp, true)];
        for (final (m, leap) in monthKeys) {
          final mp = monthPeriod(c, year, m, leap: leap);
          final days = <Map<String, Object?>>[];
          final n = daysInLunarMonth(year, m, leap: leap);
          for (final day in {1, 2, 15, n}) {
            final (dp, solar) = dayPeriod(c, year, m, day, leap: leap);
            days.add({
              'day': day,
              'solar': solar,
              'period': periodJson(dp),
              if (day == 15) 'hours': [for (var h = 0; h < 12; h++) periodJson(hourPeriod(c, dp, h))],
            });
          }
          months.add({'month': m, 'leap': leap, 'days_in_month': n, 'period': periodJson(mp), 'days': days});
        }
        flows.add({
          'input': b,
          'school': school.toJson(),
          'year': year,
          'leap_month': lp,
          'months': months,
        });
      }
    }
  }

  // 農曆轉國曆（含不存在的日期）
  final lunarToSolar = <List<Object?>>[];
  for (final (y, m, d, leap) in [
    (1990, 5, 1, true), (1990, 5, 29, true), (1990, 5, 30, true), (2023, 2, 30, true),
    (2023, 2, 29, true), (2024, 1, 1, false), (2024, 12, 30, false), (2025, 6, 1, true),
    (2026, 1, 1, false), (2026, 6, 1, true), (1950, 13, 1, false), (1999, 12, 30, false),
  ]) {
    String? solar;
    try {
      final s = solarFromLunar(y, m, d, leap: leap);
      solar = '${s.year}-${s.month.toString().padLeft(2, '0')}-${s.day.toString().padLeft(2, '0')}';
    } on ArgumentError {
      solar = null;
    }
    lunarToSolar.add([y, m, d, leap, solar]);
  }

  // 神煞雜曜：1930–2029 每 37 天取一天、時辰輪替、男女交替（約 990 張盤）
  final shensha = <Map<String, Object?>>[];
  var day = DateTime.utc(1930, 1, 1);
  var k = 0;
  while (day.year < 2030) {
    final hour = (k * 2 + 1) % 24;
    final gender = k.isEven ? '男' : '女';
    final c = chartFromSolar(day.year, day.month, day.day, hour, 20, gender);
    shensha.add({'input': [day.year, day.month, day.day, hour, 20, gender], 'shensha': shenshaOf(c)});
    day = day.add(const Duration(days: 37));
    k++;
  }

  final leapMonths = {for (var y = 1950; y <= 2050; y++) '$y': leapMonthOf(y)};

  final out = File('../app/fixtures/school_flow.json');
  out.writeAsStringSync(const JsonEncoder.withIndent(null).convert({
    'note': '由 flutter_app/tool/export_school_flow.dart 產生；Python test_school_flow.py 與 mobile/school_flow_test.mjs 對跑',
    'charts': charts,
    'flows': flows,
    'lunar_to_solar': lunarToSolar,
    'leap_months': leapMonths,
    'shensha_cases': shensha,
    'shensha_list': [for (final s in shenshaList) [s.name, s.basis, s.kindLabel, s.meaning]],
  }));
  stdout.writeln('charts ${charts.length}, shensha ${shensha.length}, flows ${flows.length}, lunar_to_solar ${lunarToSolar.length} → ${out.path}');
}
