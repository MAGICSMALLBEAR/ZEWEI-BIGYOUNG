// 看盤題庫：與 PWA mobile/quiz_test.mjs 同一份 app/fixtures/quiz_questions.json 對跑（題目、選項、正解、依據逐字相同）
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/kb.dart';
import 'package:ziwei/quiz.dart';
import 'package:ziwei/research_tools.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  final fx = jsonDecode(File('../app/fixtures/quiz_questions.json').readAsStringSync()) as Map<String, dynamic>;
  final quizAssets = QuizAssets(
    patterns: jsonDecode(File('assets/patterns.json').readAsStringSync()) as Map<String, dynamic>,
    overlayRules: jsonDecode(File('assets/overlay_rules.json').readAsStringSync()) as Map<String, dynamic>,
    kb: Kb.fromJsonString(File('assets/kb.json').readAsStringSync()),
  );
  zw.Chart chartOf(Map b) => zw.chartFromSolar(b['y'], b['m'], b['d'], b['h'], b['mi'], b['gender']);

  test('亂數與隨機生辰兩端相同', () {
    final r = Quiz.rng(42);
    expect([for (var i = 0; i < 8; i++) r()], fx['rngSeq']);
    final births = fx['births'] as List;
    for (var i = 0; i < births.length; i++) {
      final b = Quiz.randomBirth(1000 + i);
      expect({'y': b.y, 'm': b.m, 'd': b.d, 'h': b.h, 'mi': b.mi, 'gender': b.gender}, births[i]);
    }
  });

  test('40 張盤 × 8 種題型：題目、選項、正解、依據兩端逐字相同', () {
    final births = fx['births'] as List;
    final charts = [for (final b in births) chartOf(b as Map)];
    for (final c in fx['cases'] as List) {
      final q = Quiz.question(charts[c['birth'] as int], c['type'] as String, c['seed'] as int, year: 2026, quizAssets: quizAssets);
      expect(q?.toJson(), c['q'], reason: '第 ${c['birth']} 張 ${c['type']}');
    }
    for (final c in fx['nexts'] as List) {
      final q = Quiz.next(charts[c['birth'] as int], const ['flyJi', 'selfHua', 'flank', 'decadeJi'], c['seed'] as int, year: 2030);
      expect(q?.toJson(), c['q'], reason: 'next 第 ${c['birth']} 張');
    }
  });

  test('答錯變複習卡、答對率統計兩端相同', () {
    final births = fx['births'] as List;
    final c2 = (fx['cases'] as List)[2];
    final q = Quiz.question(chartOf(births[c2['birth']] as Map), c2['type'], c2['seed'], year: 2026)!;
    final now = DateTime.utc(2026, 11, 26, 2).toLocal(); // 同 quiz_test.mjs：台灣與 CI 都是同一天
    final card = Quiz.cardOf(q, '陳一號', now: now);
    expect(card, fx['card']);
    expect(ResearchTools.validCard(card), isTrue);
    Object? stat;
    for (final ok in [true, false, false, true]) {
      stat = Quiz.recorded(stat, ok, now: now);
    }
    expect(stat, fx['stat']);
    final l = fx['learning'] as Map;
    expect([for (final s in Quiz.stats(l)) {'id': s.id, 'name': s.name, 'attempts': s.attempts, 'correct': s.correct, 'rate': s.rate}],
        fx['stats']);
    final w = Quiz.weakest(l)!;
    expect({'id': w.id, 'name': w.name, 'attempts': w.attempts, 'correct': w.correct, 'rate': w.rate}, fx['weakest']);
    expect(
        [l['quiz-stat:flank'], l['quiz-stat:birthHua'], {'attempts': 1, 'correct': 1}, [1], {'attempts': -1, 'correct': 0, 'updatedAt': now.toUtc().toIso8601String()}]
            .map(Quiz.validStat)
            .toList(),
        fx['valid']);
  });
}
