// 紫微占卦第二階段引擎：數字推算、回饋提醒天數、應驗統計、問 AI 文字
// 與 PWA mobile/zigua_extra_test.mjs 同一份 app/fixtures/zigua_extra.json 對跑（由 tool/export_zigua_extra.dart 產生）
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/organizer.dart';
import 'package:ziwei/zigua.dart';

void main() {
  final fx = jsonDecode(File('../app/fixtures/zigua_extra.json').readAsStringSync()) as Map<String, dynamic>;
  dynamic j(Object? x) => jsonDecode(jsonEncode(x));

  test('數字推算與對照資料一致', () {
    expect(ziguaUnits, fx['units']);
    for (final c in (fx['cases'] as List).cast<Map<String, dynamic>>()) {
      final cast = makeCast(
          method: c['method'] as String,
          input: c['input'] as String,
          seed: c['seed'] as int,
          topic: c['topic'] as String,
          school: 'dageng',
          range: '三個月內')!;
      final palaces = ziguaNumberPalaces(c['topic'] as String, (cast['eventPalaces'] as List).cast<String>());
      expect(palaces, c['palaces']);
      expect(j(ziguaNumbers(ziguaChart(cast), palaces, range: c['range'] as String, unit: c['unit'] as String)), c['numbers'],
          reason: '${c['topic']} ${c['range']} ${c['unit']}');
    }
  });

  test('數字推算規則：洛書數、組合、超出範圍', () {
    final cast = makeCast(method: 'zodiac', input: '兔', seed: 11, topic: 'income', school: 'dageng', range: '三個月內')!;
    final chart = ziguaChart(cast);
    final n = ziguaNumbers(chart, const ['財帛', '福德'], range: '一個月內', unit: '天');
    for (final p in (n['palaces'] as List).cast<Map>()) {
      final i = chart.palaces.indexWhere((x) => x.name == p['palace']);
      expect(p['n'], ziguaLuoshu[i]);
    }
    final kinds = [for (final x in (n['combos'] as List).cast<Map>()) x['kind']];
    expect(kinds.first, '相加');
    expect(kinds, contains('相乘'));
    expect(n['limit'], 30);
    for (final x in (n['combos'] as List).cast<Map>()) {
      expect(x['over'], (x['value'] as int) > 30);
    }
    expect(ziguaRangeLimit('一年以上', '天'), isNull);
    expect(ziguaRangeLimit('三個月內', '萬元'), isNull);
    expect(ziguaNumberPalaces('lawsuit', const ['官祿', '父母', '疾厄']), ['官祿', '父母', '疾厄']);
    expect(ziguaNumberPalaces('saving', const ['田宅', '子女']), ['子女', '田宅']);
  });

  test('回饋提醒天數、應驗統計、問 AI 文字', () {
    (fx['remind'] as Map).forEach((r, v) => expect(ziguaRemindDays(r as String), v));
    final records = (fx['records'] as List).cast<Map<String, dynamic>>();
    final st = ziguaOutcomeStats(records);
    expect(j(st), fx['stats']);
    expect(j(ziguaOutcomeStats(const [])), fx['statsEmpty']);
    expect(st['legacy'], 2);
    // 少於 5 筆不算比例
    for (final g in (st['groups'] as List).cast<Map>()) {
      for (final r in (g['rows'] as List).cast<Map>()) {
        expect(r['pct'] == null, (r['n'] as int) < 5);
      }
    }
    final ai = fx['ai'] as Map<String, dynamic>;
    final cast = Map<String, dynamic>.from(ai['cast'] as Map);
    final reading = Map<String, dynamic>.from(ai['reading'] as Map);
    final nums = ziguaNumbers(ziguaChart(cast), ziguaNumberPalaces('income', const []), range: '三個月內', unit: '週');
    expect(ziguaAiDoc(cast, reading, '下個月會進多少財？', '（卦盤文字）', numbers: nums), ai['doc']);
    expect(ziguaAiDoc(cast, reading, '下個月會進多少財？', '（卦盤文字）'), ai['docNoNumbers']);
    expect(ziguaAiDoc(cast, reading, '下個月會進多少財？', ai['board'] as String), ai['docBoard']);
    expect(ai['docBoard'], contains('命宮（依起卦地支立極）：'));
    expect(ziguaAiPrompts, fx['aiPrompts']);
  });

  test('待回驗清單接受占卦紀錄', () {
    final data = {
      'divinations': [
        {'id': 'div-1', 'question': '下個月業績如何'},
      ],
      'followups': <Map<String, dynamic>>[],
    };
    final next = Organizer.followup(data, 'divinations', 'div-1', {'due': '2026-12-29', 'title': '占卦回饋：下個月業績如何'});
    final f = (next['followups'] as List).single as Map;
    expect(f['id'], 'divinations/div-1');
    expect(f['state'], 'open');
    expect(Organizer.pending(next, day: '2026-12-29').single['target'], 'div-1');
    expect(Organizer.pending(next, day: '2026-12-28'), isEmpty);
    expect(() => Organizer.followup(data, 'divinations', 'missing', {'due': '2026-12-29'}), throwsStateError);
  });
}
