// 紫微占卦第二階段（數字推算、回饋提醒天數、應驗統計、問 AI 文字）：與 Flutter 版對跑
// 對照資料 app/fixtures/zigua_extra.json 由 flutter_app/tool/export_zigua_extra.dart 產生。
// 用法：node zigua_extra_test.mjs
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const G = require('./zigua.js');
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/zigua_extra.json', import.meta.url), 'utf8'));
const fails = [];
const eq = (tag, got, want) => { if (JSON.stringify(got) !== JSON.stringify(want)) fails.push(tag + '\n' + JSON.stringify(got) + '\n≠\n' + JSON.stringify(want)); };

eq('單位', G.UNITS, DATA.units);
eq('問 AI 快捷提問', G.AI_PROMPTS, DATA.aiPrompts);
for (const c of DATA.cases) {
  const cast = G.makeCast({ method: c.method, input: c.input, seed: c.seed, topic: c.topic, school: 'dageng', range: '三個月內' });
  const chart = G.castChart(cast);
  const palaces = G.numberPalaces(c.topic, cast.eventPalaces);
  const tag = [c.method, c.input, c.seed, c.topic, c.range, c.unit].join(' ');
  eq(tag + ' 取數宮位', palaces, c.palaces);
  eq(tag + ' 數字推算', G.numbers(chart, palaces, c.range, c.unit), c.numbers);
}
const c0 = G.makeCast({ method: 'zodiac', input: '虎', seed: 5, topic: 'other', palaces: ['命宮', '遷移'] });
eq('單宮', G.numbers(G.castChart(c0), ['財帛', '財帛']), DATA.single);
for (const [r, row] of Object.entries(DATA.limits)) for (const [u, v] of Object.entries(row)) eq('範圍上限 ' + r + u, G.rangeLimit(r, u), v);
for (const [r, v] of Object.entries(DATA.remind)) eq('提醒天數 ' + r, G.remindDays(r), v);
eq('應驗統計', G.outcomeStats(DATA.records), DATA.stats);
eq('應驗統計（空）', G.outcomeStats([]), DATA.statsEmpty);
const ai = DATA.ai;
const nums = G.numbers(G.castChart(ai.cast), G.numberPalaces('income', []), '三個月內', '週');
eq('問 AI 文字', G.aiDoc(ai.cast, ai.reading, '下個月會進多少財？', '（卦盤文字）', nums), ai.doc);
eq('問 AI 文字（立極命宮）', G.aiDoc(ai.cast, ai.reading, '下個月會進多少財？', ai.board), ai.docBoard);
eq('問 AI 文字（無數字）', G.aiDoc(ai.cast, ai.reading, '下個月會進多少財？', '（卦盤文字）'), ai.docNoNumbers);
if (fails.length) { console.log(fails.join('\n')); process.exit(1); }
console.log('zigua_extra：' + DATA.cases.length + ' 組數字推算、提醒天數、應驗統計與問 AI 文字與 App 一致');
