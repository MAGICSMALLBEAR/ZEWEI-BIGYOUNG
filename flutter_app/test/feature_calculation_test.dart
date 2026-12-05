import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/content_search.dart';
import 'package:ziwei/extra.dart' as ex;
import 'package:ziwei/kb.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/palace_tools.dart';
import 'package:ziwei/place_editor.dart';
import 'package:ziwei/rectification.dart';
import 'package:ziwei/report_export.dart';
import 'package:ziwei/topics.dart' as tp;
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('農曆日期錨點與公農曆往返，拒絕不存在的閏月或日期', () {
    expect(zw.solarFromLunar(2024, 1, 1), DateTime(2024, 2, 10));
    expect(zw.solarFromLunar(2023, 2, 20, leap: true), DateTime(2023, 4, 10));
    expect(
        () => zw.solarFromLunar(2024, 2, 1, leap: true), throwsArgumentError);
    expect(
        () => zw.solarFromLunar(2023, 2, 31, leap: true), throwsArgumentError);
    for (var y = 1900; y <= 2100; y += 10) {
      for (final m in [1, 4, 7, 10]) {
        final d = DateTime(y, m, 15), l = zw.toLunar(y, m, 15);
        expect(zw.solarFromLunar(l.year, l.month, l.day, leap: l.isLeap), d);
      }
    }
  });
  test('UTC 時差支援負零、半小時與四十五分，不接受越界', () {
    expect(parseUtcOffset('UTC+05:45'), 345);
    expect(parseUtcOffset('-00:30'), -30);
    expect(parseUtcOffset('8'), 480);
    expect(parseUtcOffset(''), isNull);
    expect(() => parseUtcOffset('15'), throwsFormatException);
    expect(() => parseUtcOffset('NaN'), throwsFormatException);
  });
  test('全球真太陽時保留 UTC+8 預設，夏令時總時差會影響結果', () {
    final clock = DateTime.utc(1990, 7, 12, 12);
    expect(ex.trueSolar(clock, longitude: 121.56, region: '台灣').time,
        ex.trueSolar(clock, longitude: 121.56, offsetHours: 8).time);
    final standard = ex.trueSolar(clock, longitude: -74.006, offsetHours: -5);
    final daylight = ex.trueSolar(clock, longitude: -74.006, offsetHours: -4);
    expect(daylight.time.difference(standard.time).inMinutes,
        inInclusiveRange(-61, -59));
  });
  test('庚辰宮干飛星對既有命盤錨點，庚干門派切換會改科忌', () {
    final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男', school: const zw.School(leap: '本月'));
    expect(c.palaces[4].gan, '庚');
    expect(flyingFrom(c, 4).map((m) => [m.hua, m.star, m.target]).toList(), [
      ['祿', '太陽', 3],
      ['權', '武曲', 2],
      ['科', '天同', 1],
      ['忌', '天相', 2],
    ]);
    final alt = zw.chartFromSolar(1990, 7, 12, 4, 56, '男',
        school: const zw.School(geng: '陽武陰同', leap: '本月'));
    expect(flyingFrom(alt, 4).map((m) => m.star).toList(),
        ['太陽', '武曲', '太陰', '天同']);
    expect(flyingInto(c, 4).every((m) => m.target == 4), isTrue);
    expect(zw.relativePalace(c, '父母', '疾厄').index, (5 - 5) % 12);
  });
  test('雙向合盤各取另一方四柱，晚子日柱遵守當日／隔日設定', () {
    final a = zw.chartFromSolar(1990, 7, 12, 4, 56, '男', school: const zw.School(leap: '本月')),
        b = zw.chartFromSolar(1992, 3, 1, 10, 0, '女');
    expect('${ex.synastry(a, b).gan}${ex.synastry(a, b).zhi}', '壬申');
    expect('${ex.synastry(b, a).gan}${ex.synastry(b, a).zhi}', '庚午');
    final same = zw.chartFromSolar(2026, 3, 1, 23, 30, '男',
        school: const zw.School(lateZi: '當日'));
    final next = zw.chartFromSolar(2026, 3, 1, 23, 30, '男');
    final dayA = ex.pillars(same)[2], dayB = ex.pillars(next)[2];
    expect(dayB.$1, (dayA.$1 + 1) % 10);
    expect(dayB.$2, (dayA.$2 + 1) % 12);
  });
  test('事件式定盤保留講義案例的四條證據並分開早晚子時', () {
    final result = compareBirthHours(1991, 9, 29, '男', const zw.School(), [
      {'year': 2016, 'palace': '疾厄', 'direction': '凶', 'title': '講義案例二'},
    ]);
    expect(result.length, 13);
    expect(result.singleWhere((r) => r.hour == 12).score, 4);
    expect(result.singleWhere((r) => r.hour == 12).evidence.single.rules.length,
        4);
    expect(result.where((r) => r.label.contains('子時')).length, 2);
    expect(
        () => compareBirthHours(1991, 9, 29, '男', const zw.School(), [
              {'year': 1980, 'palace': '官祿', 'direction': '吉'}
            ]),
        throwsArgumentError);
  });
  test('定盤背景 isolate 與直接計算結果相同（畫面預設走 isolate，widget 測試走直接計算）', () async {
    expect(rectificationRunner, same(scheduleRectification));
    final input = <String, dynamic>{
      'year': 1990, 'month': 7, 'day': 12, 'gender': '男',
      'school': const zw.School(leap: '本月').toJson(),
      'events': [
        {'year': 2020, 'palace': '官祿', 'direction': '吉', 'title': '升遷'},
        {'year': 2016, 'palace': '疾厄', 'direction': '凶', 'title': '開刀'},
      ],
      'traits': ['body_solid', 'car_manage'],
      'twinOrder': 1,
    };
    String sig(List<RectifyCandidate> rs) => [
          for (final r in rs)
            '${r.hour}|${r.label}|${r.chart.mingIndex}|${r.eventScore}/${r.eventTotal}|${r.traitScore}/${r.traitTotal}'
        ].join(' / ');
    final viaIsolate = await scheduleRectification(input);
    final direct = rectifyFromInput(input);
    expect(viaIsolate.length, 13);
    expect(sig(viaIsolate), sig(direct));
  });
  test('搜尋可找長段落與多詞，包含課程時間及來源', () async {
    final index = await buildSearchIndex();
    expect(index.length, greaterThan(2000));
    final found = index.where((e) => e.matches('合作 陌生人')).toList();
    expect(found.any((e) => e.video == 26 && e.time == '33:24'), isTrue);
    expect(index.where((e) => e.matches('武曲 財帛')), isNotEmpty);
    expect(index.where((e) => e.kinds.contains('逐字稿')), isNotEmpty);
  });
  test('完整文字報告包含三層、判斷式、老師建議與來源', () async {
    final data = jsonDecode(await rootBundle.loadString('assets/topics.json'))
        as Map<String, dynamic>;
    final patterns =
        jsonDecode(await rootBundle.loadString('assets/patterns.json'))
            as Map<String, dynamic>;
    final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男', school: const zw.School(leap: '本月'));
    final report = tp.topicReport(c, 2026, 'wealth', data, patterns);
    final text = topicReportText(report, Kb.fromJsonString(await rootBundle.loadString('assets/kb.json')), c, {
      'name': '測試命盤',
      'date': '1990-07-12',
      'time': '04:56',
      'gender': '男',
      'place': ''
    });
    for (final word in ['測試命盤', '流年財帛', '大限財帛', '本命財帛', '判斷式', '門派', '來源']) {
      expect(text, contains(word));
    }
    expect(text.length, greaterThan(1000));
  });
  test('連續寫入序列化，損壞主檔可從上一份復原後再次儲存', () async {
    final dir = await Directory.systemTemp.createTemp('ziwei-recovery-');
    addTearDown(() => dir.delete(recursive: true));
    final data = LibraryData();
    final first = data.save(dir.path);
    data.learning['course:12'] = {'favorite': true};
    final second = data.save(dir.path);
    await Future.wait([first, second]);
    expect((await LibraryData.load(dir.path)).learning['course:12']['favorite'],
        isTrue);
    await File('${dir.path}/library.json').writeAsString('[');
    final recovered = await LibraryData.load(dir.path);
    expect(recovered.recoveryNotice, isNotNull);
    await recovered.save(dir.path);
    expect((await LibraryData.load(dir.path)).records, isEmpty);
    await File('${dir.path}/library.json').delete();
    expect((await LibraryData.load(dir.path)).recoveryNotice, isNotNull);
  });
  test('不合法的學習紀錄、事件與出生地無法進入資料庫', () {
    for (final bad in [
      {
        'learning': {'a': false}
      },
      {
        'events': [
          {'year': 'oops'}
        ]
      },
      {
        'places': [
          {'id': 'p', 'name': '位置', 'longitude': 999, 'offsetMinutes': 480}
        ]
      },
    ]) {
      expect(() => LibraryData.fromJson(bad), throwsFormatException);
    }
  });
}
