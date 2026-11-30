// 紫微占卦（紫卦）引擎：規則檢查＋產生兩端共用基準檔 app/fixtures/zigua.json
// （node zigua_test.mjs --write 重寫；flutter_app/test/zigua_test.dart 讀同一份）
import { createRequire } from 'module';
import fs from 'fs';
import assert from 'assert/strict';
const require = createRequire(import.meta.url);
globalThis.window = globalThis;
const Z = require('./ziwei.js');
require('./kb.js');
require('./teachers.js');
require('./patterns.js');
const G = require('./zigua.js');
const Backup = require('./backup.js');

const FX = new URL('../app/fixtures/zigua.json', import.meta.url);
const kb = {};
window.KB.entries.forEach((e) => { kb[e.id] = e; });
const data = { kb, teachers: window.TEACHERS.entries, patterns: window.PATTERNS };

// ---------------------------------------------------------------- 起卦規則
assert.deepEqual(G.castBranch('number', '789'), { branch: 5, steps: [789, 24, 6] }, '7+8+9=24 → 2+4=6 → 巳');
assert.deepEqual(G.castBranch('number', '999'), { branch: 8, steps: [999, 27, 9] });
assert.deepEqual(G.castBranch('number', '129'), { branch: 11, steps: [129, 12] }, '剛好 12 不再加');
assert.deepEqual(G.castBranch('number', '001'), { branch: 0, steps: [1, 1] });
assert.equal(G.castBranch('number', '000'), null, '總和 0 要重新輸入');
assert.equal(G.castBranch('number', '12'), null, '要 3 位數');
assert.equal(G.castBranch('number', '1234'), null);
assert.deepEqual(G.castBranch('zodiac', '兔'), { branch: 3, steps: [] });
assert.equal(G.castBranch('zodiac', '貓'), null);
for (let n = 1; n <= 999; n++) {
  const r = G.castBranch('number', String(n).padStart(3, '0'));
  assert.ok(r.branch >= 0 && r.branch <= 11, String(n));
}
// 亂序盤：同一種子同一張盤；年份 1700–2500；性別兩種都有
assert.deepEqual(G.randomBirth(7), G.randomBirth(7));
const births = Array.from({ length: 400 }, (_, i) => G.randomBirth(i * 101 + 3));
assert.ok(births.every((b) => b.y >= 1700 && b.y <= 2500 && b.m >= 1 && b.m <= 12 && b.d >= 1 && b.d <= 28));
assert.ok(births.some((b) => b.gender === '男') && births.some((b) => b.gender === '女'));
assert.equal(G.seedOf(4294967296 + 5), 5);

// 閏月改用「本月」時，備份回復後仍依起卦時的規則排盤。
const timeCast = G.makeCast({
  method: 'time', seed: 7, topic: 'love', now: { y: 1990, m: 7, d: 12, h: 4, mi: 56 },
  chartSchool: { leap: '本月' },
});
const savedChart = G.castChart(timeCast);
const savedRecord = G.recordOf(timeCast, G.read(savedChart, timeCast, 'jian', data), '備份重開試卦', '2026-11-27T13:30:00.000Z', 'div-school');
const backup = Backup.toBackup({ history: [], divinations: [savedRecord], extra: { settings: { divinationSchool: 'dageng' } } });
const restored = Backup.merge({ history: [] }, Backup.parseBackup(JSON.stringify(backup)));
assert.equal(restored.extra.settings.divinationSchool, 'dageng');
assert.deepEqual(restored.divinations[0], savedRecord);
assert.equal(G.castChart(restored.divinations[0], { leap: '月中' }).mingIndex, 4);
assert.equal(G.castChart({ ...timeCast, chartSchool: null }, { leap: '月中' }).mingIndex, 5);

// ---------------------------------------------------------------- 對跑資料
const NOW = { y: 2026, m: 11, d: 27, h: 21, mi: 30 };
const casts = [];
for (let k = 0; k < 30; k++) {
  const topic = G.TOPICS[k % G.TOPICS.length].id;
  const school = k % 2 ? 'dageng' : 'jian';
  const seed = 1000 + k * 7919;
  for (const [method, input] of [['zodiac', G.ZODIAC[k % 12]], ['number', String(100 + (k * 37) % 900)], ['time', '']]) {
    const cast = G.makeCast({ method, input, seed, topic, school, now: NOW, range: '三個月內' });
    if (!cast) continue;
    const chart = G.castChart(cast);
    casts.push({
      cast,
      names: chart.palaces.map((p) => p.name),
      jian: G.read(chart, cast, 'jian', data),
      dageng: G.read(chart, cast, 'dageng', data),
    });
  }
}
// 自選宮位
const custom = G.makeCast({ method: 'number', input: '512', seed: 42, topic: 'other', school: 'jian', palaces: ['財帛', '福德'] });
const customChart = G.castChart(custom);
casts.push({ cast: custom, names: customChart.palaces.map((p) => p.name), jian: G.read(customChart, custom, 'jian', data), dageng: G.read(customChart, custom, 'dageng', data) });

