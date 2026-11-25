/// 對跑：Dart 引擎 vs Python 引擎（105 張盤）
///
/// 用法（不需要 flutter）：dart run tool/parity.dart
library;

import 'dart:convert';
import 'dart:io';

import '../lib/overlay_rules.dart' as orl;
import '../lib/patterns.dart';
import '../lib/relations.dart' as rl;
import '../lib/time_stack.dart' as ts;
import '../lib/topics.dart';
import '../lib/yindong.dart';
import '../lib/ziwei.dart';

/// 鍵排序後的 JSON，用於整份比對
String canon(Object? v) {
  if (v is List) return '[${v.map(canon).join(',')}]';
  if (v is Map) {
    final keys = v.keys.map((k) => k.toString()).toList()..sort();
    return '{${keys.map((k) => '${jsonEncode(k)}:${canon(v[k])}').join(',')}}';
  }
  return jsonEncode(v);
}

/// 主題報告轉成與 Python topic_report 相同的 JSON 結構
Map<String, Object?> reportJson(TopicReport r) {
  List<List<Object>> rules(TopicCheck tc) => [for (final x in tc.rules) [x.rule, x.ok, x.detail]];
  return {
    'id': r.id, 'title': r.title, 'question': r.question, 'year': r.year, 'age': r.age,
    'scope': r.scope, 'label': r.label,
    'directions': r.directions, 'verdict': r.verdict,
    'palaces': [
      for (final p in r.palaces)
        {
          'name': p.name,
          'steps': [
            for (final s in p.steps)
              {
                'layer': s.layer, 'index': s.index, 'zhi': s.zhi, 'main_stars': s.mainStars,
                'borrowed': s.borrowed, 'brightness': s.brightness, 'hua': s.hua, 'bad': s.bad,
                'good': s.good, 'patterns': [for (final x in s.patterns) [x.$1, x.$2]],
              }
          ],
          'bad': {'score': p.bad.score, 'rules': rules(p.bad)},
          'good': {'score': p.good.score, 'rules': rules(p.good)},
          'factors': [for (final f in p.factors) {'label': f.label, 'kind': f.kind, 'found': f.found}],
          'remedies': [
            for (final m in p.remedies)
              {'layer': m.layer, 'star': m.star, 'index': m.index, 'entries': m.entries}
          ],
        }
    ],
    'related': [
      for (final x in r.related)
        {'name': x.name, 'index': x.index, 'bad': x.bad, 'good': x.good, if (x.found != null) 'found': x.found}
    ],
    'notes': r.notes,
  };
}

