// AI 助教教材上下文：與 Flutter 版對跑（app/fixtures/ai_context.json 由 flutter_app/tool/export_ai.dart 產生）
// 用法：node ai_context_test.mjs
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
globalThis.window = globalThis;
const Z = require('./ziwei.js');
require('./kb.js');
require('./teachers.js');
require('./patterns.js');
const A = require('./ai_context.js');
const L = require('./learn.js');
const P = require('./prefs.js');
const ai = L.make({ Z, pn: P.pn, palaceText: P.palaceText });
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/ai_context.json', import.meta.url), 'utf8'));
const kb = {};
window.KB.entries.forEach((e) => { kb[e.id] = e; });

const fails = [];
let n = 0;
const check = (ok, msg) => { n++; if (!ok) fails.push(msg); };
const eq = (a, b) => JSON.stringify(a) === JSON.stringify(b);

let refs = 0;
for (const cs of DATA.cases) {
  const b = cs.input;
  const c = Z.chartFromSolar({ y: b[0], m: b[1], d: b[2], h: b[3], mi: b[4] }, b[5]);
  const ctx = A.build(c, cs.q, kb, window.TEACHERS.entries, window.PATTERNS);
  const tag = b.join(' ') + ' 「' + cs.q + '」';
  check(eq(ctx.palaces, cs.ctx.palaces), tag + ' 宮位 ' + ctx.palaces.join(',') + ' ≠ ' + cs.ctx.palaces.join(','));
  check(eq(ctx.patterns, cs.ctx.patterns), tag + ' 格局');
  check(ctx.refs.length === cs.ctx.refs.length, tag + ' 條數 ' + ctx.refs.length + ' ≠ ' + cs.ctx.refs.length);
  cs.ctx.refs.forEach((r, i) => { refs++; check(eq(ctx.refs[i], r), tag + ' ' + r.id); });
  check(ctx.block === cs.ctx.block, tag + ' 教材區塊');
  check(ai.buildPrompt(c, cs.q, ctx) === cs.prompt, tag + ' 完整提問');
  DATA.answers.forEach((a, k) => check(eq(A.cited(ctx, a).map((r) => r.id), cs.cited[k]), tag + ' 引用解析 ' + k));
  check(ctx.refs.length > 0, tag + ' 應有教材條目');
}
if (fails.length) {
  console.log('FAIL ' + fails.length + ' / ' + n);
  fails.slice(0, 20).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log('PASS AI 教材上下文 ' + n + ' 項（' + DATA.cases.length + ' 組、' + refs + ' 條教材）與 Flutter 版一致');
