// 匯出擇日對照資料給 PWA 與 Python 版對跑：
//   dart run tool/export_zeri.dart   → ../app/fixtures/zeri.json
import 'dart:convert';
import 'dart:io';

import '../lib/zeri.dart';
import '../lib/ziwei.dart' as zw;

void main() {
  const births = [
    [1990, 7, 12, 4, 56, '男'],
    [1985, 2, 20, 23, 30, '女'],
    [1972, 11, 3, 13, 10, '男'],
    [2001, 5, 28, 8, 45, '女'],
  ];
  const schools = [
    {'geng': '陽武同相', 'lateZi': '隔日', 'leap': '本月'},
    {'geng': '陽武陰同', 'lateZi': '當日', 'leap': '下月'},
  ];
  // 第一段跨 2025 閏六月
  const ranges = [
    [2025, 7, 15, 20],
    [2026, 11, 1, 20],
  ];
  final cases = [];
  for (final b in births) {
    for (final sc in schools) {
      final school = zw.School(geng: sc['geng']!, lateZi: sc['lateZi']!, leap: sc['leap']!);
      final c = zw.chartFromSolar(b[0] as int, b[1] as int, b[2] as int, b[3] as int, b[4] as int,
          b[5] as String, school: school);
      for (final ev in zeriEvents) {
        for (final r in ranges) {
          final days = zeriRange(c, ev.key, r[0], r[1], r[2], r[3]);
          cases.add({
            'input': b,
            'school': sc,
            'event': ev.key,
            'range': r,
            'days': [
              for (final d in days)
                [
                  d.dateText,
                  d.period.label,
                  d.score,
                  d.grade,
                  d.reasons,
                  [for (final h in d.hours) [h.hourZhi, h.score]],
                  [for (final h in d.bestHours) h.reasons],
                ]
            ],
            'best': [for (final d in zeriBest(days, 10)) d.dateText],
          });
        }
      }
    }
  }
  final out = {
    'events': [
      for (final e in zeriEvents) {'key': e.key, 'label': e.label, 'palaces': e.palaces, 'note': e.note}
    ],
    'hourText': [for (var z = 0; z < 12; z++) ZeriHour(z, 0, const []).hourText],
    'cases': cases,
  };
  File('../app/fixtures/zeri.json').writeAsStringSync(jsonEncode(out));
  print('zeri.json：${cases.length} 組');
}
