// 看盤題庫：規則檢查（每種題型手算核對）＋產生兩端共用基準檔 app/fixtures/quiz_questions.json
// （node quiz_test.mjs --write 重寫；flutter_app/test/quiz_test.dart 讀同一份）
import { createRequire } from 'module';
import fs from 'fs';
import assert from 'assert/strict';
const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const T = require('./tools.js');
const R = require('./relations.js');
const Q = require('./quiz.js');

const FX = new URL('../app/fixtures/quiz_questions.json', import.meta.url);
const PATTERNS = JSON.parse(fs.readFileSync(new URL('../knowledge/patterns.json', import.meta.url), 'utf8'));
const OVERLAY_RULES = JSON.parse(fs.readFileSync(new URL('../knowledge/overlay_rules.json', import.meta.url), 'utf8'));
const KB = JSON.parse(fs.readFileSync(new URL('../flutter_app/assets/kb.json', import.meta.url), 'utf8'));
const QUIZ_OPTS = { year: 2026, patterns: PATTERNS, overlayRules: OVERLAY_RULES, kb: KB };
const chartOf = (b) => Z.chartFromSolar({ y: b.y, m: b.m, d: b.d, h: b.h, mi: b.mi }, b.gender);

// 亂數與生辰
const r = Q.rng(42);
const rngSeq = Array.from({ length: 8 }, () => r());
const births = Array.from({ length: 40 }, (_, i) => Q.randomBirth(1000 + i));

// 每張盤每種題型
const cases = [];
births.forEach((b, n) => {
  const chart = chartOf(b);
  for (const t of Q.TYPES) {
    const seed = (n + 1) * 7 + t.id.length;
    const q = Q.question(chart, t.id, seed, QUIZ_OPTS);
    cases.push({ birth: n, type: t.id, seed, q });
  }
});
const nexts = births.slice(0, 12).map((b, n) => ({ birth: n, seed: 500 + n, q: Q.next(chartOf(b), ['flyJi', 'selfHua', 'flank', 'decadeJi'], 500 + n, { year: 2030 }) }));

// UTC 02:00：台灣（UTC+8）與 CI（UTC）都是同一天，到期日與時間字串兩邊一致
const now = new Date(Date.UTC(2026, 10, 26, 2, 0));
const card = Q.cardOf(cases[2].q, '陳一號', now);
let stat = null;
[true, false, false, true].forEach((ok) => { stat = Q.recorded(stat, ok, now); });
const learning = {
  'quiz-stat:flank': { attempts: 5, correct: 1, updatedAt: now.toISOString() },
  'quiz-stat:selfHua': { attempts: 5, correct: 1, updatedAt: now.toISOString() },
  'quiz-stat:flyJi': { attempts: 2, correct: 0, updatedAt: now.toISOString() },
  'quiz-stat:mingSystem': { attempts: 10, correct: 2, updatedAt: now.toISOString() },
  'quiz-stat:birthHua': { attempts: 3, correct: 4, updatedAt: now.toISOString() },
};
const fixture = {
  rngSeq, births, cases, nexts, card, stat,
  stats: Q.stats(learning), weakest: Q.weakest(learning), learning,
  valid: [learning['quiz-stat:flank'], learning['quiz-stat:birthHua'], { attempts: 1, correct: 1 }, [1], { attempts: -1, correct: 0, updatedAt: now.toISOString() }].map(Q.validStat),
};

// ---------------------------------------------------------------- 規則檢查
assert.ok(rngSeq.every((x) => x >= 0 && x < 1) && new Set(rngSeq).size === 8);
assert.deepEqual(Q.randomBirth(7), Q.randomBirth(7), '同一種子同一人');
const made = cases.filter((c) => c.q);
for (const { q } of made) {
  assert.equal(q.options.length, 4, q.prompt);
  assert.equal(new Set(q.options).size, 4, '選項不重複：' + q.options);
  assert.ok(q.answer >= 0 && q.answer < 4);
}
const RARE_TYPES = new Set([
  'emptyBorrow', 'birthSelfReact', 'luJiSame', 'specialJi',
  'sanheGong', 'anheHua', 'zhongzhouPattern', 'overlayRuleText', 'patternMatch',
]);
for (const t of Q.TYPES) {
  const n = made.filter((c) => c.type === t.id).length;
  const min = RARE_TYPES.has(t.id) ? 1 : 30;
  assert.ok(n >= min, t.id + ' 40 張盤至少 ' + min + ' 張出得了題（實際 ' + n + '）');
}
// 答案位置分散（不會老是 A）
const at = [0, 1, 2, 3].map((i) => made.filter((c) => c.q.answer === i).length);
assert.ok(Math.min(...at) > made.length / 8, '答案位置分散：' + at);

