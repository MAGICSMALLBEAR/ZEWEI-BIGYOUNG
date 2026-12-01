// 自訂十干四化（門派 customSihua）：與 Flutter 版對跑
// 對照資料 app/fixtures/custom_sihua.json 由 flutter_app/tool/export_custom_sihua.dart 產生。
// 用法：node custom_sihua_test.mjs
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/custom_sihua.json', import.meta.url), 'utf8'));
const fails = [];
let n = 0;
const eq = (got, want, tag) => { n++; if (JSON.stringify(got) !== JSON.stringify(want)) fails.push(tag + '：' + JSON.stringify(got) + ' ≠ ' + JSON.stringify(want)); };
const sorted = (o) => Object.fromEntries(Object.keys(o).sort().map((k) => [k, o[k]]));

for (const [raw, want] of DATA.normalize) eq(Z.normalizeCustomSihua(raw), want, '正規化 ' + JSON.stringify(raw));
for (const c of DATA.cases) {
  const [y, m, d, h, mi, g] = c.input;
  const chart = Z.chartFromSolar({ y, m, d, h, mi }, g, { customSihua: c.custom });
  const tag = c.input.join(' ') + ' ' + c.custom.slice(0, 12);
  eq(chart.palaces.map((p) => sorted(p.sihua)), c.birth, tag + ' 生年四化落宮');
  eq([...Array(10).keys()].map((gan) => Z.sihuaQuad(gan, chart.school)), c.quads, tag + ' 十干四化');
  const ov = Z.overlay(chart, 2026);
  eq(sorted(ov.decade.sihua), sorted(c.decade), tag + ' 大限四化');
  eq(sorted(ov.annual.sihua), sorted(c.annual), tag + ' 流年四化');
}
if (fails.length) { console.log('FAIL ' + fails.length + '/' + n); fails.slice(0, 10).forEach((f) => console.log(' - ' + f)); process.exit(1); }
console.log('PASS 自訂十干四化 ' + n + ' 項與 App 一致');
