/// 命盤庫多標籤與同類盤統計（純 Dart）
library;

import 'ziwei.dart' as zw;

/// 依命宮主星建議的標籤
List<String> suggestTags(zw.Chart c) {
  final ming = c.ming.stars.where(zw.mainStars.contains).toList();
  final out = <String>[];
  if (ming.isEmpty) out.add('空宮坐命');
  for (final s in ming) {
    out.add('$s坐命');
  }
  if (ming.any(['七殺', '破軍', '貪狼'].contains)) out.add('殺破狼');
  if (ming.any(['天機', '太陰', '天同', '天梁'].contains)) out.add('機月同梁');
  if (ming.any(['紫微', '天府'].contains)) out.add('紫府');
  if (ming.any(['太陽', '太陰'].contains)) out.add('日月');
  return out;
}

/// 統計維度：名稱 → 從命盤取出分類值（可多值，例如命宮雙主星）
final Map<String, List<String> Function(zw.Chart)> statDimensions = {
  '命宮主星': (c) {
    final s = c.ming.stars.where(zw.mainStars.contains).toList();
    return s.isEmpty ? ['空宮'] : s;
  },
  '生年化祿落宮': (c) => [_huaPalace(c, '祿')],
  '生年化權落宮': (c) => [_huaPalace(c, '權')],
  '生年化科落宮': (c) => [_huaPalace(c, '科')],
  '生年化忌落宮': (c) => [_huaPalace(c, '忌')],
  '五行局': (c) => [c.bureau],
  '身宮落宮': (c) => [zw.pn(c.shen.name)],
  '命宮地支': (c) => ['${c.ming.zhi}宮'],
  '生年干': (c) => ['${zw.ganChars[c.yearGan]}年'],
};

String _huaPalace(zw.Chart c, String hua) {
  for (final p in c.palaces) {
    if (p.sihuaMarks.values.contains(hua)) return zw.pn(p.name);
  }
  return '（不在盤上）';
}

class StatRow {
  StatRow(this.value, this.count, this.total);
  final String value;
  final int count, total;
  double get ratio => total == 0 ? 0 : count / total;
}

/// 依維度分組計數，數量多者在前
List<StatRow> distribution(List<zw.Chart> charts, String dimension) {
  final f = statDimensions[dimension]!;
  final counts = <String, int>{};
  for (final c in charts) {
    for (final v in f(c).toSet()) {
      counts[v] = (counts[v] ?? 0) + 1;
    }
  }
  final rows = [for (final e in counts.entries) StatRow(e.key, e.value, charts.length)];
  rows.sort((a, b) => b.count != a.count ? b.count - a.count : a.value.compareTo(b.value));
  return rows;
}

/// 記錄上的標籤（舊資料沒有 tags 欄位時回傳空清單）
List<String> tagsOf(Map<String, dynamic> r) =>
    (r['tags'] is List) ? (r['tags'] as List).whereType<String>().toList() : const [];

/// 標籤整理：去頭尾空白、去空字串、去重複（保留順序）
List<String> normalizeTags(Iterable<String> raw) {
  final seen = <String>{};
  return [
    for (final t in raw.map((e) => e.trim()))
      if (t.isNotEmpty && seen.add(t)) t
  ];
}
