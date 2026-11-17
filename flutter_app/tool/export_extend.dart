/// 匯出 2026-11-17 四項擴充的對照資料，給 Python 與 JS 引擎對跑：
/// - 年代擴充：1600–1899、2101–2600 的國曆→農曆、命盤與農曆→國曆
/// - 多胞胎：第 3–12 胎依「原盤哪一宮立命」手動立極（含與中州地盤／人盤合用）
/// - 童限算法：全書童限／小限，起運前每一歲
/// - 自訂顯示名稱：正規化與「別名〔原名〕」標註（App 與 PWA 對跑）
///
/// 用法：dart run tool/export_extend.dart  → 寫入 ../app/fixtures/extend.json
library;

import 'dart:convert';
import 'dart:io';

import '../lib/display_names.dart';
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
  // 1. 年代擴充：國曆生日（含邊界、世紀交界、晚子時）
  const births = <List<Object>>[
    [1600, 1, 1, 12, 0, '男'],
    [1600, 2, 15, 6, 30, '女'],
    [1644, 6, 6, 9, 0, '男'],
    [1700, 3, 1, 0, 30, '女'],
    [1776, 7, 4, 15, 0, '男'],
    [1800, 12, 31, 23, 30, '女'],
    [1850, 8, 15, 4, 0, '男'],
    [1899, 12, 31, 23, 59, '女'],
    [2101, 1, 1, 0, 1, '男'],
    [2150, 5, 20, 13, 45, '女'],
    [2200, 9, 9, 18, 0, '男'],
    [2345, 10, 10, 10, 10, '女'],
    [2500, 2, 28, 7, 0, '男'],
    [2600, 12, 31, 21, 0, '女'],
  ];
  final charts = [
    for (final b in births)
      {
        'input': b,
        'chart': chartJson(chartFromSolar(b[0] as int, b[1] as int, b[2] as int,
            b[3] as int, b[4] as int, b[5] as String)),
      }
  ];

  // 農曆→國曆：擴充年代裡的一般月、閏月（有閏月的年才加）
  final lunarToSolar = <Map<String, Object?>>[];
  for (final y in [
    1600,
    1662,
    1700,
    1799,
    1851,
    1899,
    2101,
    2160,
    2299,
    2450,
    2600
  ]) {
    for (final (m, d) in [(1, 1), (6, 15), (12, 29)]) {
      final s = solarFromLunar(y, m, d);
      lunarToSolar.add({
        'lunar': [y, m, d, false],
        'solar': [s.year, s.month, s.day]
      });
    }
    final lm = leapMonthOf(y);
    if (lm != null) {
      final s = solarFromLunar(y, lm, 10, leap: true);
      lunarToSolar.add({
        'lunar': [y, lm, 10, true],
        'solar': [s.year, s.month, s.day]
      });
    }
  }

  // 2. 多胞胎：第 3 胎起手動指定原盤立極宮位
  const multiBirths = <List<Object>>[
    [1990, 7, 12, 4, 56, '男'],
    [1985, 3, 2, 23, 30, '女'],
    [1700, 3, 1, 0, 30, '女'],
  ];
  final multiples = <Map<String, Object?>>[];
  for (final b in multiBirths) {
    for (final (twin, palace, mode) in [
      (3, '命宮', '天盤'),
      (3, '兄弟', '天盤'),
      (3, '夫妻', '天盤'),
      (4, '遷移', '天盤'),
      (5, '子女', '地盤'),
      (7, '福德', '人盤'),
      (12, '父母', '天盤'),
      (2, '夫妻', '天盤'), // 次胎不看手動宮位，仍是遷移立極
    ]) {
      final school = School(multipleBirthPalace: palace, chartMode: mode);
      final c = chartFromSolar(b[0] as int, b[1] as int, b[2] as int,
          b[3] as int, b[4] as int, b[5] as String,
          school: school, twinOrder: twin);
      multiples.add({
        'input': b,
        'twin': twin,
        'school': school.toJson(),
        'chart': chartJson(c)
      });
    }
  }

  // 3. 童限算法：起運前每一歲，男女、五行局不同
  const childBirths = <List<Object>>[
    [1990, 7, 12, 4, 56, '男'],
    [1985, 3, 2, 23, 30, '女'],
    [2001, 5, 28, 8, 45, '女'],
    [1972, 11, 3, 13, 10, '男'],
  ];
  final childhood = <Map<String, Object?>>[];
  for (final b in childBirths) {
    for (final (mode, xiao) in [
      ('全書童限', '男順女逆'),
      ('小限', '男順女逆'),
      ('小限', '皆順')
    ]) {
      final school = School(childhood: mode, xiaoxian: xiao);
      final c = chartFromSolar(b[0] as int, b[1] as int, b[2] as int,
          b[3] as int, b[4] as int, b[5] as String,
          school: school);
      final start = c.palaces
          .where((p) => p.decade != null)
          .map((p) => p.decade![0])
          .reduce((a, x) => a < x ? a : x);
      childhood.add({
        'input': b,
        'school': school.toJson(),
        'start': start,
        'periods': [
          for (var age = 0; age <= start; age++)
            tongxianOf(c, age) == null ? null : periodJson(tongxianOf(c, age)!)
        ],
      });
    }
  }

  // 4. 自訂顯示名稱：正規化（未知鍵、空白、超過 8 字、控制字元、與原名相同都丟掉）與標註
  const rawNames = <Map<String, Object?>>[
    {
      'boshi:博士': '博',
      'suiqian:病符': '病',
      'boshi:病符': '病氣',
      'brightness:廟': '入廟'
    },
    {
      'brightness:陷': '  落陷  ',
      'brightness:旺': '',
      'jiangqian:將星': '將星',
      'boshi:不存在': 'x',
      'unknown:廟': 'y'
    },
    {
      'suiqian:歲建': '一二三四五六七八九',
      'boshi:力士': 'a<b',
      'boshi:青龍': 'line\nbreak',
      'boshi:小耗': 3
    },
  ];
  final displayNames = <Map<String, Object?>>[];
  for (final raw in rawNames) {
    final norm = DisplayNames.normalize(raw);
    DisplayNames.values = norm;
    displayNames.add({
      'raw': raw,
      'normalized': norm,
      'annotated': {
        for (final g in displayNameGroups.entries)
          for (final n in g.value)
            '${g.key}:$n': DisplayNames.annotated(g.key, n)
      },
    });
  }
  DisplayNames.values = {};

  File('../app/fixtures/extend.json')
      .writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
    'charts': charts,
    'lunarToSolar': lunarToSolar,
    'multiples': multiples,
    'childhood': childhood,
    'displayNames': displayNames,
  }));
  stdout.writeln(
      'extend.json：命盤 ${charts.length}、農曆換算 ${lunarToSolar.length}、多胞胎 ${multiples.length}、童限 ${childhood.length} 組、顯示名稱 ${displayNames.length} 組');
}
