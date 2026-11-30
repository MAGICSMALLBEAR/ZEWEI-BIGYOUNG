// 紫微占卦（紫卦）引擎：與 PWA mobile/zigua_test.mjs 同一份 app/fixtures/zigua.json 對跑（逐欄相同）
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/zigua.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  final fx = jsonDecode(File('../app/fixtures/zigua.json').readAsStringSync()) as Map<String, dynamic>;
  final kbList = (jsonDecode(File('assets/kb.json').readAsStringSync())['entries'] as List).cast<Map<String, dynamic>>();
  final data = ZiguaData(
    kb: {for (final e in kbList) e['id'] as String: e},
    teachers: (jsonDecode(File('assets/teachers.json').readAsStringSync())['entries'] as List).cast<Map<String, dynamic>>(),
    patterns: jsonDecode(File('assets/patterns.json').readAsStringSync()) as Map<String, dynamic>,
  );
  dynamic j(Object? x) => jsonDecode(jsonEncode(x));
  final now = (fx['now'] as Map).map((k, v) => MapEntry('$k', v as int));

  test('常數：問題類型、洛書、注意事項、一般建議', () {
    expect(j([for (final t in ziguaTopics) t.toJson()]), fx['topics']);
    expect(ziguaLuoshu, fx['luoshu']);
    expect(j(ziguaNotices), fx['notices']);
    expect(j(ziguaAdvice), fx['advice']);
  });

  test('起卦規則', () {
    expect(castBranch('number', '789'), {'branch': 5, 'steps': [789, 24, 6]});
    expect(castBranch('number', '129'), {'branch': 11, 'steps': [129, 12]});
    expect(castBranch('number', '000'), isNull);
    expect(castBranch('number', '12'), isNull);
    expect(castBranch('zodiac', '兔'), {'branch': 3, 'steps': <int>[]});
    expect(ziguaSeedOf(4294967296 + 5), 5);
  });

  test('卦盤與兩版解卦', () {
    for (final x in (fx['casts'] as List).cast<Map<String, dynamic>>()) {
      final c0 = x['cast'] as Map<String, dynamic>;
      final cast = makeCast(
        method: c0['method'] as String,
        input: c0['input'] as String,
        seed: c0['seed'] as int,
        topic: c0['topic'] as String,
        school: c0['school'] as String,
        now: now,
        range: '三個月內',
        palaces: c0['topic'] == 'other' ? (c0['eventPalaces'] as List).cast<String>() : null,
      )!;
      expect(j(cast), c0, reason: '起卦 ${c0['method']} ${c0['seed']}');
      final chart = ziguaChart(cast);
      expect([for (final p in chart.palaces) p.name], x['names']);
      expect(j(ziguaRead(chart, cast, 'jian', data)), x['jian'], reason: '簡少年版 ${c0['seed']} ${c0['method']}');
      expect(j(ziguaRead(chart, cast, 'dageng', data)), x['dageng'], reason: '大耕版 ${c0['seed']} ${c0['method']}');
    }
  });

  test('判讀摘要與備份往返', () {
    final casts = (fx['casts'] as List).cast<Map<String, dynamic>>();
    final lines = [
      for (final x in casts.take(6)) ziguaReadingLines(x['cast'] as Map<String, dynamic>, x['jian'] as Map<String, dynamic>, '測試問題'),
    ];
    expect(lines, fx['lines']);
    final recs = [
      for (var k = 0; k < 4; k++)
        ziguaRecordOf(casts[k]['cast'] as Map<String, dynamic>, casts[k][k.isOdd ? 'dageng' : 'jian'] as Map<String, dynamic>,
            '測試問題$k', '2026-11-27T13:30:00.000Z', 'div-t$k'),
    ];
    expect(j(recs), fx['recs']);

    final timeCast = makeCast(
      method: 'time',
      seed: 7,
      topic: 'love',
      now: {'y': 1990, 'm': 7, 'd': 12, 'h': 4, 'mi': 56},
      chartSchool: const zw.School(leap: '本月'),
    )!;
    final chart = ziguaChart(timeCast);
    final reading = ziguaRead(chart, timeCast, 'jian', data);
    final record = ziguaRecordOf(timeCast, reading, '備份重開試卦', '2026-11-27T13:30:00.000Z', 'div-school');
    final original = LibraryData(divinations: [record], settings: {'divinationSchool': 'dageng'});
    final restored = LibraryData.parseBackup(original.backup());
    expect(restored.settings['divinationSchool'], 'dageng');
    expect(restored.divinations.single, record);
    expect(ziguaChart(restored.divinations.single, const zw.School(leap: '月中')).mingIndex, 4);
    expect(ziguaChart({...timeCast, 'chartSchool': null}, const zw.School(leap: '月中')).mingIndex, 5);
  });

  test('一事不二問與相似度', () {
    final records = (fx['records'] as List).cast<Map<String, dynamic>>();
    final nowIso = fx['nowIso'] as String;
    final rp = fx['repeats'] as Map<String, dynamic>;
    expect(j(ziguaRepeatCheck('jian', '下個月業績如何', 'work', records, nowIso)), rp['jianWork']);
    expect(j(ziguaRepeatCheck('jian', '某人是否愛我', 'love', records, nowIso)), rp['jianLove']);
    expect(j(ziguaRepeatCheck('dageng', '某人是否愛我', 'love', records, nowIso)), rp['dagengLove']);
    expect(j(ziguaRepeatCheck('dageng', '換工作好嗎', 'work', records, nowIso)), rp['dagengWork']);
    final pairs = [['下個月業績如何？', '下個月業績如何'], ['下個月業績如何', '下個月的業績會如何'], ['他愛不愛我', '我們是否會結婚'], ['', 'x']];
    expect([for (final p in pairs) ziguaSimilarity(p[0], p[1])], fx['sims']);
  });

  test('大耕命盤起卦（進階班 p16）：太歲入卦與運限官祿宮起卦，卦盤、解卦、摘要、紀錄、AI 文字與 PWA 相同', () {
    final cases = (fx['natal'] as List).cast<Map<String, dynamic>>();
    expect(cases, hasLength(21));
    for (final x in cases) {
      final opts = Map<String, dynamic>.from(x['opts'] as Map);
      final cast = makeCast(
        method: 'natal',
        seed: (x['cast'] as Map)['seed'] as int,
        topic: x['topic'] as String,
        school: 'dageng',
        range: '三個月內',
        natalBirth: Map<String, dynamic>.from(x['natalBirth'] as Map),
        natal: opts,
      )!;
      final why = '${x['natalBirth']} $opts';
      expect(j(cast), x['cast'], reason: '起卦 $why');
      final chart = ziguaChart(cast);
      expect([for (final p in chart.palaces) p.name], x['names'], reason: why);
      final dageng = ziguaRead(chart, cast, 'dageng', data);
      expect(j(dageng), x['dageng'], reason: '大耕版 $why');
      expect(j(ziguaRead(chart, cast, 'jian', data)), x['jian'], reason: '簡少年版對照 $why');
      expect(ziguaReadingLines(cast, dageng, '他是什麼樣的人'), x['lines'], reason: why);
      expect(j(ziguaRecordOf(cast, dageng, '他是什麼樣的人', '2026-11-30T08:00:00.000Z', (x['rec'] as Map)['id'] as String)), x['rec']);
      expect(ziguaAiDoc(cast, dageng, '他是什麼樣的人', ['命宮：子', '其他'].join(String.fromCharCode(10))), x['ai'], reason: 'AI $why');
    }
    final b = Map<String, dynamic>.from(cases.first['natalBirth'] as Map);
    Map<String, dynamic>? cast0(Map<String, dynamic> o, {String school = 'dageng', bool withBirth = true}) => makeCast(
        method: 'natal', seed: 1, topic: 'love', school: school, natalBirth: withBirth ? b : null, natal: o);
    expect(cast0({'mode': 'taisui', 'zodiac': '馬'}, school: 'jian'), isNull, reason: '簡少年版不能用命盤起卦');
    expect(cast0({'mode': 'taisui'}), isNull);
    expect(cast0({'mode': 'career', 'layer': '大限', 'year': 1980}), isNull, reason: '出生前');
    expect(cast0({'mode': 'career', 'layer': '流月', 'year': 2026}), isNull, reason: '流月要有月份');
    expect(cast0({'mode': 'taisui', 'zodiac': '馬'}, withBirth: false), isNull, reason: '沒有命主生辰');
    // 2026 丙午年：流年命宮在午，官祿宮在戌；入卦的是流年丙干四化
    final y = cast0({'mode': 'career', 'layer': '流年', 'year': 2026})!;
    expect(y['branch'], 10);
    expect((y['natal'] as Map)['overlayLabel'], '流年四化（丙干）');
    expect(ziguaChart(y).palaces[10].name, '命宮');
  });
}
