/// 匯出「四化追蹤鏈、反查尋盤、命盤標籤統計」對照資料，給 PWA（mobile/tools.js）對跑。
///
/// 用法：dart run tool/export_tools.dart  → 寫入 ../app/fixtures/tools.json
library;

import 'dart:convert';
import 'dart:io';

import '../lib/chart_search.dart';
import '../lib/record_stats.dart';
import '../lib/sihua_trace.dart';
import '../lib/sihua_trace_meanings.dart';
import '../lib/ziwei.dart';

const births = <List<Object>>[
  [1990, 7, 12, 4, 56, '男'],
  [1985, 3, 2, 23, 30, '女'],
  [2000, 2, 10, 23, 10, '男'],
  [1980, 8, 20, 13, 0, '女'],
  [1962, 2, 13, 0, 30, '女'],
  [2023, 12, 31, 23, 59, '男'],
  [1975, 11, 5, 8, 20, '男'],
  [2010, 6, 18, 17, 45, '女'],
];

Chart make(List<Object> b, [School school = const School()]) => chartFromSolar(
    b[0] as int, b[1] as int, b[2] as int, b[3] as int, b[4] as int, b[5] as String,
    school: school);

Map<String, Object?> traceJson(SihuaTraceResult r) => {
      'start': r.initialPalace,
      'hua': r.hua,
      'steps': [
        for (final s in r.steps) [s.sourcePalace, s.targetPalace, s.star, s.isSelf, s.clashPalace]
      ],
      'end': r.endReason.name,
      'cycle': r.cycleBackToStep,
      'summary': r.storySummary,
      'story': SihuaTraceMeanings.buildNarrativeStory(r),
      'tips': SihuaTraceMeanings.getRemedyTips(r.finalClashPalaceName),
    };

void main() {
  // 1. 四化追蹤鏈：每張盤 × 兩種庚干 × 12 宮 × 祿權科忌
  final traces = <Map<String, Object?>>[];
  for (final b in births) {
    for (final school in const [School(), School(geng: '陽武陰同')]) {
      final c = make(b, school);
      traces.add({
        'input': b,
        'school': school.toJson(),
        'chains': [
          for (var i = 0; i < 12; i++)
            for (final h in ['祿', '權', '科', '忌']) traceJson(SihuaTraceEngine.trace(chart: c, startPalace: i, hua: h))
        ],
        'luji': [for (var i = 0; i < 12; i++) SihuaTraceEngine.compareLuJiIntersection(chart: c, startPalace: i)],
        'topics': {
          for (final t in ['wealth', 'career', 'romance', 'opportunity'])
            t: traceJson(SihuaTraceEngine.traceTopic(chart: c, topicKey: t))
        },
      });
    }
  }

  // 2. 反查尋盤
  final patterns = jsonDecode(File('assets/patterns.json').readAsStringSync()) as Map<String, dynamic>;
  final queries = <Map<String, Object?>>[
    {'criteria': [
      {'type': 'starPalace', 'star': '紫微', 'palace': '命宮'},
      {'type': 'hua', 'hua': '祿', 'palace': '財帛'},
    ], 'from': 1990, 'to': 1995, 'gender': '男', 'limit': 500},
    {'criteria': [
      {'type': 'pattern', 'patternId': 'ri_yue_jia'},
    ], 'from': 1980, 'to': 1981, 'gender': '女', 'limit': 500},
    {'criteria': [
      {'type': 'pattern', 'patternId': 'lu_ma_jiao_chi', 'palace': '命宮'},
      {'type': 'empty', 'palace': '夫妻'},
    ], 'from': 1960, 'to': 1966, 'gender': '男', 'limit': 500},
    {'criteria': [
      {'type': 'starZhi', 'star': '七殺', 'zhi': 6},
      {'type': 'shen', 'palace': '官祿'},
    ], 'from': 2000, 'to': 2010, 'gender': '女', 'limit': 500},
    {'criteria': [
      {'type': 'bureau', 'value': '火六局'},
      {'type': 'empty', 'palace': '命宮'},
    ], 'from': 1970, 'to': 1972, 'gender': '男', 'limit': 50, 'school': {'leap': '月中'}},
    {'criteria': [
      {'type': 'hua', 'star': '太陽', 'hua': '忌', 'palace': '命宮'},
      {'type': 'starPalace', 'star': '擎羊', 'palace': '命宮'},
    ], 'from': 1920, 'to': 2040, 'gender': '男', 'limit': 500, 'school': {'geng': '陽武陰同', 'leap': '下月'}},
  ];
  final searches = <Map<String, Object?>>[];
  for (final q in queries) {
    final sc = (q['school'] as Map<String, Object?>?) ?? const {};
    final school = School(
      geng: sc['geng'] as String? ?? defaultGeng,
      leap: sc['leap'] as String? ?? '本月',
    );
    final crit = [for (final c in q['criteria'] as List) SearchCriterion.fromJson(c as Map<String, dynamic>)];
    final r = runSearch(SearchQuery(
      criteria: crit,
      fromYear: q['from'] as int,
      toYear: q['to'] as int,
      gender: q['gender'] as String,
      limit: q['limit'] as int,
      school: school,
      patterns: patterns,
    ));
    searches.add({
      ...q,
      'school': school.toJson(),
      'labels': [
        for (final c in crit)
          c.label({for (final p in patterns['patterns'] as List) p['id'] as String: p['name'] as String})
      ],
      'hits': [
        for (final h in r.hits)
          [h.y, h.m, h.d, h.hourZhi, h.lunar.year, h.lunar.month, h.lunar.day, h.lunar.isLeap, h.hourText]
      ],
      'truncated': r.truncated,
      'scanned': r.scannedDays,
    });
  }

  // 3. 標籤建議與統計
  final statInputs = <List<Object>>[
    for (var k = 0; k < 60; k++)
      [1950 + (k * 7) % 70, 1 + (k * 5) % 12, 1 + (k * 11) % 28, (k * 3) % 24, (k * 13) % 60, k.isEven ? '男' : '女']
  ];
  final statCharts = [for (final b in statInputs) make(b)];
  final stats = {
    'inputs': statInputs,
    'suggest': [for (final c in statCharts) suggestTags(c)],
    'dimensions': [for (final d in statDimensions.keys) d],
    'distribution': {
      for (final d in statDimensions.keys)
        d: [for (final r in distribution(statCharts, d)) [r.value, r.count]]
    },
    'normalize': [
      [['  紫微坐命', '', '殺破狼 ', '紫微坐命', '同事'], normalizeTags(['  紫微坐命', '', '殺破狼 ', '紫微坐命', '同事'])],
    ],
  };

  final out = File('../app/fixtures/tools.json');
  out.writeAsStringSync(const JsonEncoder.withIndent(null).convert({
    'traces': traces,
    'searches': searches,
    'stats': stats,
  }));
  stdout.writeln('寫入 ${out.path}：追蹤 ${traces.length} 盤、反查 ${searches.length} 組'
      '（${searches.map((s) => (s['hits'] as List).length).join('/')} 筆）、統計 ${statCharts.length} 盤');
}
