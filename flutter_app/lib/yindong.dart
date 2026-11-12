/// 三代論與引動：對應 app/yindong.py 與 mobile/ziwei.js 的 topicCheck／yearOverview。
///
/// 徵兆的判定是本專案的簡化規則（講義未給量化定義）：
///   凶：本宮或對宮見化忌；或本宮見煞（四煞、空劫、大羊大陀、年羊年陀）
///   吉：本宮或對宮見化祿、化權、化科、祿存（含大祿、年祿）
library;

import 'patterns.dart';
import 'ziwei.dart';

const List<String> layerNames = ['本命', '大限', '流年'];
const Set<String> _sha = {'擎羊', '陀羅', '火星', '鈴星', '地空', '地劫', '大羊', '大陀', '年羊', '年陀'};
const Set<String> _lu = {'祿存', '大祿', '年祿'};
const List<String> _marks = ['祿', '權', '科', '忌'];

/// 疊盤的一個記號：層、記號（化忌、擎羊、大羊、武曲化忌…）、說明
typedef Item = (String layer, String token, String desc);

Palace? _palaceOf(Chart chart, String star) {
  for (final p in chart.palaces) {
    if (p.stars.contains(star)) return p;
  }
  return null;
}

/// 疊盤：每宮的記號；upto 決定疊到哪一層
List<List<Item>> layerItems(Overlay ov, [String upto = '流年']) {
  final n = layerNames.indexOf(upto) + 1;
  final out = List.generate(12, (_) => <Item>[]);
  for (final p in ov.chart.palaces) {
    for (final s in p.stars) {
      out[p.index].add(('本命', s, s));
    }
    for (final e in p.sihuaMarks.entries) {
      final d = '${e.key}化${e.value}';
      out[p.index].addAll([('本命', '化${e.value}', d), ('本命', d, d)]);
    }
  }
  final periods = [('大限', ov.decade), ('流年', ov.annual)];
  for (final (layer, per) in periods.take(n - 1)) {
    for (final mk in _marks) {
      final s = per.sihuaMap[mk]!;
      final p = _palaceOf(ov.chart, s);
      if (p != null) {
        final d = '$layer$s化$mk';
        out[p.index].addAll([(layer, '化$mk', d), (layer, '$s化$mk', d)]);
      }
    }
    for (final e in per.stars.entries) {
      out[e.value].add((layer, e.key, e.key));
    }
  }
  return out;
}

Board boardTokens(List<List<Item>> items) => [
      for (final cell in items) [for (final x in cell) x.$2]
    ];

Map<String, List<String>> signs(List<List<Item>> items, int i) {
  final here = items[i];
  final both = [...here, ...items[opposite(i)]];
  return {
    '凶': [
      for (final x in both)
        if (x.$2 == '化忌') x.$3,
      for (final x in here)
        if (_sha.contains(x.$2)) x.$3,
    ],
    '吉': [
      for (final x in both)
        if (const ['化祿', '化權', '化科'].contains(x.$2) || _lu.contains(x.$2)) x.$3,
    ],
  };
}

class StackHit {
  StackHit(this.index, this.kind, this.items);
  final int index;
  final String kind;
  final List<String> items;
}

List<StackHit> stacks(List<List<Item>> items) {
  final kinds = <(String, bool Function(String))>[
    ('疊忌', (t) => t == '化忌'),
    ('疊祿', (t) => t == '化祿' || _lu.contains(t)),
    ('煞疊煞', (t) => _sha.contains(t)),
  ];
  final out = <StackHit>[];
  for (var i = 0; i < 12; i++) {
    final cell = items[i];
    for (final (kind, f) in kinds) {
      final hit = cell.where((x) => f(x.$2)).toList();
      if (hit.map((x) => x.$1).toSet().length >= 2) {
        out.add(StackHit(i, kind, [for (final x in hit) x.$3]));
      }
    }
    final hua = cell.where((x) => x.$2.startsWith('化')).toList();
    if (hua.map((x) => x.$1).toSet().length >= 2) {
      out.add(StackHit(i, '四化疊四化', [for (final x in hua) x.$3]));
    }
  }
  return out;
}

/// 災宮（兩個以上化忌）／祿宮（兩個以上化祿或祿存）
List<int> disasterPalaces(List<List<Item>> items, [String kind = '凶']) {
  bool want(String t) => kind == '凶' ? t == '化忌' : (t == '化祿' || _lu.contains(t));
  return [
    for (var i = 0; i < 12; i++)
      if (items[i].where((x) => want(x.$2)).length >= 2) i,
  ];
}

/// 雙忌找餘忌：(災宮, [(宮位, 說明)])
List<(int, List<(int, String)>)> yuji(List<List<Item>> items) {
  final ji = <(int, String)>[
    for (var i = 0; i < 12; i++)
      for (final x in items[i])
        if (x.$2 == '化忌') (i, x.$3),
  ];
  final zs = {for (final j in ji) j.$1}.where((i) => ji.where((j) => j.$1 == i).length >= 2).toList()
    ..sort();
  return [
    for (final z in zs)
      if (ji.any((j) => j.$1 != z)) (z, ji.where((j) => j.$1 != z).toList()),
  ];
}

