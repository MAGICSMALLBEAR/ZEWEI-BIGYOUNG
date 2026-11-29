// 撥盤與找同盤型：與 Flutter 版對跑
// 對照資料 app/fixtures/chart_type.json 由 flutter_app/tool/export_chart_type.dart 產生。
// 用法：node chart_type_test.mjs
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const T = require('./chart_type.js');
const Z = require('./ziwei.js');
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/chart_type.json', import.meta.url), 'utf8'));

const fails = [];
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);
const hit = (h) => [h.y, h.m, h.d, h.hourZhi, h.lunar.year, h.lunar.month, h.lunar.day, h.lunar.isLeap];
for (const c of DATA.cases) {
  const [raw, school, from, to, around] = c.input;
  const tag = c.label;
  const t = T.normalized(raw);
  if (!same(t, c.normalized)) fails.push(tag + ' 修正後盤型不符 ' + JSON.stringify(t));
  if (T.keyOf(t) !== c.key) fails.push(tag + ' 鍵不符');
  if (T.label(t) !== c.label) fails.push(tag + ' 說明文字不符：' + T.label(t));
  if (T.mingOf(t) !== c.ming || T.shenOf(t) !== c.shen || T.bureauOf(t) !== c.bureau) fails.push(tag + ' 命身宮或五行局不符');
  if (T.valid(raw) !== c.rawValid) fails.push(tag + ' 原始盤型是否成立不符');
  if (!same(T.ziweiDays(T.bureauOf(t)), c.ziweiDays)) fails.push(tag + ' 紫微安星日不符');
  if (!same(T.yearZhiOptions(t.yearGan), c.yearZhiOptions)) fails.push(tag + ' 年支選項不符');
  const rep = T.representativeOf(t, around, school);
  if (!same(rep ? hit(rep) : null, c.representative)) fails.push(tag + ' 代表生辰不符 ' + JSON.stringify(rep && hit(rep)));
  const hits = T.findSameType(t, { fromYear: from, toYear: to, school }).map(hit);
  if (!same(hits, c.same)) fails.push(tag + ' 同盤型生辰不符：\n' + JSON.stringify(hits) + '\n≠\n' + JSON.stringify(c.same));
}
// 由盤取盤型：與原盤命宮、五行局一致
const c0 = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', {});
const t0 = T.of(c0);
if (T.mingOf(t0) !== c0.mingIndex || T.bureauOf(t0) !== c0.bureau) fails.push('由盤取盤型：命宮或五行局不符');
if (T.hourFor(T.mingOf(t0), t0.month) !== t0.hourZhi || T.monthFor(T.mingOf(t0), t0.hourZhi) !== t0.month) fails.push('命宮換月／換時推算不符');
// 共盤分組與依日雜曜
const SH = DATA.shared;
const groups = T.sharedTypeGroups(SH.items, (r) => r.type);
const gotGroups = Object.fromEntries([...groups].map(([k, v]) => [k, v.map((r) => r.id)]));
if (!same(gotGroups, SH.groups)) fails.push('共盤分組不符：' + JSON.stringify(gotGroups));
for (const [a, b, want] of SH.dayPairs) if (T.sameDayStars(a, b) !== want) fails.push('依日雜曜判斷不符：' + a + ' / ' + b);
if (fails.length) {
  console.log(fails.join('\n'));
  process.exit(1);
}
console.log('chart_type：' + DATA.cases.length + ' 組盤型的修正、代表生辰與同盤型生辰，及 ' + Object.keys(SH.groups).length + ' 組共盤分組與 App 一致');
