/// 主題報告：對應 app/topics.py 與 mobile/ziwei.js 的 topicReport。
///
/// 「今年感情如何？」這類問題，依簡少年「流年 → 大限 → 本命」三步驟整理；
/// 星曜在該宮的講義解讀由介面另查知識庫。
library;

import 'patterns.dart';
import 'yindong.dart';
import 'ziwei.dart';

const List<String> steps = ['流年', '大限', '本命'];

/// 主題列分組（顯示用；PWA 的 app.js TOPIC_GROUPS 相同）。沒列到的主題放在「生活」最後。
const Map<String, List<String>> topicGroups = {
  '生活': ['career', 'wealth', 'study', 'documents', 'home', 'travel', 'health', 'safety', 'mind'],
  '關係': ['love', 'family', 'children', 'social', 'partner'],
};

/// 依 [topicGroups] 排好的主題：[(組名, 主題)]
List<(String, List<Map<String, dynamic>>)> topicGroupsOf(List<Map<String, dynamic>> topics) {
  final byId = {for (final t in topics) t['id'] as String: t};
  final listed = topicGroups.values.expand((e) => e).toSet();
  return [
    for (final g in topicGroups.entries)
      (
        g.key,
        [
          for (final id in g.value)
            if (byId[id] != null) byId[id]!,
          if (g.key == '生活')
            for (final t in topics)
              if (!listed.contains(t['id'])) t,
        ]
      ),
  ];
}
const Set<String> _shapolang = {'七殺', '破軍', '貪狼'};

String verdict(int good, int bad, Map<String, dynamic> data) {
  final v = {
    for (final x in (data['verdicts'] as List).cast<Map<String, dynamic>>())
      x['when'] as String: x['text'] as String,
  };
  if (bad >= 3 && bad > good) return v['凶≥3且凶>吉']!;
  if (good >= 3 && good > bad) return v['吉≥3且吉>凶']!;
  if (good >= 3 && bad >= 3) return v['吉≥3且凶≥3']!;
  return v['其他']!;
}

List<String> _found(List<List<Item>> items, List<int> indices, Set<String> wanted) {
  final out = <String>[];
  for (final i in indices) {
    for (final x in items[i]) {
      if (wanted.contains(x.$2) && !out.contains(x.$3)) out.add(x.$3);
    }
  }
  return out;
}

class Step {
  Step(this.layer, this.index, this.mainStars, this.borrowed, this.brightness, this.hua, this.bad,
      this.good, this.patterns);
  final String layer;
  final int index;
  final List<String> mainStars, borrowed;
  final Map<String, String> brightness;
  final List<String> hua, bad, good;
  final List<(String, String)> patterns; // (格局名, 吉凶)
  String get zhi => zhiChars[index];
}

class Factor {
  Factor(this.label, this.kind, this.found);
  final String label, kind;
  final List<String> found;
}

class Remedy {
  Remedy(this.layer, this.star, this.index, this.entries);
  final String layer, star;
  final int index;
  final List<Map<String, dynamic>> entries;
}

class TopicPalace {
  TopicPalace(this.name, this.steps, this.bad, this.good, this.factors, this.remedies);
  final String name;
  final List<Step> steps;
  final TopicCheck bad, good;
  final List<Factor> factors;
  final List<Remedy> remedies;
}

class Related {
  Related(this.name, this.index, this.bad, this.good, this.found);
  final String name;
  final int index, bad, good;
  final List<String>? found;
}

class TopicReport {
  TopicReport(this.id, this.title, this.question, this.year, this.age, this.directions,
      this.verdict, this.palaces, this.related, this.notes, this.teaching, this.source,
      {this.scope = '流年', this.label = ''});
  final String id, title, question;

  /// 時間層（流年／大限／流月）與顯示標籤（流年為年份，大限如「34-43歲」，流月如「3月 戊辰」）
  final String scope, label;
  final int year, age;
  final List<String> directions;
  final String verdict;
  final List<TopicPalace> palaces;
  final List<Related> related;
  final List<String> notes;
  final String teaching;
  final Map<String, dynamic> source;
}

/// 問題句的「今年」依時間層換掉（今年感情如何？→ 這十年感情如何？）
String scopeQuestion(TopicReport r) => r.scope == '流年'
    ? r.question
    : r.question.replaceFirst('今年', r.scope == '大限' ? '這十年' : '這個月');

/// 報告的時間說明：2026年（虛歲 37）／大限 34-43歲／2026年 農曆 3月 壬辰
String scopeHeading(TopicReport r) => switch (r.scope) {
      '大限' => '大限 ${r.label}',
      '流月' => '${r.year}年 農曆 ${r.label}',
      _ => '${r.year}年（虛歲 ${r.age}）',
    };

/// 結論句的「這一年」依時間層換掉；大限版只有兩代
const Map<String, String> _periodWord = {'流年': '這一年', '大限': '這十年', '流月': '這個月'};

String scopeVerdict(String text, String scope) {
  final t = text.replaceFirst('這一年', _periodWord[scope]!);
  return scope == '大限' ? t.replaceAll('三代', '兩代') : t;
}

