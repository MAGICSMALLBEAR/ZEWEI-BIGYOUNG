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

// buildInsights 與 buildSynastryDoc 進階摘要與雙盤合參檢查
{
  globalThis.ZiweiTools = require('./tools.js');
  globalThis.ZiweiChartText = require('./chart_text.js');
  require('./overlay_rules.js'); // 掛在 window.OVERLAY_RULES（不是 module.exports）
  const OR = window.OVERLAY_RULES;
  const X = require('./extra.js')(Z);
  const me = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男');
  const other = Z.chartFromSolar({ y: 1992, m: 3, d: 18, h: 14, mi: 20 }, '女');
  const ov = Z.overlay(me, 2026);
  const insights = A.buildInsights(me, {
    overlay: ov,
    overlayRules: OR,
    palaceNotes: { '官祿': '今年準備轉調研發部門' },
    events: [{ year: 2025, month: 6, palace: '官祿', direction: '吉', title: '獲得晉升', outcome: '應驗', notes: '考核優秀' }],
    question: '今年工作發展如何？',
  });
  check(insights.includes('【來因宮與飛星結構】') && insights.includes('來因宮：'), 'buildInsights 應含來因宮與飛星結構');
  check(insights.includes('【2026年疊宮與引動重點】') && insights.includes('三代引動計分：'), 'buildInsights 應含流年疊宮與三代引動計分');
  check(insights.includes('【命主個人筆記與事件紀錄】') && insights.includes('獲得晉升'), 'buildInsights 應含個人筆記與事件紀錄');
  const syn = X.synastry(me, me.birthSolar, other, other.birthSolar);
  const deep = X.synastryDeep(me, other, 2026);
  const synDoc = A.buildSynastryDoc({ me, other, synastry: syn, deep, meName: '甲方', otherName: '乙方' });
  check(synDoc.includes('【雙人合盤核心分析】') && synDoc.includes('【甲方 命盤】') && synDoc.includes('【乙方 命盤】') &&
        synDoc.includes('【紫微斗數命盤】'), 'buildSynastryDoc 應含雙方完整命盤');
  check(synDoc.includes('大限同步對照') && synDoc.includes('宮干交叉飛星重點'), 'buildSynastryDoc 應含交叉飛星與大限同步');
}

if (fails.length) {
  console.log('FAIL ' + fails.length + ' / ' + n);
  fails.slice(0, 20).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log('PASS AI 教材上下文 ' + n + ' 項（' + DATA.cases.length + ' 組、' + refs + ' 條教材）與 Flutter 版一致');
