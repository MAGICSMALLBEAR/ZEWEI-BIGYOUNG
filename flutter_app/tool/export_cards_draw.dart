// 匯出紫微牌卡圖卡抽牌（牌陣位置、洗牌、插畫檔名、牌面樣式）給 PWA 對跑（mobile/cards_draw_test.mjs）
//   dart run tool/export_cards_draw.dart   → ../app/fixtures/cards_draw.json
import 'dart:convert';
import 'dart:io';
import '../lib/cards_data.dart';

void main() {
  final out = {
    'plans': {
      for (final m in const ['single', 'classic', 'timeFlow', 'innerOuter'])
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
    // 想一個數字洗幾次（同一種子洗 N 次）
    'shufflesTimes': [
      for (final deck in const ['main', 'aux', 'life'])
        for (final t in const [0, 1, 3, 7, 99, 150])
          {
            'deck': deck,
            'seed': 20261130,
            'times': t,
            'cards': [for (final c in cardShuffle(deck, 20261130, t)) {'id': c.id, 'upright': c.upright}],
          },
    ],
    'innerOuter': [
      for (final (k, topic) in const ['工作事業', '感情桃花', '個人理財', '是非決策', '健康心靈'].indexed)
        () {
          final p = cardInnerOuterPalaces(topic);
          final picks = [
            for (final (i, deck) in const ['main', 'aux', 'main', 'aux', 'life'].indexed)
              () {
                final c = cardShuffle(deck, 500 + k)[i];
                final card = cardById(c.id);
                return (name: card.name, upright: c.upright, number: card.number, keywords: card.keywords);
              }(),
          ];
          return {
            'topic': topic,
            'outer': p.outer,
            'inner': p.inner,
            'source': p.source,
            'cards': [for (final c in picks) {'name': c.name, 'upright': c.upright, 'number': c.number, 'keywords': c.keywords}],
            'summary': cardInnerOuterSummary(topic, picks),
          };
        }(),
    ],
    'faces': [for (final c in allZiweiCards) cardFaceSpec(c)],
    'back': cardBackSpec,
    'art': [for (final c in allZiweiCards) cardArtFile(c), cardBackArtFile],
  };
  File('../app/fixtures/cards_draw.json').writeAsStringSync('${const JsonEncoder.withIndent(' ').convert(out)}\n');
  stdout.writeln('cards_draw.json：${(out['faces'] as List).length} 張牌面、${(out['shuffles'] as List).length} 組洗牌');
}
