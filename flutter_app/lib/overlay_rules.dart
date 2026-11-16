// 疊宮規則（大耕進階班，assets/overlay_rules.json）：同一格的三層宮名套用講義示例，另附暗合宮示例。
// 與 app/overlay_rules.py、mobile/ziwei.js 的 overlayRuleHits／anheRuleIndex 對跑（app/fixtures/expected.json）。
library;

import 'ziwei.dart' as zw;

/// 同一格的各層宮名：natal 本命、decade 大限、annual 流年、small 小限
Map<String, String> overlayCell(zw.Chart chart, zw.Overlay ov, int i) => {
      'natal': chart.palaces[i].name,
      'decade': ov.decade.nameAt(i),
      'annual': ov.annual.nameAt(i),
      'small': ov.small.nameAt(i),
    };

/// 疊宮規則命中：(宮位, 規則)；規則的 stars 為選填條件（該格本命主星需有交集）
List<(int, Map<String, dynamic>)> overlayRuleHits(
    zw.Chart chart, zw.Overlay ov, Map<String, dynamic>? rules) {
  final out = <(int, Map<String, dynamic>)>[];
  final stack = (rules?['stack'] as List? ?? const []).cast<Map<String, dynamic>>();
  for (var i = 0; i < 12; i++) {
    final cell = overlayCell(chart, ov, i);
    final mains = chart.palaces[i].stars.where(zw.mainStars.contains).toSet();
    for (final r in stack) {
      final when = (r['when'] as Map).cast<String, String>();
      if (when.entries.any((e) => cell[e.key] != e.value)) continue;
      final need = (r['stars'] as List?)?.cast<String>() ?? const <String>[];
      if (need.isNotEmpty && !need.any(mains.contains)) continue;
      out.add((i, r));
    }
  }
  return out;
}

String _anheName(String n) => n == '交友' ? '僕役宮' : (n.endsWith('宮') ? n : '$n宮');

/// 12 宮各自對應的暗合示例序號（rules.anhe 的索引；講義沒舉例的組合為 -1）
List<int> anheRuleIndex(zw.Chart chart, Map<String, dynamic>? rules) {
  final anhe = (rules?['anhe'] as List? ?? const []).cast<Map<String, dynamic>>();
  return [
    for (var i = 0; i < 12; i++)
      () {
        final pair = {
          _anheName(chart.palaces[i].name),
          _anheName(chart.palaces[zw.anhe(i)].name)
        };
        return anhe.indexWhere((r) => (r['pair'] as List).toSet().containsAll(pair));
      }()
  ];
}
