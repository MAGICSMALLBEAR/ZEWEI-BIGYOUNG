// 合盤與關係擴充：規則檢查＋產生兩端共用基準檔 app/fixtures/relation.json
// （node relation_test.mjs --write 重寫；flutter_app/test/relation_test.dart 讀同一份）
import { createRequire } from 'module';
import fs from 'fs';
import assert from 'assert/strict';
const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const X = require('./extra.js')(Z);
const R = require('./relation.js')(Z, X);
const Q = require('./quiz.js');

const FX = new URL('../app/fixtures/relation.json', import.meta.url);
const chartOf = (b) => Z.chartFromSolar({ y: b.y, m: b.m, d: b.d, h: b.h, mi: b.mi }, b.gender);

// 隨機生辰 24 人（12 對），再加 2 位與第 0 人同年（測月柱入卦）
const births = Array.from({ length: 24 }, (_, i) => Q.randomBirth(3000 + i));
births.push({ ...births[0], m: births[0].m === 6 ? 8 : 6, d: 10, h: 9, mi: 0 });
births.push({ ...births[0], h: (births[0].h + 4) % 24, mi: 30 });
const charts = births.map(chartOf);
const YEAR = 2026;

// ---------------------------------------------------------------- 對跑資料
const pairs = [];
for (let k = 0; k < 12; k++) {
  const a = 2 * k, b = 2 * k + 1;
  const type = R.RELATION_TYPES[k % R.RELATION_TYPES.length].id;
  const one = (src, dst) => ({
    taisui: R.taisuiInto(charts[src], charts[dst], { type }),
    natal: Z.PALACE_NAMES.map((palace) => R.crossFrom(charts[src], charts[dst], { palace, type })),
    decade: ['命宮', '夫妻'].map((palace) => R.crossFrom(charts[src], charts[dst], { palace, layer: '大限', year: YEAR, type })),
    annual: ['命宮', '夫妻'].map((palace) => R.crossFrom(charts[src], charts[dst], { palace, layer: '流年', year: YEAR, type })),
  });
  pairs.push({ a, b, type, ab: one(a, b), ba: one(b, a) });
}

const group = [0, 1, 2, 3, 24].map((i) => ({ id: 'm' + i, label: '成員' + i, chart: charts[i] }));
const incomings = [];
for (const m of group) {
  for (const palace of ['命宮', '財帛']) {
    incomings.push({ target: m.id, palace, layer: '本命', list: R.incoming(group, m.id, palace) });
    incomings.push({ target: m.id, palace, layer: '大限', list: R.incoming(group, m.id, palace, { huas: ['祿', '權', '科', '忌'], layer: '大限', year: YEAR }) });
  }
}

const others = [1, 2, 3, 24, 25].map((i) => ({ id: 'p' + i, label: '人' + i, chart: charts[i] }));
const people = R.peopleOnBoard(charts[0], others);
const table = R.crossTable(charts[4], others.map((o, i) => ({ ...o, type: i % 2 ? 'partner' : undefined })), { palace: '財帛', type: 'business' });
const tableTaisui = R.crossTable(charts[4], others, { palace: '生年' });
const tableDecade = R.crossTable(charts[4], others, { palace: '官祿', layer: '大限', year: YEAR });
const marks = [R.marksOf(pairs[0].ab.natal[0], 'A'), R.marksOf(pairs[1].ba.taisui, 'B'), R.personMarks(people)];

const typeTexts = ['配偶', '老公', '男朋友', '合夥人', '公司主管', '同事', '大兒子', '媽媽', '姊姊', '大學同學', '鄰居', '', '客戶兼朋友'];
const typesOf = typeTexts.map((t) => R.relationTypeOf(t));

// 第二批：星系格、性格五軸、關係判讀
const systems = charts.map((c) => R.mingSystem(c));
const traits = charts.map((c) => R.traitProfile(c));
const reports = [];
for (let k = 0; k < 12; k++) {
  const type = R.RELATION_TYPES[k % R.RELATION_TYPES.length].id;
  reports.push({ a: 2 * k, b: 2 * k + 1, type, year: k % 3 ? YEAR : null, r: R.relationReport(charts[2 * k], charts[2 * k + 1], type, k % 3 ? { year: YEAR } : {}) });
}
R.RELATION_TYPES.forEach((t) => reports.push({ a: 0, b: 24, type: t.id, year: YEAR, r: R.relationReport(charts[0], charts[24], t.id, { year: YEAR }) }));
const inverses = R.RELATION_TYPES.map((t) => R.inverseType(t.id));
const reportTexts = reports.map((x) => R.reportLines(x.r));

// 第三批：多人祿忌流向圖、團隊組成、雙人時間軸
const groupNet = R.groupNetwork(group, { type: 'business' });
const groupNetPalace = R.groupNetwork(group, { type: 'partner', palace: '財帛', layer: '大限', year: YEAR });
const timelines = [
  R.pairTimeline(charts[0], charts[1], 2020, 2035, { type: 'partner' }),
  R.pairTimeline(charts[2], charts[3], 2022, 2032, { type: 'business' }),
];

