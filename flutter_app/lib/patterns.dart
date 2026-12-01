/// 格局判斷式：對應 app/patterns.py 與 mobile/ziwei.js 的 findPatterns。
///
/// 格局定義來自 assets/patterns.json（由 knowledge/patterns.json 複製）。
library;

import 'dart:convert';

import 'ziwei.dart';

typedef Board = List<List<String>>;

/// 本命盤面：每宮一串記號（星名、化X、星化X）；includeBorrowed=true 時空宮會借入對宮主星與其四化
Board boardOf(Chart chart, {bool includeBorrowed = false}) {
  final base = [
    for (final p in chart.palaces)
      [
        ...p.stars,
        for (final e in p.sihuaMarks.entries) ...['化${e.value}', '${e.key}化${e.value}'],
      ],
  ];
  return includeBorrowed ? withBorrowedMainStars(chart, base) : base;
}

/// 空宮借入對宮主星及其帶出之四化記號（保留原盤已落宮位不動）
Board withBorrowedMainStars(Chart chart, Board baseBoard) {
  final out = [for (final row in baseBoard) List<String>.from(row)];
  for (var i = 0; i < 12; i++) {
    if (chart.palaces[i].stars.any(mainStars.contains)) continue;
    final opp = opposite(i);
    final borrowedMains = chart.palaces[opp].stars.where(mainStars.contains).toSet();
    if (borrowedMains.isEmpty) continue;
    for (final s in borrowedMains) {
      if (!out[i].contains(s)) out[i].add(s);
    }
    for (final tok in baseBoard[opp]) {
      for (final s in borrowedMains) {
        if (tok.startsWith('$s化')) {
          final markTok = '化${tok.substring(s.length + 1)}';
          if (!out[i].contains(tok)) out[i].add(tok);
          if (!out[i].contains(markTok)) out[i].add(markTok);
        }
      }
    }
  }
  return out;
}

