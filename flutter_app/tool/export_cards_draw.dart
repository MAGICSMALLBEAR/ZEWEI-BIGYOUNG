// 匯出紫微牌卡圖卡抽牌（牌陣位置、洗牌、插畫檔名、牌面樣式）給 PWA 對跑（mobile/cards_draw_test.mjs）
//   dart run tool/export_cards_draw.dart   → ../app/fixtures/cards_draw.json
import 'dart:convert';
import 'dart:io';
import '../lib/cards_data.dart';

void main() {
  final out = {
    'plans': {
      for (final m in const ['single', 'classic', 'timeFlow'])
        m: [for (final p in cardSpreadPlan(m)) {'position': p.position, 'deck': p.deck}],
    },
    'shuffles': [
      for (final deck in const ['main', 'aux', 'life'])
        for (final seed in const [1, 42, 20261129, 4294967295])
          {
            'deck': deck,
            'seed': seed,
            'cards': [for (final c in cardShuffle(deck, seed)) {'id': c.id, 'upright': c.upright}],
          },
    ],
    'faces': [for (final c in allZiweiCards) cardFaceSpec(c)],
    'back': cardBackSpec,
    'art': [for (final c in allZiweiCards) cardArtFile(c), cardBackArtFile],
  };
  File('../app/fixtures/cards_draw.json').writeAsStringSync('${const JsonEncoder.withIndent(' ').convert(out)}\n');
  stdout.writeln('cards_draw.json：${(out['faces'] as List).length} 張牌面、${(out['shuffles'] as List).length} 組洗牌');
}
