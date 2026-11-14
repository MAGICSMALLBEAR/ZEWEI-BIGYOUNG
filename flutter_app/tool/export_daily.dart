// 匯出每日流日提醒與命盤連結的對照資料給 PWA 對跑：
//   dart run tool/export_daily.dart   → ../app/fixtures/daily.json、../app/fixtures/link.json
import 'dart:convert';
import 'dart:io';
import '../lib/chart_link.dart';
import '../lib/daily_brief.dart';
import '../lib/ziwei.dart' as zw;

void main() {
  const births = [
    [1990, 7, 12, 4, 56, '男'],
    [1985, 2, 20, 23, 30, '女'],
    [1972, 11, 3, 13, 10, '男'],
    [2001, 5, 28, 8, 45, '女'],
  ];
  const schools = [
    <String, String>{},
    {'geng': '陽武陰同', 'lateZi': '當日', 'leap': '下月'},
  ];
  // 第一段跨 2025 閏六月，第二段跨年
  const ranges = [
    [2025, 7, 20, 14],
    [2026, 12, 25, 14],
  ];
  final cases = [];
  for (final b in births) {
    for (final sc in schools) {
      final school = zw.School.fromJson({...const zw.School().toJson(), ...sc});
      final c = zw.chartFromSolar(b[0] as int, b[1] as int, b[2] as int, b[3] as int, b[4] as int,
          b[5] as String, school: school);
      for (final r in ranges) {
        final list = dailyBriefs(c, r[0], r[1], r[2], r[3]);
        cases.add({
          'input': b,
          'school': sc,
          'range': r,
          'days': [
            for (final d in list) [d.dateKey, d.title, d.body, d.score, d.grade, d.yi, d.ji]
          ],
          'ics': dailyIcs(list.take(3).toList(), hour: 7, minute: 5, uidPrefix: 'case', name: b[0] == 1990 ? '測試' : ''),
        });
      }
    }
  }
  File('../app/fixtures/daily.json').writeAsStringSync(
      const JsonEncoder.withIndent(' ').convert({'cases': cases}));

  final links = [
    const ChartLink(date: '1990-07-12', time: '04:56', gender: '男'),
    const ChartLink(date: '1985-02-20', time: '23:30', gender: '女', place: '台北', year: 2026),
    ChartLink(
        date: '2001-05-28',
        time: '08:45',
        gender: '女',
        twinOrder: 2,
        school: ChartLink.schoolDiff({'lateZi': '當日', 'leap': '下月', 'tianma': '月馬'}),
        name: '王小明'),
    const ChartLink(
        date: '1972-11-03',
        time: '13:10',
        gender: '男',
        customPlace: LinkPlace('Los Angeles, CA', -118.2437, zone: 'America/Los_Angeles')),
    const ChartLink(
        date: '1999-01-01',
        time: '00:00',
        gender: '女',
        customPlace: LinkPlace('自訂地點 東經 135', 135.0, offsetMinutes: 540)),
  ];
  File('../app/fixtures/link.json').writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
    'cases': [
      for (final l in links)
        {'link': l.toJson(), 'code': l.code, 'url': l.link('https://example.com/ziwei/index.html')}
    ],
    'bad': ['', 'hello', 'chart=!!!', 'chart=${base64Url.encode(utf8.encode('{"v":2}'))}'],
  }));
  stdout.writeln('daily ${cases.length} 組、link ${links.length} 組');
}