// 手算核對：逐題用另一種寫法重算答案
births.forEach((b, n) => {
  const chart = chartOf(b);
  const get = (type) => cases.find((c) => c.birth === n && c.type === type).q;
  const ans = (q) => q.options[q.answer];
  const name = (i) => chart.palaces[i].name;
  // 生年四化：直接查年干四化表
  const bh = get('birthHua');
  if (bh) {
    const hua = /生年化(.)/.exec(bh.prompt)[1];
    const star = Z.sihuaQuad(chart.yearGan, chart.school)['祿權科忌'.indexOf(hua)];
    assert.equal(ans(bh), name(chart.palaces.findIndex((p) => p.stars.includes(star))), bh.basis);
  }
  // 化忌沖：宮干查表、找星、取對宮
  const fj = get('flyJi');
  if (fj) {
    const src = chart.palaces.findIndex((p) => fj.prompt.startsWith(Q.palaceLabel(chart, p.index) + '宮干'));
    const star = Z.sihuaQuad(Z.GAN.indexOf(chart.palaces[src].gan), chart.school)[3];
    const tgt = chart.palaces.findIndex((p) => p.stars.includes(star));
    assert.equal(ans(fj), name((tgt + 6) % 12), fj.basis);
  }
  // 自化：正解那宮的宮干化出的星就在本宮；錯誤選項都沒有同一種自化
  const sh = get('selfHua');
  if (sh) {
    const hua = /自化(.)/.exec(sh.prompt)[1];
    const own = (i) => chart.palaces[i].stars.includes(Z.sihuaQuad(Z.GAN.indexOf(chart.palaces[i].gan), chart.school)['祿權科忌'.indexOf(hua)]);
    sh.options.forEach((o, k) => assert.equal(own(chart.palaces.findIndex((p) => p.name === o)), k === sh.answer, sh.prompt + ' ' + o));
  }
  // 三方四正的煞：本宮、對宮、三合逐宮數
  const sf = get('sanfangSha');
  const i = chart.palaces.findIndex((p) => sf.prompt.startsWith(Q.palaceLabel(chart, p.index) + '的三方四正'));
  const SHA = ['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'];
  const cnt = [i, (i + 6) % 12, (i + 4) % 12, (i + 8) % 12].reduce((a, j) => a + chart.palaces[j].stars.filter((s) => SHA.includes(s)).length, 0);
  assert.equal(ans(sf), String(cnt), sf.basis);
  // 流年命宮：流年地支那一格
  const am = get('annualMing');
  const y = +/^(\d+) 年/.exec(am.prompt)[1];
  assert.equal(ans(am), name((y - 4) % 12), am.basis);
  // 大限化忌
  const dj = get('decadeJi');
  if (dj) {
    const p = chart.palaces.find((x) => dj.prompt.includes('大限命宮在本命' + x.name + '，'));
    const star = Z.sihuaQuad(Z.GAN.indexOf(p.gan), chart.school)[3];
    assert.equal(ans(dj), name(chart.palaces.findIndex((x) => x.stars.includes(star))), dj.basis);
  }
  // 夾宮：左右鄰宮各有一顆成對的星
  const fl = get('flank');
  if (fl) {
    const k = chart.palaces.findIndex((p) => fl.prompt.startsWith(Q.palaceLabel(chart, p.index) + '被'));
    const L = chart.palaces[(k + 11) % 12].stars, Rr = chart.palaces[(k + 1) % 12].stars;
    const PAIRS = [['紫府夾', '紫微', '天府'], ['日月夾', '太陽', '太陰'], ['昌曲夾', '文昌', '文曲'], ['左右夾', '左輔', '右弼'], ['魁鉞夾', '天魁', '天鉞'],
      ['火鈴夾', '火星', '鈴星'], ['空劫夾', '地空', '地劫'], ['羊陀夾', '擎羊', '陀羅']];
    const want = PAIRS.filter(([, a, b2]) => (L.includes(a) && Rr.includes(b2)) || (L.includes(b2) && Rr.includes(a))).map(([n2]) => n2).join('、');
    assert.equal(ans(fl), want, fl.prompt);
  }
  // 命宮星系
  const ms = get('mingSystem');
  assert.equal(ans(ms), Q.systemLabel(chart, chart.mingIndex));
});
assert.ok(nexts.every((x) => x.q && ['flyJi', 'selfHua', 'flank', 'decadeJi'].includes(x.q.type)), 'next 只出指定題型');
assert.ok(new Set(nexts.map((x) => x.q.type)).size >= 3, 'next 會輪到不同題型');
assert.equal(card.lastResult, 'wrong');
assert.ok(card.question.startsWith('【陳一號】') && card.question.includes('\nA. ') && card.answer.includes(cases[2].q.basis));
assert.ok(require('./research.js').validCard(card), '答錯的題是合格的複習卡');
assert.deepEqual([stat.attempts, stat.correct], [4, 2]);
assert.equal(fixture.weakest.id, 'mingSystem', '同為 20% 時答得多的優先');
assert.deepEqual(fixture.valid, [true, false, false, false, false]);
assert.equal(R.palaceRelations !== undefined && T.flyingFrom !== undefined, true);

// ---------------------------------------------------------------- 基準檔
const json = JSON.stringify(fixture, null, 1) + '\n';
if (process.argv.includes('--write')) {
  fs.writeFileSync(FX, json);
  console.log('已寫入 app/fixtures/quiz_questions.json');
} else {
  assert.equal(fs.readFileSync(FX, 'utf8'), json, '基準檔與目前結果不同（規則改了就 --write 重寫，並讓 App 測試跟上）');
}
console.log('quiz_test: 全部通過（' + made.length + ' 題，答案位置 ' + at.join('／') + '）');
