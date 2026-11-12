// 匯出大耕老師紫微牌卡資料給 PWA 對跑：
//   dart run tool/export_cards.dart   → ../app/fixtures/cards.json
import 'dart:convert';
import 'dart:io';
import '../lib/cards_data.dart' as cd;

void main() {
  final list = cd.allZiweiCards.map((c) => {
    'id': c.id,
    'name': c.name,
    'deck': c.deck,
    'category': c.category,
    'keywords': c.keywords,
    'uprightReading': c.uprightReading,
    'reversedReading': c.reversedReading,
    if (c.number != null) 'number': c.number,
    'advice': c.advice,
  }).toList();

  final out = File('../app/fixtures/cards.json');
  out.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(list));
  stdout.writeln('OK: 匯出 ${list.length} 張牌卡至 ${out.path}');
}
