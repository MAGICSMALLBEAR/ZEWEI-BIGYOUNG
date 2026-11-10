// 四化追蹤鏈、反查尋盤、標籤統計：與 Flutter 版對跑
// 對照資料 app/fixtures/tools.json 由 flutter_app/tool/export_tools.dart 產生。
// 用法：node tools_test.mjs
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const T = require('./tools.js');
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/tools.json', import.meta.url), 'utf8'));
const src = readFileSync(new URL('./patterns.js', import.meta.url), 'utf8');
const PATTERNS = JSON.parse(src.slice(src.indexOf('=') + 1).trim().replace(/;$/, ''));
const assetPatterns = JSON.parse(readFileSync(new URL('../flutter_app/assets/patterns.json', import.meta.url), 'utf8'));

const fails = [];
let n = 0;
const check = (ok, msg) => { n++; if (!ok) fails.push(msg); };
const eq = (a, b) => JSON.stringify(a) === JSON.stringify(b);
const chartOf = (b, school) => Z.chartFromSolar({ y: b[0], m: b[1], d: b[2], h: b[3], mi: b[4] }, b[5], school);

check(eq(PATTERNS, assetPatterns), 'mobile/patterns.js 與 flutter_app/assets/patterns.json 不一致');

// 1. 追蹤鏈
const traceJson = (r) => ({
  start: r.initialPalace, hua: r.hua,
  steps: r.steps.map((s) => [s.sourcePalace, s.targetPalace, s.star, s.isSelf, s.clashPalace]),
  end: r.endReason, cycle: r.cycleBackToStep, summary: r.storySummary,
  story: T.narrative(r), tips: T.remedyTips(r.finalClashPalaceName),
});
for (const tc of DATA.traces) {
  const c = chartOf(tc.input, tc.school);
  const tag = tc.input.join(' ') + ' ' + tc.school.geng;
  let k = 0;
  for (let i = 0; i < 12; i++) {
    for (const h of T.HUAS) {
      const got = traceJson(T.trace(c, i, h)), exp = tc.chains[k++];
      for (const f of Object.keys(exp)) check(eq(got[f], exp[f]), tag + ' 宮' + i + ' ' + h + ' ' + f + '：' + JSON.stringify(got[f]) + ' ≠ ' + JSON.stringify(exp[f]));
    }
    check(T.compareLuJi(c, i) === tc.luji[i], tag + ' 宮' + i + ' 祿忌比對不符');
  }
  for (const [t, exp] of Object.entries(tc.topics)) check(eq(traceJson(T.traceTopic(c, t)), exp), tag + ' 情境 ' + t + ' 不符');
}

// 2. 反查尋盤（整段與分段執行結果相同）
const names = Object.fromEntries(PATTERNS.patterns.map((p) => [p.id, p.name]));
for (const s of DATA.searches) {
  const q = { criteria: s.criteria, fromYear: s.from, toYear: s.to, gender: s.gender, limit: s.limit, school: s.school, patterns: PATTERNS };
  const tag = s.labels.join('＋') + ' ' + s.from + '–' + s.to;
  check(eq(s.criteria.map((c) => T.criterionLabel(c, names)), s.labels), tag + ' 條件文字不符');
  const t0 = Date.now();
  const r = T.runSearch(q);
  const ms = Date.now() - t0;
  const got = r.hits.map((h) => [h.y, h.m, h.d, h.hourZhi, h.lunar.year, h.lunar.month, h.lunar.day, h.lunar.isLeap, h.hourText]);
  check(got.length === s.hits.length, tag + ' 筆數 ' + got.length + ' ≠ ' + s.hits.length);
  const bad = got.findIndex((g, i) => !eq(g, s.hits[i]));
  check(bad === -1, tag + ' 第 ' + bad + ' 筆 ' + JSON.stringify(got[bad]) + ' ≠ ' + JSON.stringify(s.hits[bad]));
  check(r.truncated === s.truncated && r.scannedDays === s.scanned, tag + ' 截斷／掃描天數 ' + r.truncated + '/' + r.scannedDays + ' ≠ ' + s.truncated + '/' + s.scanned);
  const part = T.makeSearch(q);
  while (!part.step(97));
  check(eq(part.result().hits.map((h) => h.dateText + h.hourZhi), r.hits.map((h) => h.dateText + h.hourZhi)), tag + ' 分段執行結果不同');
  // 命中的時刻排出來的盤確實符合條件
  const h = r.hits[0];
  if (h) check(T.matchAll(q.criteria, Z.chartFromSolar({ y: h.y, m: h.m, d: h.d, h: h.hour, mi: h.minute }, s.gender, s.school), Z.makeMatcher(PATTERNS), PATTERNS), tag + ' 命中時刻重排不符');
  console.log('  反查 ' + tag + '：' + r.hits.length + ' 筆，' + ms + ' ms');
}

// 3. 標籤與統計
const st = DATA.stats;
const charts = st.inputs.map((b) => chartOf(b));
charts.forEach((c, i) => check(eq(T.suggestTags(c), st.suggest[i]), st.inputs[i].join(' ') + ' 建議標籤 ' + T.suggestTags(c) + ' ≠ ' + st.suggest[i]));
check(eq(Object.keys(T.STAT_DIMENSIONS), st.dimensions), '統計維度不符');
for (const d of st.dimensions) {
  check(eq(T.distribution(charts, d).map((r) => [r.value, r.count]), st.distribution[d]), '統計 ' + d + ' 不符');
}
for (const [raw, exp] of st.normalize) check(eq(T.normalizeTags(raw), exp), '標籤整理不符');
check(eq(T.tagsOf({ tags: ['a', 3, 'b'] }), ['a', 'b']) && eq(T.tagsOf({}), []), 'tagsOf 不符');

if (fails.length) {
  console.log('FAIL ' + fails.length + ' / ' + n);
  fails.slice(0, 20).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log('PASS 四化追蹤鏈／反查尋盤／標籤統計 ' + n + ' 項與 Flutter 版一致');
