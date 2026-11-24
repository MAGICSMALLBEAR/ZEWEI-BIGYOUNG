// 本盤格局總覽：把全盤命中的格局整理成可篩選的清單（與 PWA ziwei.js patternOverview 同規則）
//
// - 輸入本命命中（natal）與疊入運限後的命中（all，可省略）；all 有、natal 沒有的標為「流年才成立」
// - 排序：吉 → 凶 → 中；同類依宮位順序（命宮、兄弟…父母），同宮依格局定義順序
import 'patterns.dart';
import 'ziwei.dart' show palaceNames;

const patternKindOrder = ['吉', '凶', '中'];

class PatternOverviewItem {
  const PatternOverviewItem(this.hit, this.flow);
  final PatternHit hit;

  /// 只有疊入運限才成立（本命沒有）
  final bool flow;
}

class PatternOverview {
  PatternOverview(this.items);
  final List<PatternOverviewItem> items;

  int get total => items.length;
  int count(String kind) => items.where((e) => e.hit.kind == kind).length;
  int get flowCount => items.where((e) => e.flow).length;
  int get borrowedCount => items.where((e) => e.hit.borrowed).length;

  /// 有命中格局的宮位（依宮位順序），值為該宮命中數
  Map<int, int> get perPalace {
    final out = <int, int>{};
    for (final e in items) {
      out[e.hit.index] = (out[e.hit.index] ?? 0) + 1;
    }
    final keys = out.keys.toList()
      ..sort((a, b) => _palaceOrder(items, a) - _palaceOrder(items, b));
    return {for (final k in keys) k: out[k]!};
  }

  List<PatternOverviewItem> filter({String? kind, int? palace}) => [
        for (final e in items)
          if ((kind == null || e.hit.kind == kind) &&
              (palace == null || e.hit.index == palace))
            e,
      ];
}

int _palaceOrder(List<PatternOverviewItem> items, int index) {
  final name = items.firstWhere((e) => e.hit.index == index).hit.palace;
  final i = palaceNames.indexOf(name);
  return i < 0 ? 99 : i;
}

PatternOverview buildPatternOverview(List<PatternHit> natal,
    [List<PatternHit>? all]) {
  final natalKeys = {for (final h in natal) '${h.id}@${h.index}'};
  final source = all ?? natal;
  final indexed = [
    for (var i = 0; i < source.length; i++) (i, source[i]),
  ];
  int kindRank(String k) {
    final r = patternKindOrder.indexOf(k);
    return r < 0 ? patternKindOrder.length : r;
  }

  int palaceRank(String p) {
    final r = palaceNames.indexOf(p);
    return r < 0 ? 99 : r;
  }

  indexed.sort((a, b) {
    final k = kindRank(a.$2.kind) - kindRank(b.$2.kind);
    if (k != 0) return k;
    final p = palaceRank(a.$2.palace) - palaceRank(b.$2.palace);
    if (p != 0) return p;
    return a.$1 - b.$1;
  });
  return PatternOverview([
    for (final (_, h) in indexed)
      PatternOverviewItem(h, !natalKeys.contains('${h.id}@${h.index}')),
  ]);
}
