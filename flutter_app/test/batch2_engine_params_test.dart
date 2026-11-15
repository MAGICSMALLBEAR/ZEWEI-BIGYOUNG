import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/fortune_curve_engine.dart';
import 'package:ziwei/patterns.dart' as pt;
import 'package:ziwei/topics.dart' as tp;
import 'package:ziwei/zeri.dart' as zr;
import 'package:ziwei/ziwei.dart' as zw;

Map<String, dynamic> _loadJson(String rel) =>
    jsonDecode(File(rel).readAsStringSync()) as Map<String, dynamic>;

void main() {
  final patData = _loadJson('assets/patterns.json');
  final topData = _loadJson('assets/topics.json');
  final chart = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');

  test('brightnessScore 與 wuxingRelation 及 palaceStrengthSummary', () {
    expect(zw.brightnessScore('廟'), 2.0);
    expect(zw.brightnessScore('陷'), -2.0);
    expect(zw.wuxingRelation('太陽', 2), ('宮生星', 1.0)); // 火 in 寅木 -> 木生火
    expect(zw.wuxingRelation('太陽', 0), ('宮剋星', -1.0)); // 火 in 子水 -> 水剋火
    expect(zw.wuxingRelation('天機', 3), ('比旺', 0.5)); // 木 in 卯木 -> 比旺

    final emptyIdx = chart.palaces.indexWhere(
        (p) => !p.stars.any(zw.mainStars.contains));
    if (emptyIdx >= 0) {
      final (s, note) = zw.palaceStrengthSummary(chart, emptyIdx);
      expect(note, contains('借 '));
      expect(s.isFinite, isTrue);
    }
  });

  test('空宮借星參與格局判定：預設不影響本命，開啟 includeBorrowed 可檢出借星格局', () {
    final p113 = zw.chartFromSolar(1992, 4, 6, 7, 34, '男');
    final direct = pt.findPatterns(p113, patData);
    final withBorrowed = pt.findPatterns(p113, patData, null, true);

    expect(direct.every((h) => !h.borrowed), isTrue);
    expect(withBorrowed.length, greaterThanOrEqualTo(direct.length));
    for (final d in direct) {
      expect(
          withBorrowed.any((h) => h.id == d.id && h.index == d.index && !h.borrowed),
          isTrue);
    }
    for (final b in withBorrowed.where((h) => h.borrowed)) {
      final rel = {
        ...zw.sanfangSizheng(b.index),
        ...zw.flanking(b.index),
        zw.anhe(b.index),
      };
      expect(
          rel.any((k) => !p113.palaces[k].stars.any(zw.mainStars.contains)),
          isTrue);
    }
  });

  test('大運走勢、擇日與主題報告納入廟旺利陷與五行生剋', () {
    final curve = FortuneCurveEngine.evaluate(chart);
    expect(curve.decadePoints.length, greaterThanOrEqualTo(8));
    expect(curve.annualPoints.length, 10);
    for (final dp in curve.decadePoints) {
      expect(dp.score, inInclusiveRange(30.0, 95.0));
    }

    final zd = zr.zeriDay(chart, 'money', 2026, 11, 10);
    final sum = zd.reasons.fold<int>(0, (acc, r) {
      final m = RegExp(r'([+-]\d+)$').firstMatch(r);
      return acc + int.parse(m!.group(1)!);
    });
    expect(zd.score, sum);

    final rep = tp.topicReport(chart, 2026, 'wealth', topData, patData);
    expect(rep.notes.any((n) => n.contains('【廟旺五行】')), isTrue);
  });
}