TopicReport topicReport(Chart chart, int year, String topicId, Map<String, dynamic> data,
    Map<String, dynamic> patData,
    {String scope = '流年', int? month, bool leap = false}) {
  final t = (data['topics'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((x) => x['id'] == topicId);
  final (ov, chain) = scopeChain(chart, year, scope: scope, month: month, leap: leap);
  final order = ['本命', for (final (l, _) in chain) l];
  final stepsOrder = order.reversed.toList();
  final names = <String, Map<int, String>>{
    '本命': {for (final p in chart.palaces) p.index: p.name},
    for (final (l, per) in chain) l: per.names,
  };
  final (top, topPer) = chain.last;
  final full = chainItems(chart, chain);
  final upto = {for (final layer in order) layer: chainItems(chart, chain, order.indexOf(layer))};
  final hits = {
    for (final layer in order) layer: findPatterns(chart, patData, boardTokens(upto[layer]!)),
  };
  int idxIn(String layer, String name) => names[layer]!.entries.firstWhere((e) => e.value == name).key;
  final remedyData = data['remedies'] as Map<String, dynamic>;
  final natalSihua = <String, String>{
    for (final p in chart.palaces) ...p.sihuaMarks,
  };

  final palaces = <TopicPalace>[];
  for (final name in (t['palaces'] as List).cast<String>()) {
    final bad = topicCheck(chart, year, name, '凶', scope, month, leap);
    final good = topicCheck(chart, year, name, '吉', scope, month, leap);
    final stepList = [
      for (final layer in stepsOrder)
        () {
          final i = idxIn(layer, name);
          final sg = signs(upto[layer]!, i);
          final mains = chart.palaces[i].stars.where(mainStars.contains).toList();
          final borrowed = mains.isNotEmpty
              ? <String>[]
              : chart.palaces[opposite(i)].stars.where(mainStars.contains).toList();
          return Step(
            layer,
            i,
            mains,
            borrowed,
            {for (final s in mains) s: chart.palaces[i].brightness[s] ?? ''},
            [
              for (final x in upto[layer]![i])
                if (x.$2.startsWith('化')) x.$3,
            ],
            sg['凶']!,
            sg['吉']!,
            [
              for (final h in hits[layer]!)
                if (h.index == i) (h.name, h.kind),
            ],
          );
        }(),
    ];
    final szz = sanfangSizheng(idxIn(top, name));
    final factors = [
      for (final f in (t['factors'] as List).cast<Map<String, dynamic>>())
        Factor(f['label'] as String, f['kind'] as String,
            _found(full, szz, (f['items'] as List).cast<String>().toSet())),
    ];
    Map<String, String> inv(Map<String, String> m) => {for (final mk in ['祿', '權', '科', '忌']) m[mk]!: mk};
    final remedies = <Remedy>[];
    for (final (layer, sh) in [
      ('本命', natalSihua),
      for (final (l, per) in chain) (l, inv(per.sihuaMap)),
    ]) {
      for (final e in sh.entries) {
        final p = chart.palaces.where((q) => q.stars.contains(e.key)).firstOrNull;
        if (e.value == '忌' && p != null && szz.contains(p.index) && remedyData[e.key] != null) {
          remedies.add(Remedy(layer, e.key, p.index,
              (remedyData[e.key] as List).cast<Map<String, dynamic>>()));
        }
      }
    }
    palaces.add(TopicPalace(name, stepList, bad, good, factors, remedies));
  }

  final main = palaces.first;
  final directions = (t['directions'] as List?)?.cast<String>() ?? const ['凶', '吉'];
  final goodScore = directions.contains('吉') ? main.good.score : 0;
  final rf = (t['factors'] as List)
      .cast<Map<String, dynamic>>()
      .where((f) => f['label'] == t['related_factor'])
      .firstOrNull;
  final related = [
    for (final rname in ((t['related'] as List?) ?? const []).cast<String>())
      () {
        final i = idxIn(top, rname);
        return Related(
          rname,
          i,
          topicCheck(chart, year, rname, '凶', scope, month, leap).score,
          topicCheck(chart, year, rname, '吉', scope, month, leap).score,
          rf == null ? null : _found(full, [i], (rf['items'] as List).cast<String>().toSet()),
        );
      }(),
  ];
  final notes = <String>[];
  if (t['decade_ming_shapolang'] == true) {
    final dm = chart.palaces[ov.decade.mingIndex].stars.where(_shapolang.contains).toList();
    if (dm.isNotEmpty) notes.add('大限命宮有${dm.join('、')}（殺破狼），這十年工作波動加劇。');
  }
  final (_, strengthNote) = palaceStrengthSummary(chart, idxIn(top, main.name), '$top${main.name}');
  if (strengthNote.isNotEmpty) notes.add(strengthNote);
  return TopicReport(
    t['id'] as String,
    t['title'] as String,
    t['question'] as String,
    year,
    ov.age,
    directions,
    scopeVerdict(verdict(goodScore, main.bad.score, data), scope),
    palaces,
    related,
    notes,
    t['note'] as String,
    t['source'] as Map<String, dynamic>,
    scope: scope,
    label: scope == '流年' ? '$year' : topPer.label,
  );
}