class PatternHit {
  PatternHit(this.id, this.name, this.kind, this.index, this.palace,
      this.reading, this.source,
      {this.borrowed = false});
  final String id, name, kind;
  final int index;
  final String palace, reading;
  final Map<String, dynamic> source;
  final bool borrowed;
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
    if (c['not'] != null) return !cond(Map<String, dynamic>.from(c['not'] as Map), board, i);
    if (c['or'] != null) {
      return (c['or'] as List).any((s) => cond(Map<String, dynamic>.from(s as Map), board, i));
    }
    if (c['and'] != null) {
      return (c['and'] as List).every((s) => cond(Map<String, dynamic>.from(s as Map), board, i));
    }
    if (c['zhi'] != null) {
      return (c['zhi'] as List).cast<String>().contains(zhiChars[i]);
    }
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
    final conds = [
      for (final c in (pat['cond'] as List)) Map<String, dynamic>.from(c as Map),
    ];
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

/// 命中的格局，依宮位、定義順序排列；includeBorrowed=true 時額外計入空宮借對宮主星而成的格局（標為 borrowed=true）
List<PatternHit> findPatterns(Chart chart, Map<String, dynamic> data,
    [Board? board, bool includeBorrowed = false]) {
  final m = PatternMatcher(data);
  final directBoard = board ?? boardOf(chart);
  final names = [for (final p in chart.palaces) p.name];
  final pats = [
    for (final p in (data['patterns'] as List)) Map<String, dynamic>.from(p as Map),
  ];
  final seen = <String>{};
  final hits = <(int, int, PatternHit)>[];
  for (var order = 0; order < pats.length; order++) {
    final pat = pats[order];
    if (pat['enabled'] == false) continue;
    for (final i in m.match(pat, directBoard, names)) {
      seen.add('${pat['id']}@$i');
      hits.add((
        i,
        order,
        PatternHit(
            pat['id'] as String,
            pat['name'] as String,
            pat['kind'] as String,
            i,
            names[i],
            pat['reading'] as String,
            Map<String, dynamic>.from((pat['source'] as Map?) ?? const {'teacher': '自訂規則'})),
      ));
    }
  }
  if (includeBorrowed) {
    final borrowedBoard = withBorrowedMainStars(chart, directBoard);
    for (var order = 0; order < pats.length; order++) {
      final pat = pats[order];
      if (pat['enabled'] == false) continue;
      for (final i in m.match(pat, borrowedBoard, names)) {
        if (!seen.add('${pat['id']}@$i')) continue;
        hits.add((
          i,
          order,
          PatternHit(
              pat['id'] as String,
              pat['name'] as String,
              pat['kind'] as String,
              i,
              names[i],
              pat['reading'] as String,
              Map<String, dynamic>.from((pat['source'] as Map?) ?? const {'teacher': '自訂規則'}),
              borrowed: true),
        ));
      }
    }
  }
  hits.sort((p, q) => p.$1 != q.$1 ? p.$1 - q.$1 : p.$2 - q.$2);
  return [for (final h in hits) h.$3];
}

// ------------------------------------------------------------ 自訂格局規則

Map<String, dynamic>? normalizeCustomPattern(Object? raw) {
  if (raw is! Map) return null;
  final m = Map<String, dynamic>.from(raw);
  final id = (m['id'] ?? '').toString().trim();
  final name = (m['name'] ?? '').toString().trim();
  final kind = (m['kind'] ?? '中').toString().trim();
  final anchor = (m['anchor'] ?? '*').toString().trim();
  final reading = (m['reading'] ?? '').toString().trim();
  if (id.isEmpty || name.isEmpty || !['吉', '凶', '中'].contains(kind) || anchor.isEmpty) {
    return null;
  }
  final condRaw = m['cond'];
  if (condRaw is! List) return null;
  final out = <String, dynamic>{
    'id': id,
    'name': name,
    'kind': kind,
    'anchor': anchor,
    if (m['anchor_zhi'] is List && (m['anchor_zhi'] as List).isNotEmpty)
      'anchor_zhi': List<String>.from((m['anchor_zhi'] as List).map((e) => e.toString())),
    if (m['anchor_palace'] is List && (m['anchor_palace'] as List).isNotEmpty)
      'anchor_palace': List<String>.from((m['anchor_palace'] as List).map((e) => e.toString())),
    'cond': [for (final c in condRaw) if (c is Map) Map<String, dynamic>.from(c)],
    'reading': reading.isEmpty ? name : reading,
    'source': m['source'] is Map ? Map<String, dynamic>.from(m['source'] as Map) : {'teacher': '自訂規則'},
    if (m['enabled'] == false) 'enabled': false,
    'custom': true,
  };
  return out;
}

List<Map<String, dynamic>> customPatternsFromSettings(Map<String, dynamic> settings) {
  final raw = settings['customPatterns'];
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if (normalizeCustomPattern(item) case final p?) p,
  ];
}

Set<String> disabledPatternIds(Map<String, dynamic> settings) {
  final raw = settings['disabledPatterns'];
  if (raw is! List) return const {};
  return {for (final x in raw) x.toString()};
}

/// 合併內建與自訂格局：停用的內建格局會略過，自訂同 id 覆蓋內建。
Map<String, dynamic> mergePatternsData(
  Map<String, dynamic> base,
  List<Map<String, dynamic>> custom, {
  Set<String> disabled = const {},
}) {
  final byId = <String, Map<String, dynamic>>{};
  final order = <String>[];
  for (final raw in (base['patterns'] as List? ?? const [])) {
    final p = Map<String, dynamic>.from(raw as Map);
    final id = p['id'] as String;
    if (disabled.contains(id)) continue;
    byId[id] = p;
    order.add(id);
  }
  for (final p in custom) {
    if (p['enabled'] == false) continue;
    final id = p['id'] as String;
    if (!byId.containsKey(id)) order.add(id);
    byId[id] = p;
  }
  return {
    ...base,
    'patterns': [for (final id in order) byId[id]!],
  };
}

String exportCustomRulesJson(List<Map<String, dynamic>> rules) =>
    const JsonEncoder.withIndent('  ').convert({
      'format': 'tw.dageng.ziwei.patterns',
      'version': 1,
      'patterns': rules,
    });

