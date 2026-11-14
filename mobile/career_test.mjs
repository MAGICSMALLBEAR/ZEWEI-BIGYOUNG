// 「適合什麼工作」與 Flutter 版對跑（app/fixtures/career.json 由 flutter_app/tool/export_career.dart 產生）
// PWA 用自己的 kb.js、teachers.js，順便確認與 App 的教材資料一致。用法：node career_test.mjs
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
globalThis.window = globalThis;
const Z = require('./ziwei.js');
require('./kb.js');
require('./teachers.js');
const C = require('./career.js');
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/career.json', import.meta.url), 'utf8'));
const kb = {};
window.KB.entries.forEach((e) => { kb[e.id] = e; });

const fails = [];
let n = 0;
const check = (ok, msg) => { n++; if (!ok) fails.push(msg); };

let items = 0;
for (const cs of DATA.cases) {
  const b = cs.input;
  const c = Z.chartFromSolar({ y: b[0], m: b[1], d: b[2], h: b[3], mi: b[4] }, b[5]);
  const got = C.careerFit(c, kb, window.TEACHERS.entries);
  const exp = cs.fit;
  check(JSON.stringify(got.keywords) === JSON.stringify(exp.keywords), b.join(' ') + ' 關鍵字');
  exp.sections.forEach((s, k) => {
    const g = got.sections[k];
    check(g.title === s.title && g.lead === s.lead, b.join(' ') + ' ' + s.title + ' 開頭：' + g.lead + ' ≠ ' + s.lead);
    check(g.items.length === s.items.length, b.join(' ') + ' ' + s.title + ' 條數 ' + g.items.length + ' ≠ ' + s.items.length);
    s.items.forEach((it, j) => {
      items++;
      check(JSON.stringify(g.items[j]) === JSON.stringify(it), b.join(' ') + ' ' + s.title + ' 第 ' + (j + 1) + ' 條');
    });
  });
  check(exp.sections[0].items.length > 0, b.join(' ') + ' 工作舞台應有教材說法');
}
if (fails.length) {
  console.log('FAIL ' + fails.length + ' / ' + n);
  fails.slice(0, 20).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log('PASS 適合什麼工作 ' + n + ' 項（' + DATA.cases.length + ' 張盤、' + items + ' 條教材）與 Flutter 版一致');