const lines = casts.slice(0, 6).map((x) => G.readingLines(x.cast, x.jian, '測試問題'));
const recs = casts.slice(0, 4).map((x, k) => G.recordOf(x.cast, k % 2 ? x.dageng : x.jian, '測試問題' + k, '2026-11-27T13:30:00.000Z', 'div-t' + k));

const nowIso = '2026-11-27T13:30:00.000Z';
const records = [
  { id: 'a', time: '2026-11-20T10:00:00.000Z', question: '下個月業績如何？', topicId: 'work', outcome: '未回饋' },
  { id: 'b', time: '2026-10-01T10:00:00.000Z', question: '他愛不愛我', topicId: 'love', outcome: '未回饋' },
  { id: 'c', time: '2026-11-25T10:00:00.000Z', question: '我們是否會結婚', topicId: 'love', outcome: '應驗' },
  { id: 'd', time: '2026-11-26T10:00:00.000Z', question: '下個月的業績會如何', topicId: 'work', outcome: '應驗' },
  { id: 'e', time: '2026-11-26T10:00:00.000Z', question: '舊版紀錄', topic: '事業工作', outcome: '未回饋' },
];
const repeats = {
  jianWork: G.repeatCheck('jian', '下個月業績如何', 'work', records, nowIso),
  jianLove: G.repeatCheck('jian', '某人是否愛我', 'love', records, nowIso),
  dagengLove: G.repeatCheck('dageng', '某人是否愛我', 'love', records, nowIso),
  dagengWork: G.repeatCheck('dageng', '換工作好嗎', 'work', records, nowIso),
};
const sims = [['下個月業績如何？', '下個月業績如何'], ['下個月業績如何', '下個月的業績會如何'], ['他愛不愛我', '我們是否會結婚'], ['', 'x']]
  .map(([a, b]) => G.similarity(a, b));

// 大耕命盤起卦（進階班 p16）：太歲入卦、運限官祿宮起卦（大限／流年／流月）
const natalBirths = [
  { y: 1990, m: 7, d: 12, h: 4, mi: 56, gender: '男' },
  { y: 1985, m: 2, d: 20, h: 13, mi: 10, gender: '女' },
  { y: 2001, m: 11, d: 3, h: 22, mi: 40, gender: '男' },
];
const natalOpts = [
  { mode: 'taisui', zodiac: '馬', gan: 0 },
  { mode: 'taisui', zodiac: '兔' },
  { mode: 'taisui', zodiac: '豬', gan: 9 },
  { mode: 'career', layer: '流年', year: 2026 },
  { mode: 'career', layer: '大限', year: 2026 },
  { mode: 'career', layer: '流月', year: 2026, month: 3 },
  { mode: 'career', layer: '流月', year: 2025, month: 6, leap: true },
];
const natal = [];
natalBirths.forEach((nb, bi) => natalOpts.forEach((opts, k) => {
  const topic = G.TOPICS[(bi * 7 + k) % G.TOPICS.length].id;
  const cast = G.makeCast({ method: 'natal', seed: 77 + k, topic, school: 'dageng', natalBirth: nb, natal: opts, range: '三個月內' });
  if (!cast) { natal.push({ natalBirth: nb, opts, topic, cast: null }); return; }
  const chart = G.castChart(cast);
  const dageng = G.read(chart, cast, 'dageng', data);
  natal.push({ natalBirth: nb, opts, topic, cast, names: chart.palaces.map((p) => p.name), dageng,
    jian: G.read(chart, cast, 'jian', data), lines: G.readingLines(cast, dageng, '他是什麼樣的人'),
    rec: G.recordOf(cast, dageng, '他是什麼樣的人', '2026-11-30T08:00:00.000Z', 'div-n' + bi + k),
    ai: G.aiDoc(cast, dageng, '他是什麼樣的人', ['命宮：子', '其他'].join(String.fromCharCode(10)), null) });
}));
// 不合法：簡少年版不能用命盤起卦、缺生肖、未出生的大限、流月缺月份
assert.equal(G.makeCast({ method: 'natal', seed: 1, topic: 'love', school: 'jian', natalBirth: natalBirths[0], natal: natalOpts[0] }), null);
assert.equal(G.makeCast({ method: 'natal', seed: 1, topic: 'love', school: 'dageng', natalBirth: natalBirths[0], natal: { mode: 'taisui' } }), null);
assert.equal(G.makeCast({ method: 'natal', seed: 1, topic: 'love', school: 'dageng', natalBirth: natalBirths[0], natal: { mode: 'career', layer: '大限', year: 1980 } }), null);
assert.equal(G.makeCast({ method: 'natal', seed: 1, topic: 'love', school: 'dageng', natalBirth: natalBirths[0], natal: { mode: 'career', layer: '流月', year: 2026 } }), null);
assert.equal(G.makeCast({ method: 'natal', seed: 1, topic: 'love', school: 'dageng', natal: natalOpts[0] }), null, '沒有命主生辰');
// 太歲入卦：對方生肖地支即卦的命宮；運限官祿宮：該運限命宮順數第 5 宮（官祿）
natal.filter((x) => x.cast).forEach((x) => {
  assert.equal(x.names[x.cast.branch], '命宮');
  if (x.opts.mode === 'taisui') assert.equal(x.cast.branch, G.ZODIAC.indexOf(x.opts.zodiac));
  assert.deepEqual(x.cast.eventPalaces, ['命宮', '遷移']);
  assert.ok(x.dageng.signs.some((s) => s.part === '桃花星') && x.dageng.signs.some((s) => s.part === '化祿祿存'));
  if (x.cast.natal.overlayGan != null) assert.ok(x.dageng.signs.some((s) => s.part === '入卦四化'));
  else assert.ok(!x.dageng.signs.some((s) => s.part === '入卦四化'));
});
{
  const y = natal.find((x) => x.opts.layer === '流年' && x.natalBirth === natalBirths[0]).cast;
  assert.equal(y.branch, 10, '2026 丙午年：流年命宮在午，官祿在戌');
}

