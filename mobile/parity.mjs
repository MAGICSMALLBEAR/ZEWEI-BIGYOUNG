/**
 * 對跑：JS 引擎 vs Python 引擎（105 張盤）
 * 用法: node parity.mjs
 */
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const R = require('./relations.js');
const TS = require('./time_stack.js');

const TOP = JSON.parse(readFileSync(new URL('../knowledge/topics.json', import.meta.url), 'utf8'));
const canon = (v) => (Array.isArray(v) ? '[' + v.map(canon).join(',') + ']' :
  v && typeof v === 'object' ? '{' + Object.keys(v).sort().map((k) => JSON.stringify(k) + ':' + canon(v[k])).join(',') + '}' :
  JSON.stringify(v));
const OVR = JSON.parse(readFileSync(new URL('../knowledge/overlay_rules.json', import.meta.url), 'utf8'));
const PAT = JSON.parse(readFileSync(new URL('../knowledge/patterns.json', import.meta.url), 'utf8'));
const cases = JSON.parse(readFileSync(new URL('../app/fixtures/expected.json', import.meta.url), 'utf8'));
const fails = [];
const check = (cond, msg) => { if (!cond) fails.push(msg); };

const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);
for (const c of cases) {
  const input = c.input;
  const chart = Z.chartFromSolar({ y: input.y, m: input.m, d: input.d, h: input.h, mi: input.mi }, input.g);
  const tag = `${input.y}-${input.m}-${input.d} ${input.h}:${input.mi} ${input.g}`;

  check(JSON.stringify([chart.lunar.year, chart.lunar.month, chart.lunar.day, chart.lunar.isLeap])
    === JSON.stringify(c.lunar), `${tag} 農曆不符 ${JSON.stringify(chart.lunar)} vs ${JSON.stringify(c.lunar)}`);
  check(Z.GAN[chart.yearGan] + Z.ZHI[chart.yearZhi] === c.year_gz, `${tag} 年干支不符`);
  check(chart.mingIndex === c.ming, `${tag} 命宮不符`);
  check(chart.shenIndex === c.shen, `${tag} 身宮不符`);
  check(chart.bureau === c.bureau, `${tag} 五行局不符 ${chart.bureau} vs ${c.bureau}`);
  check(chart.ziweiIndex === c.ziwei, `${tag} 紫微位置不符`);

  for (let i = 0; i < 12; i++) {
    const js = chart.palaces[i];
    const py = c.palaces[i];
    check(js.name === py.name, `${tag} ${i} 宮名不符 ${js.name} vs ${py.name}`);
    check(js.gan === py.gan, `${tag} ${i} 宮干不符`);
    check(JSON.stringify(js.stars.slice().sort()) === JSON.stringify(py.stars),
      `${tag} ${i} 星曜不符 ${JSON.stringify(js.stars.slice().sort())} vs ${JSON.stringify(py.stars)}`);
    check(JSON.stringify(js.sihua) === JSON.stringify(py.sihua), `${tag} ${i} 四化不符`);
    check(JSON.stringify(js.decade) === JSON.stringify(py.decade), `${tag} ${i} 大限不符`);
    check(JSON.stringify(js.brightness) === JSON.stringify(py.brightness), `${tag} ${i} 廟旺不符`);
    check(JSON.stringify(Z.borrowedStars(chart, i)) === JSON.stringify(py.borrowed), `${tag} ${i} 借對宮不符`);
  }
  for (const k of Object.keys(c.relative)) {
    check(Z.relativePalace(chart, k).index === c.relative[k], `${tag} ${k} 宮位轉換不符`);
  }
  check(JSON.stringify(Z.influence(chart.mingIndex)) === JSON.stringify(c.influence), `${tag} 影響範圍不符`);
  // 三代論與引動
  const yd = c.yindong;
  const o = Z.yearOverview(chart, c.year, PAT);
  check(o.mingMing === yd.ming_ming, `${tag} 命宮疊命宮不符`);
  check(same(o.annualMingOn, yd.annual_ming_on) && o.decadeMingOn === yd.decade_ming_on, `${tag} 命宮所踩宮位不符`);
  check(same(o.stacks.map((s) => [s.index, s.kind, s.items]), yd.stacks), `${tag} 疊星不符 ${JSON.stringify(o.stacks)}`);
  check(same(o.yuji.map((y) => [y.index, y.rest]), yd.yuji), `${tag} 雙忌找餘忌不符`);
  check(same(o.newPatterns.map((h) => [h.index, h.id]), yd.new_patterns), `${tag} 流年新增格局不符`);
  yd.topics.forEach(([topic, dir, rules, layers]) => {
    const tc = Z.topicCheck(chart, c.year, topic, dir);
    check(same(tc.rules.map((r) => [r.rule, r.ok, r.detail]), rules), `${tag} ${topic}${dir} 判斷式不符 ${JSON.stringify(tc.rules)}`);
    check(same(tc.layers.map((x) => [x.layer, x.index, x.signs['凶'], x.signs['吉']]), layers), `${tag} ${topic}${dir} 三代徵兆不符`);
  });
  // 主題報告：整份（鍵排序後）逐字比對
  const tr = Z.topicReport(chart, c.year, c.topic.id, TOP, PAT);
  delete tr.teaching; delete tr.source;
  check(canon(tr) === canon(c.topic), `${tag} 主題報告 ${c.topic.id} 不符`);
  // 0.29.0 時間層：大限版、流月版（月份 = 序號 % 12 + 1，與 tools/make_parity_cases.py 相同）
  for (const [key, scope] of [['topic_decade', '大限'], ['topic_month', '流月']]) {
    const exp = c[key];
    if (!exp) continue;
    const month = scope === '流月' ? Number(exp.label.match(/^閏?(\d+)月/)[1]) : undefined;
    const got = Z.topicReport(chart, c.year, exp.id, TOP, PAT, scope, month, false);
    delete got.teaching; delete got.source;
    check(canon(got) === canon(exp), `${tag} ${scope}版主題報告 ${exp.id} 不符`);
  }
  const pats = Z.findPatterns(chart, PAT).map((h) => [h.index, h.id]);
  check(JSON.stringify(pats) === JSON.stringify(c.patterns), `${tag} 格局不符 ${JSON.stringify(pats)}`);

  const ov = Z.overlay(chart, c.year);
  // 疊宮規則（進階班）：連續 12 年命中與暗合示例
  const stackGot = [];
  for (let y = c.year; y < c.year + 12; y++) {
    for (const h of Z.overlayRuleHits(chart, Z.overlay(chart, y), OVR)) stackGot.push([y, h.index, h.rule.id]);
  }
  check(same(stackGot, c.overlay_rules.stack), `${tag} 疊宮規則命中不符 ${JSON.stringify(stackGot)}`);
  check(same(Z.anheRuleIndex(chart, OVR), c.overlay_rules.anhe), `${tag} 暗合示例不符`);
  check(ov.age === c.overlay.age, `${tag} 虛歲不符`);
  // 童限（起運前虛歲 1–5）
  for (let age = 1; age <= 6; age++) {
    const t = Z.tongxianOf(chart, age), py = c.tongxian[age - 1];
    const got = t && [age, t.mingIndex, t.gz, t.label, Object.fromEntries(Object.entries(t.sihua).map(([k, v]) => [v, k])), t.stars];
    check(JSON.stringify(got && [got[0], got[1], got[2], got[3]]) === JSON.stringify(py && [py[0], py[1], py[2], py[3]]) &&
      (!py || (Object.keys(py[4]).every((k) => got[4][k] === py[4][k]) && same(got[5], py[5]))), `${tag} 童限虛歲${age}不符 ${JSON.stringify(got)}`);
  }
  check(Z.overlay(chart, chart.lunar.year).decade.label === c.birth_year_decade, `${tag} 出生年疊盤大限標籤不符`);
  check(ov.decade.mingIndex === c.overlay.decade[0], `${tag} 大限命宮不符`);
  check(ov.decade.gz === c.overlay.decade[1], `${tag} 大限干支不符 ${ov.decade.gz} vs ${c.overlay.decade[1]}`);
  check(ov.decade.label === c.overlay.decade[2], `${tag} 大限標籤不符`);
  check(ov.annual.mingIndex === c.overlay.annual[0], `${tag} 流年命宮不符`);
  check(ov.annual.gz === c.overlay.annual[1], `${tag} 流年干支不符`);
  check(ov.small.mingIndex === c.overlay.small, `${tag} 小限不符`);
  check(ov.doujunIndex === c.overlay.doujun, `${tag} 斗君不符`);
  check(ov.months[1] === c.overlay.month1, `${tag} 流月不符`);
  // JS 的運限四化為 標記->星；Python 為 星->標記，比對前先反轉
  const inv = (m) => Object.fromEntries(Object.entries(m).map(([k, v]) => [v, k]));
  const sameMap = (a, b) => Object.keys(a).length === Object.keys(b).length && Object.keys(a).every((k) => a[k] === b[k]);
  check(sameMap(inv(ov.decade.sihua), c.overlay.decade_sihua), `${tag} 大限四化不符`);
  check(sameMap(inv(ov.annual.sihua), c.overlay.annual_sihua), `${tag} 流年四化不符`);
  check(same(ov.decade.stars, c.overlay.decade_stars), `${tag} 大限流曜不符 ${JSON.stringify(ov.decade.stars)}`);
  check(same(ov.annual.stars, c.overlay.annual_stars), `${tag} 流年流曜不符`);
  const alt = Z.chartFromSolar({ y: input.y, m: input.m, d: input.d, h: input.h, mi: input.mi }, input.g,
                               { geng: '陽武陰同' });
  const ovAlt = Z.overlay(alt, c.year);
  check(same(alt.palaces.map((p) => p.sihua), c.alt_geng.sihua), `${tag} 陽武陰同 生年四化不符`);
  check(sameMap(inv(ovAlt.decade.sihua), c.alt_geng.decade_sihua), `${tag} 陽武陰同 大限四化不符`);
  check(sameMap(inv(ovAlt.annual.sihua), c.alt_geng.annual_sihua), `${tag} 陽武陰同 流年四化不符`);
  // 0.51.0 時間尺度疊併（每盤兩個尺度；農曆月、日、時支依序號）
  if (c.time_stack) {
    const n = cases.indexOf(c);
    const ps = TS.stackPeriods(chart, c.year, n % 12 + 1, n % 28 + 1, n % 12);
    for (const sc of Object.keys(c.time_stack)) {
      const got = TS.timeStack(chart, sc, ps);
      check(canon(got) === canon(c.time_stack[sc]), `${tag} 時間疊併 ${sc} 不符 ${JSON.stringify(got).slice(0, 300)}`);
    }
  }
  // 0.49.0 宮位四面（三方四正・三合拱・夾宮・暗合）
  if (c.relations) {
    const ly = R.relationLayers(chart, ov);
    const n = cases.indexOf(c);
    const got = [R.palaceRelations(chart, n % 12), R.palaceRelations(chart, chart.mingIndex, ly),
      R.palaceRelations(chart, (n * 5 + 3) % 12, ly)];
    got.forEach((g, k) => check(canon(g) === canon(c.relations[k]),
      `${tag} 宮位四面 #${k} 不符 ${JSON.stringify(g).slice(0, 400)} vs ${JSON.stringify(c.relations[k]).slice(0, 400)}`));
  }
}

// 格局正反盤面（app/fixtures/pattern_boards.json）：涵蓋全部格局
const PB = JSON.parse(readFileSync(new URL('../app/fixtures/pattern_boards.json', import.meta.url), 'utf8'));
const M = Z.makeMatcher(PAT);
const PATS = Object.fromEntries(PAT.patterns.map((p) => [p.id, p]));
for (const pc of PB.cases) {
  const got = (b) => M.match(PATS[pc.id], b, PB.names).map((i) => Z.ZHI[i]);
  check(JSON.stringify(got(pc.pos)) === JSON.stringify(pc.want), `格局 ${pc.id} 應命中 ${pc.want}`);
  check(got(pc.neg).length === 0, `格局 ${pc.id} 不應命中`);
}

console.log(`${fails.length === 0 ? 'PASS' : 'FAIL'}  ${fails.length} problems / ${cases.length} charts`);
fails.slice(0, 12).forEach((f) => console.log(' -', f));
process.exit(fails.length ? 1 : 0);
