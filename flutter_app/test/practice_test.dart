// 講義範例盤練習：與 PWA mobile/practice_test.mjs 同一份 app/fixtures/practice.json 對跑
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/practice.dart';
import 'package:ziwei/research_tools.dart';

void main() {
  final fx = jsonDecode(File('../app/fixtures/practice.json').readAsStringSync()) as Map<String, dynamic>;
  final ex = ((jsonDecode(File('assets/jian_examples.json').readAsStringSync()) as Map)['examples'] as List).cast<Map>();
  final now = DateTime.parse(fx['now'] as String).toLocal();

  test('60 張範例盤：命宮、重點宮位、派別差異、檢核題、重點與比對兩端相同', () {
    final rows = fx['examples'] as List;
    expect(ex.length, 60);
    for (var i = 0; i < ex.length; i++) {
      final e = ex[i], want = rows[i] as Map;
      expect(e['id'], want['id']);
      final chart = Practice.chartOf(e);
      final f = Practice.focusIndex(chart, e);
      expect([chart.mingIndex, f, Practice.diffs(chart)], [want['ming'], want['focus'], want['diffs']], reason: e['id']);
      expect([for (final q in Practice.checkpoints(chart, e)) q.toJson()], want['checkpoints'], reason: '${e['id']} 檢核題');
      final points = Practice.keyPoints(chart, f);
      expect([for (final p in points) p.toJson()], want['points'], reason: '${e['id']} 重點');
      final m = Practice.match(points, want['sample'] as String);
      expect({'hit': m.hit, 'miss': m.miss}, want['match'], reason: '${e['id']} 比對');
    }
  });

  test('練習紀錄、狀態、複習卡兩端相同', () {
    final e0 = ex.firstWhere((e) => e['id'] == 'ch11-26-36');
    final rec1 = Practice.record(null, conclusion: '夫妻宮有忌', answers: [1, null, 2, 0, 3], score: 3, total: 5, now: now, newAttempt: true);
    final rec2 = Practice.record(rec1,
        conclusion: '夫妻宮有忌', answers: [1, null, 2, 0, 3], score: 3, total: 5, self: '不會', after: '  課程說要看流年夫妻  ', now: now);
    final rec3 = Practice.record(rec2, conclusion: '重做', answers: [0, 0, 0, 0, 0], score: 5, total: 5, self: '會', now: now, newAttempt: true);
    expect([rec1, rec2, rec3], [fx['rec1'], fx['rec2'], fx['rec3']]);
    final chart = Practice.chartOf(e0);
    final card = Practice.cardOf(e0, Practice.keyPoints(chart, Practice.focusIndex(chart, e0)), rec2, now: now);
    expect(card, fx['card']);
    expect(ResearchTools.validCard(card), isTrue);
    expect(
        [rec1, rec2, {...rec1, 'self': '還好'}, {...rec1, 'score': 6}, {...rec1, 'answers': [4]}, {...rec1, 'attempts': 0}, [1]]
            .map(Practice.validRecord)
            .toList(),
        fx['valid']);
    expect([Practice.status({Practice.keyOf(e0): rec2}, e0), Practice.status({}, e0)], fx['status']);
    expect(ResearchTools.validLearningEntry(Practice.keyOf(e0), {...rec2, 'score': 9}), isFalse);
  });
}
