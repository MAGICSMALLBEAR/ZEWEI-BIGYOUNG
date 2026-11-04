/// 格局判斷式：對應 app/patterns.py 與 mobile/ziwei.js 的 findPatterns。
///
/// 格局定義來自 assets/patterns.json（由 knowledge/patterns.json 複製）。
library;

import 'ziwei.dart';

typedef Board = List<List<String>>;

/// 本命盤面：每宮一串記號（星名、化X、星化X）
Board boardOf(Chart chart) => [
      for (final p in chart.palaces)
        [
          ...p.stars,
          for (final e in p.sihuaMarks.entries) ...['化${e.value}', '${e.key}化${e.value}'],
        ],
    ];

class PatternHit {
  PatternHit(this.id, this.name, this.kind, this.index, this.palace,
      this.reading, this.source);
  final String id, name, kind;
  final int index;
  final String palace, reading;
  final Map<String, dynamic> source;
}

class PatternMatcher {
  PatternMatcher(this.data)
      : groups = {
          for (final e in (data['groups'] as Map<String, dynamic>? ?? {}).entries)
            e.key: (e.value as List).cast<String>(),
        };

  final Map<String, dynamic> data;
  final Map<String, List<String>> groups;

  List<String> _expand(String item) =>
      item.startsWith('@') ? groups[item.substring(1)]! : [item];

  bool _has(List<String> tokens, String item) =>
      _expand(item).any(tokens.contains);

  List<int> _palaces(String where, int i) => switch (where) {
        'self' => [i],
        'opp' => [opposite(i)],
        'self_opp' => [i, opposite(i)],
        'sanfang' => sanhe(i),
        'szz' => sanfangSizheng(i),
        'anhe' => [anhe(i)],
        'flank' => flanking(i),
        _ => throw ArgumentError('未知的位置: $where'),
      };

  bool cond(Map<String, dynamic> c, Board board, int i) {
    if (c['not'] != null) return !cond(c['not'] as Map<String, dynamic>, board, i);
    if (c['pair'] != null) {
      final xy = c['pair'] == 'flank' ? flanking(i) : [i, opposite(i)];
      final a = (c['a'] as List).cast<String>();
      final b = (c['b'] as List).cast<String>();
      bool hx(List<String> items, int k) => items.any((it) => _has(board[k], it));
      return (hx(a, xy[0]) && hx(b, xy[1])) || (hx(b, xy[0]) && hx(a, xy[1]));
    }
    final tokens = [for (final k in _palaces(c['in'] as String, i)) ...board[k]];
    if (c['any'] != null) {
      return (c['any'] as List).cast<String>().any((it) => _has(tokens, it));
    }
    if (c['all'] != null) {
      return (c['all'] as List).cast<String>().every((it) => _has(tokens, it));
    }
    if (c['count'] != null) {
      final wanted = {for (final it in (c['count'] as List).cast<String>()) ..._expand(it)};
      return tokens.where(wanted.contains).length >= ((c['min'] as int?) ?? 1);
    }
    throw ArgumentError('未知的條件: $c');
  }

  List<int> match(Map<String, dynamic> pat, Board board, List<String> names) {
    final anchor = pat['anchor'] as String;
    final zhis = (pat['anchor_zhi'] as List?)?.cast<String>();
    final pals = (pat['anchor_palace'] as List?)?.cast<String>();
    final conds = (pat['cond'] as List).cast<Map<String, dynamic>>();
    return [
      for (var i = 0; i < 12; i++)
        if ((anchor == '*' || _has(board[i], anchor)) &&
            (zhis == null || zhis.contains(zhiChars[i])) &&
            (pals == null || pals.contains(names[i])) &&
            conds.every((c) => cond(c, board, i)))
          i,
    ];
  }
}

/// 命中的格局，依宮位、定義順序排列
List<PatternHit> findPatterns(Chart chart, Map<String, dynamic> data, [Board? board]) {
  final m = PatternMatcher(data);
  final b = board ?? boardOf(chart);
  final names = [for (final p in chart.palaces) p.name];
  final pats = (data['patterns'] as List).cast<Map<String, dynamic>>();
  final hits = <(int, int, PatternHit)>[];
  for (var order = 0; order < pats.length; order++) {
    final pat = pats[order];
    for (final i in m.match(pat, b, names)) {
      hits.add((
        i,
        order,
        PatternHit(pat['id'] as String, pat['name'] as String, pat['kind'] as String, i,
            names[i], pat['reading'] as String, pat['source'] as Map<String, dynamic>),
      ));
    }
  }
  hits.sort((p, q) => p.$1 != q.$1 ? p.$1 - q.$1 : p.$2 - q.$2);
  return [for (final h in hits) h.$3];
}
