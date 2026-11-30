// 紫微牌卡圖卡抽牌：牌陣位置、洗牌（含正倒位）、插畫檔名、牌面樣式與 App 一致；SVG 牌面完整
// 對照資料 app/fixtures/cards_draw.json 由 flutter_app/tool/export_cards_draw.dart 產生。
// 用法：node cards_draw_test.mjs
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const C = require('./cards.js');
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/cards_draw.json', import.meta.url), 'utf8'));
const fails = [];
const eq = (tag, got, want) => { if (JSON.stringify(got) !== JSON.stringify(want)) fails.push(tag + '\n' + JSON.stringify(got) + '\n≠\n' + JSON.stringify(want)); };

for (const [m, plan] of Object.entries(DATA.plans)) eq('牌陣 ' + m, C.spreadPlan(m), plan);
for (const s of DATA.shuffles) {
  const got = C.shuffleDeck(s.deck, s.seed);
  eq('洗牌 ' + s.deck + ' ' + s.seed, got, s.cards);
  if (new Set(got.map((x) => x.id)).size !== C.deckOf(s.deck).length) fails.push('洗牌後牌數不對 ' + s.deck);
}
for (const s of DATA.shufflesTimes) eq('洗 ' + s.times + ' 次 ' + s.deck, C.shuffleDeck(s.deck, s.seed, s.times), s.cards);
for (const t of DATA.innerOuter) {
  const p = C.innerOuterPalaces(t.topic);
  eq('內外宮 ' + t.topic, [p.outer, p.inner, p.source], [t.outer, t.inner, t.source]);
  eq('內外合論 ' + t.topic, C.innerOuterSummary(t.topic, t.cards), t.summary);
}
eq('牌面樣式', C.ALL_CARDS.map(C.faceSpec), DATA.faces);
eq('牌背', C.BACK_SPEC, DATA.back);
eq('插畫檔名', [...C.ALL_CARDS.map(C.artFile), C.BACK_ART], DATA.art);
for (const c of C.ALL_CARDS) {
  const svg = C.faceSvg(c);
  if (!svg.startsWith('<svg') || !svg.endsWith('</svg>') || !C.faceSpec(c).title.every((t) => svg.includes('>' + t + '<'))) fails.push('牌面 SVG 不完整 ' + c.id);
}
if (!C.backSvg().includes('>紫微<')) fails.push('牌背 SVG');
const up = DATA.shuffles.flatMap((s) => s.cards).filter((c) => c.upright).length, all = DATA.shuffles.flatMap((s) => s.cards).length;
if (up < all * 0.35 || up > all * 0.65) fails.push('正倒位比例偏差 ' + up + '/' + all);
if (fails.length) { console.log(fails.join('\n')); process.exit(1); }
console.log('cards_draw：' + DATA.faces.length + ' 張牌面、' + DATA.shuffles.length + ' 組洗牌與 App 一致（正位 ' + up + '/' + all + '）');
