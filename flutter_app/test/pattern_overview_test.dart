// 本盤格局總覽：分類、排序、宮位分布與流年標記；預期值與 PWA ziwei.js patternOverview 對跑結果一致
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/pattern_overview.dart';
import 'package:ziwei/patterns.dart' as pt;
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  final data = jsonDecode(File('assets/patterns.json').readAsStringSync()) as Map<String, dynamic>;
  String line(PatternOverview o) =>
      o.items.map((e) => '${e.hit.name}@${e.hit.palace}${e.hit.borrowed ? '*' : ''}').join(' ');

  // [生辰, 總數, 吉, 凶, 中, 借星, 清單]（清單由 node 以 mobile/ziwei.js 產生）
  final cases = [
    ([1990, 7, 12, 4, 56, '男'], 18, 11, 7, 0, 4,
        '機月同梁@命宮* 日照雷門@夫妻 吉化相夾@子女 月朗天門@遷移 日月夾@交友* 吉化相夾@田宅* 祿馬交馳@田宅 昌曲夾@福德 明珠出海@福德 府相朝垣@父母 極向離明@父母 火鈴夾@兄弟 祿逢沖破@夫妻 昌貪／曲貪@疾厄 泛水桃花@疾厄 祿逢沖破@官祿* 祿逢沖破@田宅 祿空馬倒@田宅'),
    ([1992, 4, 6, 7, 34, '男'], 13, 10, 2, 1, 5,
        '機月同梁@命宮 巨日同宮@財帛* 日月夾@疾厄* 昌曲夾@疾厄 左右夾@疾厄 吉化相夾@交友 魁鉞夾@官祿 陽梁昌祿@福德* 巨日同宮@福德 日月夾@父母 祿逢沖破@兄弟 十惡格@遷移* 梁馬飄蕩@夫妻*'),
    ([1985, 11, 3, 22, 10, '女'], 19, 12, 3, 4, 5,
        '權祿巡逢@命宮* 機月同梁@命宮* 財蔭夾印@兄弟 吉化相夾@兄弟 明科暗祿@兄弟 雙祿交馳@夫妻 火貪／鈴貪@子女 陽梁昌祿@財帛 祿合鴛鴦@官祿* 府相朝垣@田宅 左右夾@福德 七殺仰斗@父母 祿逢沖破@夫妻* 祿逢沖破@官祿 祿空馬倒@官祿 空劫夾@命宮 梁馬飄蕩@命宮 巨機同臨@夫妻 巨機同臨@官祿*'),
  ];

  test('全盤格局依吉凶中與宮位排序，與 PWA 一致', () {
    for (final (b, total, ji, xiong, zhong, borrowed, expected) in cases) {
      final chart = zw.chartFromSolar(b[0] as int, b[1] as int, b[2] as int, b[3] as int, b[4] as int, b[5] as String);
      final o = buildPatternOverview(pt.findPatterns(chart, data, null, true));
      expect(o.total, total, reason: '$b');
      expect([o.count('吉'), o.count('凶'), o.count('中')], [ji, xiong, zhong], reason: '$b');
      expect(o.borrowedCount, borrowed, reason: '$b');
      expect(o.flowCount, 0);
      expect(line(o), expected, reason: '$b');
      expect(o.perPalace.values.fold<int>(0, (a, v) => a + v), total);
      expect(o.filter(kind: '凶').every((e) => e.hit.kind == '凶'), isTrue);
    }
  });

  test('宮位分布依宮位順序，篩選可同時指定吉凶與宮位', () {
    final chart = zw.chartFromSolar(1985, 11, 3, 22, 10, '女');
    final o = buildPatternOverview(pt.findPatterns(chart, data, null, true));
    final dist = [for (final e in o.perPalace.entries) '${chart.palaces[e.key].name}${e.value}'];
    expect(dist, ['命宮4', '兄弟3', '夫妻3', '子女1', '財帛1', '官祿4', '田宅1', '福德1', '父母1']);
    final guan = chart.palaces.indexWhere((p) => p.name == '官祿');
    expect(o.filter(kind: '凶', palace: guan).map((e) => e.hit.name), ['祿逢沖破', '祿空馬倒']);
  });

  test('疊入運限才成立的格局標為流年', () {
    final natal = [pt.PatternHit('a', '甲格', '吉', 0, '命宮', '', const {})];
    final all = [...natal, pt.PatternHit('b', '雙忌夾', '凶', 3, '子女', '', const {})];
    final o = buildPatternOverview(natal, all);
    expect(o.items.map((e) => (e.hit.id, e.flow)), [('a', false), ('b', true)]);
    expect(o.flowCount, 1);
  });
}
