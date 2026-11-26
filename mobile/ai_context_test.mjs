// AI 助教教材上下文：與 Flutter 版對跑（app/fixtures/ai_context.json 由 flutter_app/tool/export_ai.dart 產生）
// 用法：node ai_context_test.mjs
import { readFileSync, writeFileSync } from 'node:fs';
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
  // 0.52.0 宮位四面與時間疊盤：流年命宮＋提問相關宮位；App 的 relationStackLines 對同一份基準逐字比對
  check(insights.includes('【2026年宮位四面與時間疊盤】') && insights.includes('- 流年命宮（') && insights.includes('- 流年官祿（') &&
    insights.includes('  夾宮：') && insights.includes('  暗合') && insights.includes('  時間疊盤：凶 '), 'buildInsights 應含宮位四面與時間疊盤');
  const relCases = [[[1990, 7, 12, 4, 56], '男', 2026, '今年工作發展如何？'], [[1960, 1, 15, 13, 0], '男', 2028, '財運怎麼樣'],
    [[1983, 6, 14, 16, 19], '女', 2031, '感情與健康'], [[1975, 11, 13, 23, 20], '男', 2030, '']];
  const relGot = relCases.map(([b, g, y, q]) => {
    const c = Z.chartFromSolar({ y: b[0], m: b[1], d: b[2], h: b[3], mi: b[4] }, g);
    return { input: { birth: b, gender: g, year: y, question: q }, lines: A.relationStackLines(c, Z.overlay(c, y), q) };
  });
  const RF = new URL('../app/fixtures/ai_relation_lines.json', import.meta.url);
  if (process.argv.includes('--write')) writeFileSync(RF, JSON.stringify(relGot, null, 1) + '\n');
  check(eq(relGot, JSON.parse(readFileSync(RF, 'utf8'))), '宮位四面與時間疊盤摘要與基準檔不同（改了請 --write 並確認）');
  // 命宮星系原型與運限碰撞（60 星系＋本命／大限／流年碰撞雷達）；App 的 archetypeCollisionLines 對同一份基準逐字比對
  check(insights.includes('【命宮星系原型與2026年運限碰撞】') && insights.includes('- 命宮星系：') && insights.includes('- 運限碰撞（本命＋大限＋流年'),
    'buildInsights 應含命宮星系原型與運限碰撞');
  const acCases = [[[1990, 7, 12, 4, 56], '男', 2026], [[1960, 1, 15, 13, 0], '男', 2028], [[1983, 6, 14, 16, 19], '女', 2031],
    [[1975, 11, 13, 23, 20], '男', 2030], [[2001, 2, 3, 8, 30], '女', null]];
  const acGot = acCases.map(([b, g, y]) => {
    const c = Z.chartFromSolar({ y: b[0], m: b[1], d: b[2], h: b[3], mi: b[4] }, g);
    return { input: { birth: b, gender: g, year: y }, lines: A.archetypeCollisionLines(c, y == null ? null : Z.overlay(c, y)) };
  });
  const AF = new URL('../app/fixtures/ai_archetype_lines.json', import.meta.url);
  if (process.argv.includes('--write')) writeFileSync(AF, JSON.stringify(acGot, null, 1) + '\n');
  check(eq(acGot, JSON.parse(readFileSync(AF, 'utf8'))), '命宮星系原型與運限碰撞摘要與基準檔不同（改了請 --write 並確認）');
  check(acGot.some((x) => x.lines.some((l) => l.startsWith('  ⚠ '))), '測試盤中應至少有一則凶的碰撞警訊');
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
