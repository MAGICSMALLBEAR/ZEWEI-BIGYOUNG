// 匯出四柱與節氣對照資料給 PWA 對跑：
//   dart run tool/export_bazi.dart   → ../app/fixtures/bazi.json
// 涵蓋：每月一張盤（1950–2040）、立春與各「節」前後 3 分鐘到 2 小時、晚子時兩種門派。
import 'dart:convert';
import 'dart:io';
import '../lib/bazi.dart' as bz;
import '../lib/extra.dart' as ex;
import '../lib/ziwei.dart' as zw;

String _iso(DateTime t) =>
    '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}T'
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

Map<String, dynamic> _case(int y, int m, int d, int h, int mi, String g, String lateZi) {
  final c = zw.chartFromSolar(y, m, d, h, mi, g, school: zw.School(lateZi: lateZi));
  final t = bz.birthTerm(c);
  return {
    'input': [y, m, d, h, mi, g, lateZi],
    'ziwei': bz.pillarsText(ex.pillars(c)),
    'bazi': bz.pillarsText(bz.baziPillars(c)),
    'nayin': bz.nayinText(ex.pillars(c)),
    'previous': [t.previous.name, _iso(t.previous.at)],
    'next': [t.next.name, _iso(t.next.at)],
    'nearJie': t.nearJie,
    'text': bz.birthTermText(t),
    // 八字整合：十神、藏干十神、大運、日主強弱
    'tenGods': bz.stemTenGods(bz.baziPillars(c)).join(),
    'hidden': bz.hiddenTenGods(bz.baziPillars(c)).map((e) => e.join()).join(' '),
    'luck': () {
      final l = bz.baziLuck(c);
      return [l.forward, l.term.name, l.minutes, l.years, l.months, l.days, l.startAge, bz.pillarsText(l.pillars)];
    }(),
    'strength': () {
      final s = bz.dayStrength(c);
      return [s.score, s.label, s.deLing, s.parts.map((e) => e.$4).join(',')];
    }(),
  };
}

void main() {
  final cases = <Map<String, dynamic>>[];
  var k = 0;
  for (var y = 1950; y <= 2040; y += 3) {
    for (var m = 1; m <= 12; m++) {
      final d = 1 + (k * 7) % 28, h = (k * 5) % 24, mi = (k * 13) % 60;
      cases.add(_case(y, m, d, h, mi, k.isEven ? '男' : '女', k % 3 == 0 ? '當日' : '隔日'));
      k++;
    }
  }
  // 交節前後：取各年的「節」時刻，前後 3 分鐘、59 分鐘、2 小時
  for (final y in [1975, 1990, 2000, 2024, 2025]) {
    for (final t in bz.solarTermsAround(y).where((t) => t.isJie && t.at.year == y)) {
      for (final off in const [-120, -59, -3, 3, 59, 120]) {
        final b = t.at.add(Duration(minutes: off));
        cases.add(_case(b.year, b.month, b.day, b.hour, b.minute, '男', '隔日'));
      }
    }
  }
  // 晚子時：同一刻兩種門派
  for (final lz in const ['隔日', '當日']) {
    cases.add(_case(1995, 12, 7, 23, 30, '女', lz));
    cases.add(_case(2024, 2, 3, 23, 50, '男', lz));
  }
  final out = File('../app/fixtures/bazi.json');
  out.writeAsStringSync(const JsonEncoder.withIndent(' ').convert({'cases': cases}));
  stdout.writeln('${out.path}: ${cases.length} cases');
}