class YearOverview {
  YearOverview(this.year, this.age, this.mingMing, this.annualMingOn, this.decadeMingOn,
      this.stacks, this.yuji, this.newPatterns);
  final int year, age;
  final bool mingMing;
  final Map<String, String> annualMingOn;
  final String decadeMingOn;
  final List<StackHit> stacks;
  final List<(int, List<(int, String)>)> yuji;
  final List<PatternHit> newPatterns;
}

YearOverview yearOverview(Chart chart, int year, [Map<String, dynamic>? patData]) {
  final ov = overlay(chart, year);
  final items = layerItems(ov);
  var newPatterns = <PatternHit>[];
  if (patData != null) {
    final natal = {for (final h in findPatterns(chart, patData)) '${h.id}@${h.index}'};
    newPatterns = findPatterns(chart, patData, boardTokens(items))
        .where((h) => !natal.contains('${h.id}@${h.index}'))
        .toList();
  }
  return YearOverview(
    year,
    ov.age,
    ov.decade.mingIndex == ov.annual.mingIndex,
    {'本命': chart.palaces[ov.annual.mingIndex].name, '大限': ov.decade.nameAt(ov.annual.mingIndex)},
    chart.palaces[ov.decade.mingIndex].name,
    stacks(items),
    yuji(items),
    newPatterns,
  );
}

class LayerSign {
  LayerSign(this.layer, this.index, this.signs, this.ok);
  final String layer;
  final int index;
  final Map<String, List<String>> signs;
  final bool ok;
}

class Rule {
  Rule(this.rule, this.ok, this.detail);
  final String rule;
  final bool ok;
  final String detail;
}

class TopicCheck {
  TopicCheck(this.year, this.topic, this.direction, this.layers, this.rules);
  final int year;
  final String topic, direction;
  final List<LayerSign> layers;
  final List<Rule> rules;
  int get score => rules.where((r) => r.ok).length;
}

int _indexOfName(Map<int, String> names, String name) =>
    names.entries.firstWhere((e) => e.value == name).key;

/// 主題判斷式：topic 宮名、direction 凶／吉
TopicCheck topicCheck(Chart chart, int year, String topic, [String direction = '凶']) {
  topic = palaceName(topic);
  final shown = pn(topic); // 顯示用宮名；比對一律用內部名稱 topic
  final ov = overlay(chart, year);
  final natalNames = {for (final p in chart.palaces) p.index: p.name};
  final names = {'本命': natalNames, '大限': ov.decade.names, '流年': ov.annual.names};
  final full = layerItems(ov);

  final layers = [
    for (final layer in layerNames)
      () {
        final i = _indexOfName(names[layer]!, topic);
        final sg = signs(layerItems(ov, layer), i);
        return LayerSign(layer, i, sg, sg[direction]!.isNotEmpty);
      }(),
  ];

  final dIdx = _indexOfName(ov.decade.names, topic);
  final aIdx = _indexOfName(ov.annual.names, topic);
  final nIdx = _indexOfName(natalNames, topic);
  final line = {dIdx, opposite(dIdx), nIdx, opposite(nIdx)};
  final annualHua = <(int, String)>[
    for (final mk in _marks)
      if (_palaceOf(chart, ov.annual.sihuaMap[mk]!) case final p?)
        (p.index, '流年${ov.annual.sihuaMap[mk]}化$mk'),
  ];
  final huaIn = [
    for (final x in annualHua)
      if (line.contains(x.$1)) x.$2,
  ];

  final zaiHit = <(int, List<String>)>[];
  for (final z in disasterPalaces(full, direction)) {
    final zl = {z, opposite(z)};
    final why = <String>[
      if (zl.contains(ov.annual.mingIndex)) '流年命宮',
      for (final x in annualHua)
        if (x.$1 == z) x.$2,
      if (zl.contains(aIdx) || zl.contains(opposite(aIdx))) '流年$shown線',
    ];
    if (why.isNotEmpty) zaiHit.add((z, why));
  }

  final zaiName = direction == '凶' ? '災宮' : '祿宮';
  final rules = [
    Rule('三代論', layers.every((x) => x.ok),
        layers.map((x) => '${x.layer}$shown${x.ok ? '✓' : '✗'}').join('、')),
    Rule('命踩關鍵宮位', ov.annual.mingIndex == dIdx,
        '流年命宮在${zhiChars[ov.annual.mingIndex]}，大限$shown在${zhiChars[dIdx]}'),
    Rule('流年四化引動', huaIn.isNotEmpty,
        huaIn.isEmpty ? '流年四化未入大限或本命$shown線' : huaIn.join('、')),
    Rule(
        direction == '凶' ? '引動災宮' : '引動祿宮',
        zaiHit.isNotEmpty,
        zaiHit.isEmpty
            ? '無$zaiName或未被引動'
            : zaiHit.map((z) => '${zhiChars[z.$1]}宮由${z.$2.join('、')}引動').join('；')),
  ];
  return TopicCheck(year, topic, direction, layers, rules);
}
