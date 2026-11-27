/**
 * 0.33.0 之後：定盤特徵核對、AI 進階分析、合盤 AI 文本、首輪／追問提問——PWA vs Flutter 版
 * 對照資料 app/fixtures/priority.json 由 flutter_app/tool/export_priority.dart 產生。
 * 用法: node priority_test.mjs
 */
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
globalThis.window = globalThis;
const Z = require('./ziwei.js');
const P = require('./prefs.js');
globalThis.ZiweiPrefs = P;
globalThis.ZiweiTools = require('./tools.js');
globalThis.ZiweiChartText = require('./chart_text.js');
require('./overlay_rules.js'); // 掛在 window.OVERLAY_RULES（不是 module.exports）
const OR = window.OVERLAY_RULES;
const X = require('./extra.js')(Z);
const A = require('./ai_context.js');
const REL = require('./relation.js')(Z, X);
const L = require('./learn.js');
const ai = L.make({ Z, pn: P.pn, palaceText: P.palaceText });
const D = JSON.parse(readFileSync(new URL('../app/fixtures/priority.json', import.meta.url), 'utf8'));

const fails = [];
let total = 0;
const check = (ok, msg) => { total++; if (!ok) fails.push(msg); };
const firstDiff = (a, b) => {
  const la = String(a).split('\n'), lb = String(b).split('\n');
  for (let i = 0; i < Math.max(la.length, lb.length); i++) if (la[i] !== lb[i]) return `第 ${i + 1} 行：${la[i]} ≠ ${lb[i]}`;
  return '';
};
const chartOf = ([y, m, d, h, mi, g]) => Z.chartFromSolar({ y, m, d, h, mi }, g);

for (const t of D.traits) {
  const got = X.evaluateTraits(chartOf(t.input), D.traitIds).map((r) => ({ rule: r.rule, ok: r.ok, detail: r.detail }));
  check(got.length === t.rules.length, `特徵 ${t.input} 條數 ${got.length} ≠ ${t.rules.length}`);
  t.rules.forEach((e, i) => {
    const g = got[i] || {};
    check(g.rule === e.rule && g.ok === e.ok && g.detail === e.detail,
      `特徵 ${t.input} ${e.rule}：${JSON.stringify(g)} ≠ ${JSON.stringify(e)}`);
  });
}

for (const c of D.insights) {
  const ch = chartOf(c.input);
  const ov = c.overlay ? Z.overlay(ch, 2026) : null;
  const text = A.buildInsights(ch, {
    overlay: ov, overlayRules: OR,
    palaceNotes: c.overlay ? D.notes : null, events: c.overlay ? D.events : [], question: c.q,
  });
  const tag = `進階分析 ${c.input} 「${c.q}」${c.overlay ? ' 疊2026' : ''}`;
  check(text === c.insights, tag + ' ' + firstDiff(text, c.insights));
  const prompt = ai.buildPrompt(ch, c.q, null, undefined, text);
  check(prompt === c.prompt, tag + ' 首輪提問 ' + firstDiff(prompt, c.prompt));
}

for (const f of D.followUps) {
  const p = ai.buildFollowUpPrompt(f.q, null);
  check(p === f.prompt, `追問「${f.q}」 ` + firstDiff(p, f.prompt));
}

for (const s of D.synastry) {
  const me = chartOf(s.me), other = chartOf(s.other);
  const doc = A.buildSynastryDoc({
    me, other, synastry: X.synastry(me, me.birthSolar, other, other.birthSolar),
    deep: X.synastryDeep(me, other, 2026), meName: '甲方', otherName: '乙方',
    relation: s.relType ? REL.relationReport(me, other, s.relType, { year: 2026 }) : null,
  });
  check(doc === s.doc, `合盤 ${s.me} ↔ ${s.other} ` + firstDiff(doc, s.doc));
}

if (fails.length) {
  console.log('FAIL ' + fails.length + ' / ' + total);
  fails.slice(0, 15).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log(`PASS AI 多輪／合盤 AI／定盤特徵 ${total} 項（特徵 ${D.traits.length} 盤、進階分析 ${D.insights.length}、追問 ${D.followUps.length}、合盤 ${D.synastry.length} 組）與 Flutter 版一致`);