const fixture = { now: NOW, topics: G.TOPICS, luoshu: G.LUOSHU, casts, lines, recs, records, nowIso, repeats, sims, advice: G.ADVICE, notices: G.NOTICES, natal };

// ---------------------------------------------------------------- 規則檢查
for (const x of casts) {
  const { cast, names } = x;
  if (cast.method !== 'time') assert.equal(names[cast.branch], '命宮', '立極：起卦地支是命宮');
  assert.equal(new Set(names).size, 12);
  // 簡少年版：加權總和與逐項相符；本宮、對宮、暗合權重 1、三方 0.5
  const j = x.jian;
  const sum = (t) => Math.round(j.signs.filter((s) => s.tone === t).reduce((a, s) => a + s.weight, 0) * 100) / 100;
  assert.equal(j.good, sum('吉'));
  assert.equal(j.bad, sum('凶'));
  j.signs.forEach((s) => assert.equal(s.weight, s.role === '三方' ? 0.5 : 1, s.role));
  // 大耕版：只數項數、權重都是 1；有外顯；疊宮不做
  const d = x.dageng;
  assert.equal(d.good, d.signs.filter((s) => s.tone === '吉').length);
  assert.equal(d.bad, d.signs.filter((s) => s.tone === '凶').length);
  assert.ok(d.signs.some((s) => s.role === '外顯') && d.signs.every((s) => s.weight === 1));
  assert.ok(d.note.includes('無所謂抵銷'));
  // 兩版的原句來源：簡少年版的「原句」都是簡少年，大耕版都是大耕
  j.signs.filter((s) => s.part === '原句').forEach((s) => assert.ok(s.source.startsWith('簡少年'), s.source));
  d.signs.filter((s) => s.part === '原句').forEach((s) => assert.ok(s.source.startsWith('大耕'), s.source));
  // 不再出現不實出處
  const all = JSON.stringify([j, d]);
  assert.ok(!all.includes('簡少年斷曰') && !all.includes('紫微木木') && !all.includes('避坑行動指南'));
}
// 一事不二問
assert.deepEqual(repeats.jianWork.map((r) => r.id), ['a'], '簡少年版：未回饋且問題相似');
assert.deepEqual(repeats.dagengLove.map((r) => r.id), ['c'], '大耕版：一個月內同類問題（不論問法、不論是否回饋）');
assert.deepEqual(repeats.dagengWork.map((r) => r.id), ['a', 'd']);
assert.equal(sims[0], 1);
assert.ok(sims[1] >= 0.8 && sims[2] < 0.5 && sims[3] === 0);
// 宮位規則比對：條件拆解
const c0 = customChart;
assert.equal(G.condHolds(c0, 0, '流年有空劫'), null, '運限條件不比對');
assert.equal(G.condHolds(c0, 0, '田宅宮差'), null, '需要判斷的條件不比對');

// ---------------------------------------------------------------- 寫入或比對
const text = JSON.stringify(fixture, null, 1) + '\n';
if (process.argv.includes('--write')) {
  fs.writeFileSync(FX, text);
  console.log('已寫入 app/fixtures/zigua.json');
} else {
  const old = fs.readFileSync(FX, 'utf8').replace(/\r\n/g, '\n');
  assert.equal(old, text, 'zigua.json 與目前輸出不同；確認後用 --write 重寫');
}
console.log('PASS zigua（' + casts.length + ' 卦 × 兩版、一事不二問 ' + Object.keys(repeats).length + ' 組）');
