// 本命版主題：與 Flutter 版對跑（app/fixtures/natal_topics.json 由 flutter_app/tool/export_natal.dart 產生）
// 用法：node natal_test.mjs
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
globalThis.window = globalThis;
const Z = require('./ziwei.js');
require('./kb.js');
require('./teachers.js');
require('./patterns.js');
require('./natal_topics.js');
globalThis.ZiweiPrefs = require('./prefs.js');
const N = require('./natal.js');
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/natal_topics.json', import.meta.url), 'utf8'));
const kb = {};
window.KB.entries.forEach((e) => { kb[e.id] = e; });

const fails = [];
let n = 0;
const check = (ok, msg) => { n++; if (!ok) fails.push(msg); };

let items = 0;
const ids = new Set();
for (const cs of DATA.cases) {
  const b = cs.input;
  const c = Z.chartFromSolar({ y: b[0], m: b[1], d: b[2], h: b[3], mi: b[4] }, b[5]);
  const exp = cs.topic;
  ids.add(exp.id);
  const got = N.natalTopic(c, exp.id, window.NATAL_TOPICS, kb, window.TEACHERS.entries, window.PATTERNS);
  const tag = b.join(' ') + ' ' + exp.title;
  check(JSON.stringify([got.title, got.question, got.intro, got.keywords]) === JSON.stringify([exp.title, exp.question, exp.intro, exp.keywords]), tag + ' 標題與關鍵字');
  exp.sections.forEach((s, k) => {
    const g = got.sections[k];
    check(g.title === s.title && g.lead === s.lead, tag + ' ' + s.title + '：' + g.lead + ' ≠ ' + s.lead);
    check(g.items.length === s.items.length, tag + ' ' + s.title + ' 條數 ' + g.items.length + ' ≠ ' + s.items.length);
    s.items.forEach((it, j) => { items++; check(JSON.stringify(g.items[j]) === JSON.stringify(it), tag + ' ' + s.title + ' 第 ' + (j + 1) + ' 條'); });
  });
  check(exp.sections.some((s) => s.items.length > 0), tag + ' 應有教材說法');
}
check(ids.size === window.NATAL_TOPICS.topics.length, '每個本命主題都要對跑');
if (fails.length) {
  console.log('FAIL ' + fails.length + ' / ' + n);
  fails.slice(0, 20).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log('PASS 本命主題 ' + n + ' 項（' + DATA.cases.length + ' 組、' + items + ' 條教材）與 Flutter 版一致');