const fixture = {
  year: YEAR, births, types: R.RELATION_TYPES, typeTexts, typesOf,
  pairs, incomings, people, table, tableTaisui, tableDecade, marks,
  systems, traits, reports, inverses, reportTexts,
  groupNet, groupNetPalace, timelines,
};

// ---------------------------------------------------------------- 規則檢查
// 1. 本命六宮與既有 synastryDeep 交叉飛星相同
for (const p of pairs) {
  const deep = X.synastryDeep(charts[p.a], charts[p.b], YEAR);
  for (const row of deep.aToB) {
    const r = R.crossFrom(charts[p.a], charts[p.b], { palace: row.fromPalace });
    assert.equal(r.source.gan, row.gan);
    row.items.forEach((it, i) => {
      assert.equal(r.hits[i].hua, it.hua);
      assert.equal(r.hits[i].star, it.star);
      assert.equal(r.hits[i].toPalace, it.toPalace);
      assert.equal(r.hits[i].clashPalace, it.clashPalace);
    });
  }
}
// 2. 太歲入卦與 synastry 相同；地支落點是該柱地支
for (const p of pairs) {
  const s = X.synastry(charts[p.b], charts[p.b].birthSolar, charts[p.a], charts[p.a].birthSolar);
  const r = p.ab.taisui;
  assert.equal(r.landPalace, s.palace);
  assert.equal(Z.ZHI[r.land], s.zhi);
  assert.equal(r.source.level, s.level);
  assert.deepEqual(r.hits.map((h) => [h.hua, h.star, h.toPalace]), s.sihua);
}
// 3. 同年生改用月柱以下
assert.equal(people.find((x) => x.id === 'p24').result.source.level === '年', false, '同年應改用月柱以下');
assert.equal(people.find((x) => x.id === 'p25').result.source.level === '年', false);
// 4. 宮位飛入的地支落點：本命層＝來源格本身的地支
for (const p of pairs) p.ab.natal.forEach((r) => assert.equal(r.land, r.source.index));
// 5. 運限層：來源格在該層的宮名就是所選的宮名；periodHits 用該層四化
for (const p of pairs) {
  const ov = Z.overlay(charts[p.a], YEAR);
  p.ab.decade.forEach((r) => { if (r) { assert.equal(ov.decade.names[r.source.index], r.source.palace); assert.equal(r.periodHits.length, 0); } });
  p.ab.annual.forEach((r) => { if (r) { assert.equal(ov.annual.names[r.source.index], r.source.palace); assert.equal(r.periodHits[3].star, ov.annual.sihua['忌']); } });
}
// 6. 反查與逐一正查互相吻合
for (const inc of incomings.filter((x) => x.layer === '本命')) {
  const target = group.find((m) => m.id === inc.target);
  let expected = 0;
  for (const m of group) {
    if (m === target) continue;
    const rs = [R.taisuiInto(m.chart, target.chart), ...Z.PALACE_NAMES.map((palace) => R.crossFrom(m.chart, target.chart, { palace }))];
    rs.forEach((r) => r.hits.forEach((h) => {
      if ((h.hua === '祿' || h.hua === '忌') && (h.toPalace === inc.palace || (h.hua === '忌' && h.clashPalace === inc.palace))) expected++;
    }));
  }
  assert.equal(inc.list.length, expected, '反查筆數 ' + inc.target + inc.palace);
  assert.ok(inc.list.every((x) => x.id !== inc.target));
}
// 7. 看重宮位：key 與類型宮位一致
for (const p of pairs) {
  const set = new Set(R.typeOf(p.type).palaces);
  p.ab.natal.forEach((r) => r.hits.forEach((h) => assert.equal(h.key, !!h.toPalace && (set.has(h.toPalace) || (!!h.clashPalace && set.has(h.clashPalace))))));
}
// 8. 關係類型關鍵字
assert.deepEqual(typesOf, ['partner', 'partner', 'partner', 'business', 'boss', 'colleague', 'child', 'parent', 'sibling', 'friend', 'general', 'general', 'colleague']);
// 9. 標記：每顆找得到的化星一個、忌星多一個沖
for (const m of marks.slice(0, 2)) {
  assert.equal(m.filter((x) => x.kind === 'land').length, 1);
  assert.ok(m.filter((x) => x.kind === 'clash').length <= 1);
}
// 10. 一對多：每列依自己的類型
assert.equal(table[1].type, 'partner');
assert.equal(table[0].type, 'business');

