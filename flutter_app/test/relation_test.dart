// 合盤與關係擴充：與 PWA mobile/relation_test.mjs 同一份 app/fixtures/relation.json 對跑（逐欄相同）
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/relation.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  final fx = jsonDecode(File('../app/fixtures/relation.json').readAsStringSync()) as Map<String, dynamic>;
  final year = fx['year'] as int;
  final charts = [
    for (final b in (fx['births'] as List).cast<Map<String, dynamic>>())
      zw.chartFromSolar(b['y'] as int, b['m'] as int, b['d'] as int, b['h'] as int, b['mi'] as int, b['gender'] as String),
  ];
  dynamic j(Object? x) => jsonDecode(jsonEncode(x));

  test('關係類型表與關鍵字', () {
    expect(j([for (final t in relationTypes) t.toJson()]), fx['types']);
    final texts = (fx['typeTexts'] as List).cast<String>();
    expect([for (final t in texts) relationTypeOf(t)], fx['typesOf']);
  });

  test('兩兩宮位飛入（生年、本命十二宮、大限與流年命夫）', () {
    for (final p in (fx['pairs'] as List).cast<Map<String, dynamic>>()) {
      final a = p['a'] as int, b = p['b'] as int, type = p['type'] as String;
      Map<String, dynamic> one(int src, int dst) => {
            'taisui': taisuiInto(charts[src], charts[dst], type: type).toJson(),
            'natal': [for (final palace in zw.palaceNames) crossFrom(charts[src], charts[dst], palace: palace, type: type)?.toJson()],
            'decade': [
              for (final palace in ['命宮', '夫妻'])
                crossFrom(charts[src], charts[dst], palace: palace, layer: '大限', year: year, type: type)?.toJson()
            ],
            'annual': [
              for (final palace in ['命宮', '夫妻'])
                crossFrom(charts[src], charts[dst], palace: palace, layer: '流年', year: year, type: type)?.toJson()
            ],
          };
      expect(j(one(a, b)), p['ab'], reason: '第 $a→$b 組');
      expect(j(one(b, a)), p['ba'], reason: '第 $b→$a 組');
    }
  });

  test('星系格、性格五軸、反向類型', () {
    expect(j([for (final c in charts) mingSystemJson(c)]), fx['systems']);
    expect(j([for (final c in charts) traitProfile(c)]), fx['traits']);
    expect([for (final t in relationTypes) inverseType(t.id)], fx['inverses']);
  });

  test('關係判讀（互動、底子、官非小人、緣分、細節、性格對照）', () {
    for (final x in (fx['reports'] as List).cast<Map<String, dynamic>>()) {
      final r = relationReport(charts[x['a'] as int], charts[x['b'] as int], x['type'] as String, year: x['year'] as int?);
      expect(j(r), x['r'], reason: '${x['a']}↔${x['b']} ${x['type']}');
    }
    final reports = (fx['reports'] as List).cast<Map<String, dynamic>>();
    expect([for (final x in reports) reportLines(x['r'] as Map<String, dynamic>)], fx['reportTexts']);
  });

  test('反查', () {
    final group = [for (final i in [0, 1, 2, 3, 24]) RelMember('m$i', '成員$i', charts[i])];
    for (final inc in (fx['incomings'] as List).cast<Map<String, dynamic>>()) {
      final decade = inc['layer'] == '大限';
      final got = incoming(group, inc['target'] as String, inc['palace'] as String,
          huas: decade ? const ['祿', '權', '科', '忌'] : const ['祿', '忌'],
          layer: inc['layer'] as String,
          year: decade ? year : null);
      expect(j([for (final x in got) x.toJson()]), inc['list'], reason: '${inc['target']} ${inc['palace']} ${inc['layer']}');
    }
  });

  test('人物入盤、一對多與盤面標記', () {
    final others = [for (final i in [1, 2, 3, 24, 25]) RelMember('p$i', '人$i', charts[i])];
    final people = peopleOnBoard(charts[0], others);
    expect(j([for (final x in people) x.toJson()]), fx['people']);

    final typed = [
      for (var i = 0; i < others.length; i++)
        RelMember(others[i].id, others[i].label, others[i].chart, type: i.isOdd ? 'partner' : null),
    ];
    expect(j([for (final x in crossTable(charts[4], typed, palace: '財帛', type: 'business')) x.toJson()]), fx['table']);
    expect(j([for (final x in crossTable(charts[4], others, palace: '生年')) x.toJson()]), fx['tableTaisui']);
    expect(j([for (final x in crossTable(charts[4], others, palace: '官祿', layer: '大限', year: year)) x.toJson()]),
        fx['tableDecade']);

    final pairs = (fx['pairs'] as List).cast<Map<String, dynamic>>();
    final r0 = crossFrom(charts[pairs[0]['a'] as int], charts[pairs[0]['b'] as int], palace: '命宮', type: pairs[0]['type'] as String);
    final r1 = taisuiInto(charts[pairs[1]['b'] as int], charts[pairs[1]['a'] as int], type: pairs[1]['type'] as String);
    expect(
        j([
          [for (final m in marksOf(r0, 'A')) m.toJson()],
          [for (final m in marksOf(r1, 'B')) m.toJson()],
          [for (final m in personMarks(people)) m.toJson()],
        ]),
        fx['marks']);
  });

  test('多人祿忌流向圖、團隊組成與雙人時間軸兩端相同', () {
    final group = [for (final i in [0, 1, 2, 3, 24]) RelMember('m$i', '成員$i', charts[i])];
    expect(j(groupNetwork(group, type: 'business')), fx['groupNet']);
    expect(j(groupNetwork(group, type: 'partner', palace: '財帛', layer: '大限', year: year)), fx['groupNetPalace']);
    final tls = (fx['timelines'] as List).cast<Map<String, dynamic>>();
    expect(j(pairTimeline(charts[0], charts[1], 2020, 2035, type: 'partner')), tls[0]);
    expect(j(pairTimeline(charts[2], charts[3], 2022, 2032, type: 'business')), tls[1]);
  });
}
