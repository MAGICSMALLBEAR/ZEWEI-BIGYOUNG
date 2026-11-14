/**
 * 大耕老師紫微牌卡模組單元測試
 * 用法: node cards_test.mjs
 */
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Cards = require('./cards.js');
const Z = require('./ziwei.js');
const Shensha = require('./shensha.js');

const fails = [];
const check = (cond, msg) => { if (!cond) fails.push(msg); };

// 1. 總數與分組
check(Cards.ALL_CARDS.length === 70, `牌卡總數應 70 張，實得 ${Cards.ALL_CARDS.length}`);
check(Cards.MAIN_DECK.length === 39, `主星牌組應 39 張，實得 ${Cards.MAIN_DECK.length}`);
check(Cards.AUX_DECK.length === 19, `輔星牌組應 19 張，實得 ${Cards.AUX_DECK.length}`);
check(Cards.LIFE_DECK.length === 12, `長生牌組應 12 張，實得 ${Cards.LIFE_DECK.length}`);

// 2. id 不重複且欄位完整
const ids = new Set();
Cards.ALL_CARDS.forEach((c) => {
  check(!ids.has(c.id), `重複的卡片 id: ${c.id}`);
  ids.add(c.id);
  check(c.name && c.deck && c.category && c.keywords, `卡片 ${c.id} 基礎欄位不完整`);
  check(c.uprightReading && c.reversedReading && c.advice, `卡片 ${c.id} 解讀或建議為空`);
});

// 3. 長生牌數字 1..12
const lifeNums = Cards.LIFE_DECK.map((c) => c.number).sort((a, b) => a - b);
check(JSON.stringify(lifeNums) === JSON.stringify([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]), '長生牌應期數字應涵蓋 1..12');

// 4. 單牌直斷
const single = Cards.drawSingleSpread();
check(single.length === 1, '單牌應抽 1 張');
check(single[0].card.deck === 'main', '單牌應來自 main deck');
check(single[0].orientationLabel === (single[0].isUpright ? '正位' : '倒位'), '單牌方向標籤錯誤');
check(single[0].activeReading === (single[0].isUpright ? single[0].card.uprightReading : single[0].card.reversedReading), '單牌解讀文本對應錯誤');

// 5. 大耕三牌占
const classic = Cards.drawClassicThreeSpread();
check(classic.length === 3, '經典三牌占應抽 3 張');
check(classic[0].card.deck === 'main', '第 1 張應為主星牌');
check(classic[1].card.deck === 'aux', '第 2 張應為輔星牌');
check(classic[2].card.deck === 'life', '第 3 張應為長生牌');

// 6. 時間之流牌陣
const timeFlow = Cards.drawTimeFlowSpread();
check(timeFlow.length === 3, '時間之流應抽 3 張');
check(timeFlow.every((c) => c.card.deck === 'main'), '時間之流應皆為主星牌');
const uniqueIds = new Set(timeFlow.map((c) => c.card.id));
check(uniqueIds.size === 3, '時間之流牌陣 3 張不應重複');

// 7. 70 張牌卡皆能與命盤連動（至少生年/星曜/長生落點不拋錯且涵蓋全牌組）
const ch = Z.chartFromSolar({ y: 1992, m: 4, d: 6, h: 7, mi: 34 }, '男');
const ov = Z.overlay(ch, 2026);
Cards.ALL_CARDS.forEach((c) => {
  const lk = Cards.linkCardToChart(c, ch, ov, Shensha);
  if (c.id !== 'main.空宮') {
    check(lk.matches.length >= 1, `卡片 ${c.id} 應至少對應一個宮位`);
  }
});
const luLink = Cards.linkCardToChart(Cards.ALL_CARDS.find((c) => c.id === 'aux.化祿'), ch, ov, Shensha);
check(luLink.matches.some((m) => m.palaceIndex === 4 && m.title.includes('生年化祿')), '化祿牌應對應生年化祿宮位');

if (fails.length) {
  console.error(`FAIL: ${fails.length} 項失敗：\n${fails.join('\n')}`);
  process.exit(1);
} else {
  console.log(`PASS 大耕老師紫微牌卡 70 張與三種牌陣邏輯測試全數通過`);
}
