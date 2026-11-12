// 顯示設定：宮名切換、中宮各行、版面解析，與 Flutter 版對跑
// （app/fixtures/prefs.json 由 flutter_app/tool/export_prefs.dart 產生）
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const B = require('./bazi.js')(Z);
const P = require('./prefs.js');
const center = P.make({ Z, B, Shensha: require('./shensha.js'), Tools: require('./tools.js') });
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/prefs.json', import.meta.url), 'utf8'));

const fails = [];
let n = 0;
const eq = (got, want, tag) => { n++; if (JSON.stringify(got) !== JSON.stringify(want)) fails.push(tag + '：' + JSON.stringify(got) + ' ≠ ' + JSON.stringify(want)); };

for (const c of DATA.naming) {
  P.applyNaming(c.settings);
  for (const [k, v] of Object.entries(c.pn)) eq(P.pn(k), v, 'pn ' + JSON.stringify(c.settings) + ' ' + k);
  for (const [k, v] of Object.entries(c.text)) eq(P.palaceText(k), v, 'text ' + JSON.stringify(c.settings) + ' ' + k);
}

const all = Object.keys(P.CENTER_ITEMS).map((id) => ({ id, on: true }));
for (const c of DATA.center) {
  P.applyNaming(c.naming);
  const [y, m, d, h, mi, g] = c.input;
  const chart = Z.chartFromSolar({ y, m, d, h, mi }, g);
  const lines = center.centerLines({
    chart, ov: Z.overlay(chart, y + 40), privacy: c.privacy,
    record: { name: '王同學', relationship: '朋友', category: '測試', centerNote: '{姓名}{關係}・{虛歲}歲 {未知}' },
    sharedText: '{分類} {流年}{流年干支} {大限} {命宮}{身宮} {局數}{性別}{年干支} {今天}',
    today: new Date(2026, 10, 12),
  }, all);
  eq(lines.map((l) => [l.kind, l.label, l.value]), c.lines, 'center ' + c.input.join(' ') + (c.privacy ? ' 隱私' : '') + ' ' + c.naming.palaceFriend);
}
P.applyNaming({});

for (const c of DATA.layout) {
  eq(P.centerLayoutOf(c.raw).map((i) => [i.id, i.on]), c.items, 'layout ' + JSON.stringify(c.raw));
}

if (fails.length) {
  console.log('FAIL 顯示設定 ' + fails.length + ' 項不一致');
  fails.slice(0, 12).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log('PASS 宮名切換／中宮顯示／版面解析 ' + n + ' 項與 Flutter 版一致');