List<Map<String, dynamic>> parseCustomRulesJson(String raw) {
  final decoded = jsonDecode(raw.replaceFirst('\uFEFF', '').trim());
  final List items;
  if (decoded is List) {
    items = decoded;
  } else if (decoded is Map && decoded['patterns'] is List) {
    items = decoded['patterns'] as List;
  } else {
    throw const FormatException('規則集必須是陣列或包含 patterns 陣列的 JSON 物件');
  }
  final out = <Map<String, dynamic>>[];
  for (final item in items) {
    final norm = normalizeCustomPattern(item);
    if (norm == null) {
      throw const FormatException('部分規則缺少必要欄位（id／name／kind／anchor／cond）');
    }
    out.add(norm);
  }
  return out;
}

// ------------------------------------------------------------ 格局成立條件文字（N8；同 mobile/ziwei.js patternConditionLines）

const Map<String, String> patternPlaceNames = {
  'self': '本宮',
  'opp': '對宮',
  'self_opp': '本宮或對宮',
  'sanfang': '三合兩宮',
  'szz': '三方四正',
  'anhe': '暗合宮',
  'flank': '左右夾宮',
};

String _condItem(String item, Map<String, List<String>> groups) {
  if (!item.startsWith('@')) return item;
  final g = item.substring(1);
  final members = groups[g];
  // 群組只要有其中一顆就算（PatternMatcher._has）
  return members == null ? g : members.length == 1 ? '$g（${members.single}）' : '$g（${members.join('、')}任一）';
}

/// 一個條件的白話文字；[negate] 為外層有 not
String patternCondText(Map c, Map<String, List<String>> groups, {bool negate = false}) {
  String items(List l, String sep) => [for (final it in l) _condItem('$it', groups)].join(sep);
  if (c['not'] is Map) return patternCondText(c['not'] as Map, groups, negate: !negate);
  if (c['or'] is List) {
    final s = [for (final x in c['or'] as List) patternCondText(x as Map, groups)].join('，或');
    return negate ? '以下都不成立：$s' : s;
  }
  if (c['and'] is List) {
    final s = [for (final x in c['and'] as List) patternCondText(x as Map, groups)].join('，且');
    return negate ? '以下不同時成立：$s' : s;
  }
  if (c['zhi'] is List) return '所在宮地支${negate ? '不是' : '是'}${(c['zhi'] as List).join('、')}';
  if (c['pair'] != null) {
    final where = c['pair'] == 'flank' ? '左右夾宮' : '本宮與對宮';
    final s = '$where一邊有${items(c['a'] as List, '或')}、另一邊有${items(c['b'] as List, '或')}';
    return negate ? '不是「$s」' : s;
  }
  final place = patternPlaceNames[c['in']] ?? '${c['in']}';
  if (c['any'] is List) {
    final l = c['any'] as List;
    if (negate) return '$place沒有${items(l, '、')}';
    return l.length == 1 ? '$place有${items(l, '')}' : '$place有${items(l, '、')}其中之一';
  }
  if (c['all'] is List) {
    final l = c['all'] as List;
    final s = items(l, '、');
    if (negate) return l.length == 1 ? '$place沒有$s' : '$place不同時有$s';
    return l.length == 1 ? '$place有$s' : '$place同時有$s';
  }
  if (c['count'] is List) {
    final n = (c['min'] as int?) ?? 1;
    return '$place的${items(c['count'] as List, '、')}${negate ? '少於' : '至少'} $n 顆';
  }
  return negate ? '不符合：$c' : '$c';
}

/// 一條格局的成立條件（第一行是所在宮，其後每個條件一行，全部成立才算）
List<String> patternConditionLines(Map pat, Map<String, List<String>> groups) {
  final anchor = '${pat['anchor']}';
  final zhis = pat['anchor_zhi'] is List ? (pat['anchor_zhi'] as List).join('、') : '';
  final pals = pat['anchor_palace'] is List ? (pat['anchor_palace'] as List).join('、') : '';
  return [
    '所在宮：${anchor == '*' ? '任一宮' : '${_condItem(anchor, groups)}所在的宮'}'
        '${zhis.isEmpty ? '' : '（限地支 $zhis）'}${pals.isEmpty ? '' : '（限 $pals）'}',
    for (final c in (pat['cond'] as List? ?? const [])) patternCondText(c as Map, groups),
  ];
}