int main() {
  final file = File('../app/fixtures/expected.json');
  if (!file.existsSync()) {
    stderr.writeln('找不到 ../app/fixtures/expected.json（先跑 python tools/make_parity_cases.py）');
    return 2;
  }
  final cases = jsonDecode(file.readAsStringSync()) as List;
  final ovrData = jsonDecode(File('../knowledge/overlay_rules.json').readAsStringSync()) as Map<String, dynamic>;
  final patData = jsonDecode(File('assets/patterns.json').readAsStringSync())
      as Map<String, dynamic>;
  final topData = jsonDecode(File('assets/topics.json').readAsStringSync())
      as Map<String, dynamic>;

  final fails = <String>[];
  void check(bool cond, String msg) {
    if (!cond) fails.add(msg);
  }

  for (final raw in cases) {
    final c = raw as Map<String, dynamic>;
    final input = c['input'] as Map<String, dynamic>;
    final chart = chartFromSolar(
      input['y'] as int,
      input['m'] as int,
      input['d'] as int,
      input['h'] as int,
      input['mi'] as int,
      input['g'] as String,
    );
    final tag = '${input['y']}-${input['m']}-${input['d']} '
        '${input['h']}:${input['mi']} ${input['g']}';

    final lunar = c['lunar'] as List;
    check(
      chart.lunar.year == lunar[0] &&
          chart.lunar.month == lunar[1] &&
          chart.lunar.day == lunar[2] &&
          chart.lunar.isLeap == lunar[3],
      '$tag 農曆不符',
    );
    check(chart.yearGz == c['year_gz'], '$tag 年干支不符');
    check(chart.mingIndex == c['ming'], '$tag 命宮不符');
    check(chart.shenIndex == c['shen'], '$tag 身宮不符');
    check(chart.bureau == c['bureau'], '$tag 五行局不符');
    check(chart.ziweiIndex == c['ziwei'], '$tag 紫微位置不符');

    final palaces = c['palaces'] as List;
    for (var i = 0; i < 12; i++) {
      final js = chart.palaces[i];
      final py = palaces[i] as Map<String, dynamic>;
      check(js.name == py['name'], '$tag $i 宮名不符');
      check(js.gan == py['gan'], '$tag $i 宮干不符');
      final pyStars = (py['stars'] as List).cast<String>().toList()..sort();
      final myStars = [...js.stars]..sort();
      check(myStars.join(',') == pyStars.join(','), '$tag $i 星曜不符');
      check(
          jsonEncode(js.sihuaMarks) == jsonEncode(py['sihua']), '$tag $i 四化不符');
      final dec = py['decade'];
      check(jsonEncode(js.decade) == jsonEncode(dec), '$tag $i 大限不符');
      check(jsonEncode(js.brightness) == jsonEncode(py['brightness']), '$tag $i 廟旺不符');
      check(jsonEncode(borrowedStars(chart, i)) == jsonEncode(py['borrowed']),
          '$tag $i 借對宮不符');
    }
    final rel = c['relative'] as Map<String, dynamic>;
    for (final k in rel.keys) {
      check(relativePalace(chart, k).index == rel[k], '$tag $k 宮位轉換不符');
    }
    final inf = [
      for (final (j, r, w) in influence(chart.mingIndex)) [j, r, w]
    ];
    check(jsonEncode(inf) == jsonEncode(c['influence']), '$tag 影響範圍不符');
    // 三代論與引動
    final yd = c['yindong'] as Map<String, dynamic>;
    final o = yearOverview(chart, c['year'] as int, patData);
    check(o.mingMing == yd['ming_ming'], '$tag 命宮疊命宮不符');
    check(jsonEncode(o.annualMingOn) == jsonEncode(yd['annual_ming_on']) &&
        o.decadeMingOn == yd['decade_ming_on'], '$tag 命宮所踩宮位不符');
    check(jsonEncode([for (final s in o.stacks) [s.index, s.kind, s.items]]) ==
        jsonEncode(yd['stacks']), '$tag 疊星不符');
    check(jsonEncode([
          for (final y in o.yuji) [y.$1, [for (final r in y.$2) [r.$1, r.$2]]]
        ]) == jsonEncode(yd['yuji']), '$tag 雙忌找餘忌不符');
    check(jsonEncode([for (final h in o.newPatterns) [h.index, h.id]]) ==
        jsonEncode(yd['new_patterns']), '$tag 流年新增格局不符');
    for (final raw in (yd['topics'] as List)) {
      final t = raw as List;
      final tc = topicCheck(chart, c['year'] as int, t[0] as String, t[1] as String);
      check(jsonEncode([for (final r in tc.rules) [r.rule, r.ok, r.detail]]) == jsonEncode(t[2]),
          '$tag ${t[0]}${t[1]} 判斷式不符');
      check(jsonEncode([
            for (final x in tc.layers) [x.layer, x.index, x.signs['凶'], x.signs['吉']]
          ]) == jsonEncode(t[3]), '$tag ${t[0]}${t[1]} 三代徵兆不符');
    }
    // 主題報告：整份（鍵排序後）逐字比對
    final topic = c['topic'] as Map<String, dynamic>;
    final tr = topicReport(chart, c['year'] as int, topic['id'] as String, topData, patData);
    check(canon(reportJson(tr)) == canon(topic), '$tag 主題報告 ${topic['id']} 不符');
    // 0.29.0 時間層：大限版、流月版（月份 = 序號 % 12 + 1，與 tools/make_parity_cases.py 相同）
    for (final (key, scope) in [('topic_decade', '大限'), ('topic_month', '流月')]) {
      final exp = c[key] as Map<String, dynamic>?;
      if (exp == null) continue;
      final month = scope == '流月'
          ? int.parse(RegExp(r'^閏?(\d+)月').firstMatch(exp['label'] as String)!.group(1)!)
          : null;
      final got = topicReport(chart, c['year'] as int, exp['id'] as String, topData, patData,
          scope: scope, month: month);
      check(canon(reportJson(got)) == canon(exp), '$tag $scope版主題報告 ${exp['id']} 不符');
    }
    final pats = [for (final h in findPatterns(chart, patData)) [h.index, h.id]];
    check(jsonEncode(pats) == jsonEncode(c['patterns']), '$tag 格局不符');

    final ovPy = c['overlay'] as Map<String, dynamic>;
    final ov = overlay(chart, c['year'] as int);
    // 0.51.0 時間尺度疊併（每盤兩個尺度；農曆月、日、時支依序號）
    if (c['time_stack'] case final Map exp) {
      final n = cases.indexOf(raw);
      final ps = ts.stackPeriods(chart, c['year'] as int, month: n % 12 + 1, day: n % 28 + 1, hourZhi: n % 12);
      for (final sc in exp.keys) {
        final g = canon(ts.timeStack(chart, sc as String, ps).toJson()), e = canon(exp[sc]);
        check(g == e, '$tag 時間疊併 $sc 不符\n  ${g.substring(0, 300)}\n  ${e.substring(0, 300)}');
      }
    }
    // 0.49.0 宮位四面（三方四正・三合拱・夾宮・暗合）
    if (c['relations'] case final List exp) {
      final n = cases.indexOf(raw);
      final ly = rl.relationLayers(chart, ov);
      final got = [
        rl.palaceRelations(chart, n % 12),
        rl.palaceRelations(chart, chart.mingIndex, ly),
        rl.palaceRelations(chart, (n * 5 + 3) % 12, ly),
      ];
      for (var k = 0; k < 3; k++) {
        final g = canon(got[k].toJson()), e = canon(exp[k]);
        check(g == e, '$tag 宮位四面 #$k 不符\n  $g\n  $e');
      }
    }
    // 疊宮規則（進階班）：連續 12 年命中與暗合示例
    final ovr = c['overlay_rules'] as Map<String, dynamic>;
    final stackGot = [
      for (var y = c['year'] as int; y < (c['year'] as int) + 12; y++)
        for (final h in orl.overlayRuleHits(chart, overlay(chart, y), ovrData)) [y, h.$1, h.$2['id']]
    ];
    check(jsonEncode(stackGot) == jsonEncode(ovr['stack']), '$tag 疊宮規則命中不符 ${jsonEncode(stackGot)}');
    check(jsonEncode(orl.anheRuleIndex(chart, ovrData)) == jsonEncode(ovr['anhe']), '$tag 暗合示例不符');
    check(ov.age == ovPy['age'], '$tag 虛歲不符');
    // 童限（起運前虛歲 1–5）
    for (var age = 1; age <= 6; age++) {
      final t = tongxianOf(chart, age);
      final py = (c['tongxian'] as List)[age - 1] as List?;
      final ok = t == null
          ? py == null
          : py != null &&
              t.mingIndex == py[1] &&
              t.gz == py[2] &&
              t.label == py[3] &&
              (py[4] as Map).entries.every((e) => t.sihuaMap[e.value] == e.key) &&
              (py[5] as Map).length == t.stars.length &&
              (py[5] as Map).entries.every((e) => t.stars[e.key] == e.value);
      check(ok, '$tag 童限虛歲$age不符');
    }
    check(overlay(chart, chart.lunar.year).decade.label == c['birth_year_decade'], '$tag 出生年疊盤大限標籤不符');
    check(ov.decade.mingIndex == (ovPy['decade'] as List)[0], '$tag 大限命宮不符');
    check(ov.decade.gz == (ovPy['decade'] as List)[1], '$tag 大限干支不符');
    check(ov.decade.label == (ovPy['decade'] as List)[2], '$tag 大限標籤不符');
    check(ov.annual.mingIndex == (ovPy['annual'] as List)[0], '$tag 流年命宮不符');
    check(ov.annual.gz == (ovPy['annual'] as List)[1], '$tag 流年干支不符');
    check(ov.small.mingIndex == ovPy['small'], '$tag 小限不符');
    check(ov.doujunIndex == ovPy['doujun'], '$tag 斗君不符');
    check(ov.months[1] == ovPy['month1'], '$tag 流月不符');
    // Python 的四化為 星->標記；Dart 的 sihuaMap 為 標記->星，比對前先反轉
    Map<String, String> inv(Map<String, String> m) => {for (final e in m.entries) e.value: e.key};
    bool sameMap(Map a, Map b) =>
        a.length == b.length && a.keys.every((k) => b[k] == a[k]);
    check(sameMap(inv(ov.decade.sihuaMap), ovPy['decade_sihua'] as Map), '$tag 大限四化不符');
    check(sameMap(inv(ov.annual.sihuaMap), ovPy['annual_sihua'] as Map), '$tag 流年四化不符');
    check(sameMap(ov.decade.stars, ovPy['decade_stars'] as Map), '$tag 大限流曜不符');
    check(sameMap(ov.annual.stars, ovPy['annual_stars'] as Map), '$tag 流年流曜不符');
    final alt = chartFromSolar(input['y'] as int, input['m'] as int, input['d'] as int,
        input['h'] as int, input['mi'] as int, input['g'] as String, geng: '陽武陰同');
    final ovAlt = overlay(alt, c['year'] as int);
    final altPy = c['alt_geng'] as Map<String, dynamic>;
    for (var i = 0; i < 12; i++) {
      check(sameMap(alt.palaces[i].sihuaMarks, (altPy['sihua'] as List)[i] as Map),
          '$tag $i 陽武陰同 生年四化不符');
    }
    check(sameMap(inv(ovAlt.decade.sihuaMap), altPy['decade_sihua'] as Map), '$tag 陽武陰同 大限四化不符');
    check(sameMap(inv(ovAlt.annual.sihuaMap), altPy['annual_sihua'] as Map), '$tag 陽武陰同 流年四化不符');
  }

  // 格局正反盤面（app/fixtures/pattern_boards.json）：涵蓋全部格局
  final pb = jsonDecode(File('../app/fixtures/pattern_boards.json').readAsStringSync())
      as Map<String, dynamic>;
  final names = (pb['names'] as List).cast<String>();
  final m = PatternMatcher(patData);
  final pats = {
    for (final p in (patData['patterns'] as List).cast<Map<String, dynamic>>()) p['id']: p
  };
  Board toBoard(List raw) => [for (final cell in raw) (cell as List).cast<String>()];
  for (final raw in (pb['cases'] as List).cast<Map<String, dynamic>>()) {
    final pat = pats[raw['id']]!;
    final got = [for (final i in m.match(pat, toBoard(raw['pos'] as List), names)) zhiChars[i]];
    check(jsonEncode(got) == jsonEncode(raw['want']), '格局 ${raw['id']} 應命中 ${raw['want']}');
    check(m.match(pat, toBoard(raw['neg'] as List), names).isEmpty, '格局 ${raw['id']} 不應命中');
  }

  final status = fails.isEmpty ? 'PASS' : 'FAIL';
  stdout.writeln('$status  ${fails.length} problems / ${cases.length} charts');
  for (final f in fails.take(12)) {
    stdout.writeln(' - $f');
  }
  return fails.isEmpty ? 0 : 1;
}