// 11. 星系格：17,280 張盤都分得進 6 種（府相併入紫府廉武相）
{
  const names = new Set();
  for (let y = 1950; y < 2010; y++) for (let m = 1; m <= 12; m++) for (const d of [3, 17]) for (let h = 0; h < 24; h += 2) {
    names.add(R.mingSystem(Z.chartFromSolar({ y, m, d, h, mi: 0 }, '男')).name);
  }
  assert.deepEqual([...names].sort(), ['巨日', '日月梁', '機巨同', '機月同梁', '殺破狼', '紫府廉武相'].sort());
}
// 12. 性格五軸：手算一張盤（命宮紫微七殺、福德、身宮）
{
  const c = Z.chartFromSolar({ y: 1970, m: 7, d: 8, h: 4, mi: 0 }, '男');
  const p = R.traitProfile(c);
  assert.equal(p.system, '殺破狼');
  assert.ok(p.basis[0].startsWith('命宮 紫微七殺（×2）'), p.basis[0]);
  Object.values(p.values).forEach((v) => assert.ok(v >= -2 && v <= 2 && Object.is(v, -0) === false));
}
// 13. 互動判斷：每個項目的關係與位置一致；底子等級與吉凶數一致；方向結論與各宮結論一致
for (const { r } of reports) {
  for (const dir of [r.toMe, r.toOther]) {
    let good = 0, bad = 0, total = 0;
    dir.sources.forEach((x) => x.targets.forEach((g) => {
      total++; if (g.verdict === '良好互動') good++; if (g.verdict === '負面互動') bad++;
      g.items.forEach((it) => {
        const t = g.index;
        const ok = { 入: it.at === t, 沖: it.at === Z.opposite(t), 照: it.at === Z.opposite(t), 暗合: it.at === Z.anhe(t), 三合: Z.sanhe(t).includes(it.at), 夾: it.at === t }[it.rel];
        assert.ok(ok, it.what + it.rel);
      });
      const lv = g.base.good.length > g.base.bad.length ? '穩' : g.base.bad.length > g.base.good.length ? '弱' : '普通';
      assert.equal(g.base.level, lv);
    }));
    assert.equal(dir.good, good); assert.equal(dir.bad, bad); assert.equal(dir.total, total);
  }
  r.alerts.forEach((a) => assert.ok(a.text && a.source && (a.kind === '官非' || a.kind === '小人')));
  if (r.type === 'partner' || r.type === 'child' || r.type === 'parent' || r.type === 'sibling') assert.ok(!r.alerts.some((a) => a.kind === '小人' && a.dir === 'other→me'), '親人類型不套小人提醒');
}
// 14. 緣分：伴侶有生肖正緣、孽緣與命夫連結；合夥有帶財帶災
{
  const pr = reports.find((x) => x.type === 'partner' && x.a === 0).r.affinity;
  assert.ok(pr.checks.some((c) => c.method === '生肖正緣') && pr.checks.some((c) => c.method === '生肖孽緣') && pr.links.length >= 2);
  const bz = reports.find((x) => x.type === 'business' && x.a === 0).r.affinity;
  assert.equal(bz.checks.filter((c) => c.method === '帶財帶災').length, 4);
}

// 15. 多人祿忌流向圖：邊數與 stats 加總一致；團隊人數與成員一致
for (const gn of [groupNet, groupNetPalace]) {
  assert.equal(gn.stats.length, group.length);
  assert.equal(gn.team.members.length, group.length);
  const sum = (k) => gn.stats.reduce((a, s) => a + s[k], 0);
  const luEdges = gn.edges.filter((e) => e.hua === '祿').length;
  const jiEdges = gn.edges.filter((e) => e.hua === '忌').length;
  assert.equal(sum('luOut'), luEdges); assert.equal(sum('luIn'), luEdges);
  assert.equal(sum('jiOut'), jiEdges); assert.equal(sum('jiIn'), jiEdges);
  gn.edges.forEach((e) => {
    const t = R.taisuiInto(group[e.from].chart, group[e.to].chart, { type: gn.type });
    if (gn.palace === '生年') {
      assert.ok(t.hits.some((h) => h.hua === e.hua && h.star === e.star && (e.clash ? h.clashPalace : h.toPalace) === e.toPalace));
    }
  });
}
// 16. 雙人時間軸：年份數量、流年分數範圍
for (const tl of timelines) {
  assert.equal(tl.years.length, tl.to - tl.from + 1);
  tl.years.forEach((y) => {
    if (y.scoreA != null) assert.ok(y.scoreA >= 35 && y.scoreA <= 92);
    if (y.scoreB != null) assert.ok(y.scoreB >= 35 && y.scoreB <= 92);
  });
}

// ---------------------------------------------------------------- 寫入或比對
const text = JSON.stringify(fixture, null, 1) + '\n';
if (process.argv.includes('--write')) {
  fs.writeFileSync(FX, text);
  console.log('已寫入 app/fixtures/relation.json');
} else {
  const old = fs.readFileSync(FX, 'utf8').replace(/\r\n/g, '\n');
  assert.equal(old, text, 'relation.json 與目前輸出不同；確認後用 --write 重寫');
}
console.log('PASS relation（' + pairs.length + ' 對、反查 ' + incomings.length + ' 組、人物 ' + people.length + ' 人、關係判讀 ' + reports.length + ' 份）');
