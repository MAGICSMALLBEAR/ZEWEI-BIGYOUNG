// 擇日驗證：dart run tool/test_zeri.dart
import 'dart:io';

import '../lib/zeri.dart';
import '../lib/ziwei.dart' as zw;

int fails = 0;
void expect(bool ok, String msg) {
  if (!ok) {
    fails++;
    print('FAIL $msg');
  }
}

void main() {
  final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
  for (final ev in zeriEvents) {
    expect(ev.palaces.every(zw.palaceNames.contains), '${ev.label} 宮名錯誤');
    final days = zeriRange(c, ev.key, 2026, 11, 1, 60);
    expect(days.length == 60 && days.first.dateText == '2026-11-01' && days.last.dateText == '2026-12-30',
        '${ev.label} 日期範圍');
    final best = zeriBest(days, 5);
    print('${ev.label}：${best.map((d) => '${d.dateText} ${d.score}${d.grade} ${d.bestHours.map((h) => h.hourText).join('/')}').join('｜')}');
    for (final d in days) {
      // 分數＝理由加總
      int sum(List<String> r) => r.fold(0, (a, s) => a + int.parse(s.split(' ').last));
      expect(sum(d.reasons) == d.score, '${d.dateText} 分數與理由不符');
      for (final h in d.hours) {
        expect(sum(h.reasons) == h.score, '${d.dateText} ${h.hourText} 分數與理由不符');
      }
      expect(d.hours.length == 12, '時辰數');
      // 流日盤與 dayPeriod 一致
      final (dp, solar) = zw.dayPeriod(c, d.lunar.year, d.lunar.month, d.lunar.day, leap: d.lunar.isLeap);
      expect(solar == d.dateText && dp.label == d.period.label, '${d.dateText} 流日盤不符');
    }
  }
  // 手算一例：1990-07-12 男，2026-11-10 求財
  final d = zeriDay(c, 'money', 2026, 11, 10);
  print('2026-11-10 求財 ${d.period.label}：${d.score} ${d.reasons}');
  if (fails == 0) {
    print('PASS 擇日測試全部通過（${zeriEvents.length} 種事項）');
  } else {
    print('$fails problems');
    exit(1);
  }
}
