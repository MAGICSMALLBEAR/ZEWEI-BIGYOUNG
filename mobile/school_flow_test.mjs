/**
 * 門派設定、雙胞胎立極、流月／流日／流時：JS 引擎 vs Flutter 版
 * 對照資料 app/fixtures/school_flow.json 由 flutter_app/tool/export_school_flow.dart 產生。
 * 用法: node school_flow_test.mjs
 */
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const S = require('./shensha.js');
const D = JSON.parse(readFileSync(new URL('../app/fixtures/school_flow.json', import.meta.url), 'utf8'));

const fails = [];
let total = 0;
const canon = (v) => (Array.isArray(v) ? '[' + v.map(canon).join(',') + ']' :
  v && typeof v === 'object' ? '{' + Object.keys(v).sort().map((k) => JSON.stringify(k) + ':' + canon(v[k])).join(',') + '}' :
  JSON.stringify(v));
const check = (ok, msg) => { total++; if (!ok) fails.push(msg); };
const same = (a, b) => canon(a) === canon(b);
const pad = (n) => String(n).padStart(2, '0');
const iso = (s) => `${s.y}-${pad(s.m)}-${pad(s.d)}`;

const makeChart = ([y, m, d, h, mi, g], school, twin) =>
  Z.chartFromSolar({ y, m, d, h, mi }, g, { ...school, twinOrder: twin });
const periodJson = (p) => ({ label: p.label, gan: p.gan, zhi: p.zhi, ming: p.mingIndex, sihua: p.sihua, stars: p.stars });

for (const c of D.charts) {
  const ch = makeChart(c.input, c.school, c.twin);
  const e = c.chart;
  const tag = `${c.input} ${JSON.stringify(c.school)} 胎${c.twin}`;
  const got = {
    lunar: [ch.lunar.year, ch.lunar.month, ch.lunar.day, ch.lunar.isLeap], month: ch.month,
    year_gz: Z.GAN[ch.yearGan] + Z.ZHI[ch.yearZhi], ming: ch.mingIndex, shen: ch.shenIndex,
    bureau: ch.bureau, ziwei: ch.ziweiIndex, direction: ch.dayunDirection,
  };
  for (const k of Object.keys(got)) check(same(got[k], e[k]), `${tag} ${k}: ${JSON.stringify(got[k])} ≠ ${JSON.stringify(e[k])}`);
  ch.palaces.forEach((p, i) => {
    const x = e.palaces[i];
    check(p.name === x.name && p.gan === x.gan, `${tag} 宮${i} 宮名／宮干不符`);
    check(same(p.stars.slice().sort(), x.stars), `${tag} 宮${i} 星曜不符`);
    check(same(p.sihua, x.sihua), `${tag} 宮${i} 四化不符`);
    check(same(p.brightness, x.brightness), `${tag} 宮${i} 亮度不符`);
    check(same(p.decade, x.decade), `${tag} 宮${i} 大限不符`);
  });
}

for (const f of D.flows) {
  const ch = makeChart(f.input, f.school, 1);
  const tag = `${f.input} ${JSON.stringify(f.school)} ${f.year}`;
  check(Z.leapMonthOf(f.year) === f.leap_month, `${tag} 閏月不符`);
  for (const mo of f.months) {
    check(Z.daysInLunarMonth(f.year, mo.month, mo.leap) === mo.days_in_month, `${tag} ${mo.month}月天數不符`);
    const mp = Z.monthPeriod(ch, f.year, mo.month, mo.leap);
    check(same(periodJson(mp), mo.period), `${tag} 流月 ${mo.month}${mo.leap ? '閏' : ''}: ${canon(periodJson(mp))} ≠ ${canon(mo.period)}`);
    for (const dy of mo.days) {
      const { period: dp, solar } = Z.dayPeriod(ch, f.year, mo.month, dy.day, mo.leap);
      check(iso(solar) === dy.solar, `${tag} ${mo.month}月${dy.day}日 國曆 ${iso(solar)} ≠ ${dy.solar}`);
      check(same(periodJson(dp), dy.period), `${tag} 流日 ${mo.month}月${dy.day}日不符`);
      (dy.hours || []).forEach((hp, hz) => {
        check(same(periodJson(Z.hourPeriod(ch, dp, hz)), hp), `${tag} 流時 ${mo.month}月${dy.day}日 ${Z.ZHI[hz]}時不符`);
      });
    }
  }
}

for (const [y, m, d, leap, solar] of D.lunar_to_solar) {
  let got = null;
  try { got = iso(Z.solarFromLunar(y, m, d, leap)); } catch (e) { if (!(e instanceof RangeError)) throw e; }
  check(got === solar, `農曆 ${y}-${leap ? '閏' : ''}${m}-${d} → ${got} ≠ ${solar}`);
}
for (const [y, lp] of Object.entries(D.leap_months)) check(Z.leapMonthOf(Number(y)) === lp, `${y} 閏月不符`);

// 神煞雜曜（shensha.js）：清單文字與每張盤的位置與 Flutter 版一致
const ssPos = (c) => S.shenshaPositions({ yearGan: c.yearGan, yearZhi: c.yearZhi, month: c.month, day: c.lunar.day,
  hourZhi: c.hourZhi, mingIndex: c.mingIndex, shenIndex: c.shenIndex });
check(same(S.list.map((s) => [s.name, s.basis, s.kindLabel || s.kind, s.meaning]), D.shensha_list), '神煞清單（名稱／依據／吉凶／意涵）不符');
for (const c of D.charts) {
  check(same(ssPos(makeChart(c.input, c.school, c.twin)), c.shensha), `${c.input} ${JSON.stringify(c.school)} 胎${c.twin} 神煞不符`);
}
for (const c of D.shensha_cases) {
  const [y, m, d, h, mi, g] = c.input;
  const ch = Z.chartFromSolar({ y, m, d, h, mi }, g);
  check(same(ssPos(ch), c.shensha), `${c.input} 神煞不符`);
  check(S.shenshaByPalace(ch).flat().length === S.list.length, `${c.input} 神煞落宮總數不符`);
}

// 不帶設定與舊參數 { geng } 時，與預設門派完全相同；不認得的值退回預設
const base = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男');
const viaOpts = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { geng: '陽武同相', lateZi: '亂寫', leap: '隔月' });
check(same(base.palaces, viaOpts.palaces) && same(base.school, Z.DEFAULT_SCHOOL), '預設值改變了排盤');

// 擴充流派選項（戊干、壬干、火鈴、天馬、小限、神煞順逆）與 Python/Dart 版一致
const d1 = { y: 1988, m: 8, d: 15, h: 10, mi: 20 };
const cWu = Z.chartFromSolar(d1, '女', { wu: '貪陰陽機' });
check(same(Object.fromEntries(cWu.palaces.map((p, i) => [i, p.sihua]).filter(([, s]) => Object.keys(s).length)),
  { 0: { '太陽': '科' }, 2: { '太陰': '權', '天機': '忌' }, 3: { '貪狼': '祿' } }), '戊干 貪陰陽機 不符');
const cRen = Z.chartFromSolar({ y: 1992, m: 4, d: 6, h: 7, mi: 34 }, '男', { ren: '梁紫府武' });
check(same(Object.fromEntries(cRen.palaces.map((p, i) => [i, p.sihua]).filter(([, s]) => Object.keys(s).length)),
  { 1: { '武曲': '忌' }, 4: { '天梁': '祿' }, 5: { '紫微': '權' }, 11: { '天府': '科' } }), '壬干 梁紫府武 不符');
const hlPos = (ch) => Object.fromEntries(ch.palaces.flatMap((p, i) => p.stars.filter((s) => s === '火星' || s === '鈴星').map((s) => [s, i])));
check(same(hlPos(Z.chartFromSolar(d1, '女', { huoLing: '火順鈴逆' })), { '火星': 7, '鈴星': 5 }), '火鈴 火順鈴逆 不符');
check(same(hlPos(Z.chartFromSolar(d1, '女', { huoLing: '陰男陽女逆' })), { '火星': 9, '鈴星': 5 }), '火鈴 陰男陽女逆 不符');
const d3 = { y: 1991, m: 9, d: 10, h: 14, mi: 0 };
check(same(Z.chartFromSolar(d3, '女', { tianma: '月馬' }).palaces.flatMap((p, i) => p.stars.includes('天馬') ? [i] : []), [11]), '天馬 月馬 不符');
const cXx = Z.chartFromSolar(d3, '女', { xiaoxian: '皆順' });
check(Z.xiaoxian(cXx, 1995).mingIndex === 3 && Z.xiaoxian(cXx, 1996).mingIndex === 4, '小限 皆順 不符');
const chSs = Z.chartFromSolar(d1, '女', { shenshaRule: '陰陽順逆' });
const ssAlt = S.shenshaPositions({
  yearGan: chSs.yearGan, yearZhi: chSs.yearZhi, month: chSs.month, day: chSs.lunar.day,
  hourZhi: chSs.hourZhi, mingIndex: chSs.mingIndex, shenIndex: chSs.shenIndex,
  shenshaRule: chSs.school.shenshaRule, dayunDirection: chSs.dayunDirection,
});
check(same({ 天才: ssAlt['天才'], 天壽: ssAlt['天壽'], 三台: ssAlt['三台'], 八座: ssAlt['八座'] },
  { 天才: 11, 天壽: 9, 三台: 7, 八座: 7 }), '雜曜 陰陽順逆 不符');

// 第三批：癸干變體／立春換年／全十流曜／中州亮度／天地人三盤
const cGui = Z.chartFromSolar({ y: 1993, m: 5, d: 10, h: 10, mi: 0 }, '男', { gui: '破巨陽貪' });
check(cGui.palaces.flatMap((p) => Object.entries(p.sihua)).find(([, mk]) => mk === '科')[0] === '太陽', '癸干 破巨陽貪 不符');
const cBefore = Z.chartFromSolar({ y: 2024, m: 2, d: 4, h: 10, mi: 0 }, '男', { yearSwitch: '立春' });
const cAfter = Z.chartFromSolar({ y: 2024, m: 2, d: 4, h: 20, mi: 0 }, '男', { yearSwitch: '立春' });
check(Z.GAN[cBefore.yearGan] + Z.ZHI[cBefore.yearZhi] === '癸卯' &&
  Z.GAN[cAfter.yearGan] + Z.ZHI[cAfter.yearZhi] === '甲辰', '立春換年干支不符');
const cFullFlow = Z.chartFromSolar(d1, '女', { flowStarLevel: '完整十流曜' });
const dpFull = Z.dayPeriod(cFullFlow, 2026, 3, 15).period;
const hpFull = Z.hourPeriod(cFullFlow, dpFull, 2);
check(Object.keys(dpFull.stars).length === 10 && Object.keys(hpFull.stars).length === 10, '完整十流曜數量不符');
const cDi = Z.chartFromSolar(d1, '女', { chartMode: '地盤' });
const cRenP = Z.chartFromSolar(d1, '女', { chartMode: '人盤' });
check(cRenP.mingIndex === (cDi.origMingIndex + 2) % 12, '天地人三盤立極不符');
const cZz = Z.chartFromSolar(d1, '女', { brightnessSchool: '中州' });
check(cZz.palaces.find((p) => p.stars.includes('火星')).brightness['火星'] === '閒' &&
  cZz.palaces.find((p) => p.stars.includes('左輔')).brightness['左輔'] != null, '中州五檔亮度設定不符');
const cKy = Z.chartFromSolar({ y: 1981, m: 6, d: 15, h: 10, mi: 0 }, '男', { kuiyue: '文墨寅午' });
check(cKy.palaces.find((p) => p.stars.includes('天魁')).index === 2 &&
  cKy.palaces.find((p) => p.stars.includes('天鉞')).index === 6 &&
  Z.yearPeriod(cKy, 2021).stars['年魁'] === 2 && Z.yearPeriod(cKy, 2021).stars['年鉞'] === 6, '辛年魁鉞 文墨寅午 不符');

// 延伸古法小星驗證（月馬、副截空、副旬空、月破、天赦、劫煞）
const ssExtPos = S.shenshaPositions({
  yearGan: base.yearGan, yearZhi: base.yearZhi, month: base.month, day: base.lunar.day,
  hourZhi: base.hourZhi, mingIndex: base.mingIndex, shenIndex: base.shenIndex,
  includeExtended: true,
});
check(Object.keys(ssExtPos).length === 39, '延伸古法小星數量不符');
check(same({
  '副截空': ssExtPos['副截空'],
  '副旬空': ssExtPos['副旬空'],
  '月馬': ssExtPos['月馬'],
  '月破': ssExtPos['月破'],
  '天赦': ssExtPos['天赦'],
  '劫煞': ssExtPos['劫煞'],
}, {
  '副截空': 7,
  '副旬空': 11,
  '月馬': 5,
  '月破': 1,
  '天赦': 6,
  '劫煞': 11,
}), '延伸古法小星位置不符');

// 全書預設 60 星亮度表完整性與雜曜查詢
check(Object.keys(Z.BRIGHTNESS).length === 60, `全書亮度表應含 60 星，實得 ${Object.keys(Z.BRIGHTNESS).length}`);
for (const [star, tbl] of Object.entries(Z.BRIGHTNESS)) {
  check(tbl.length === 12 && /^[廟旺得利平不陷-]+$/.test(tbl), `全書亮度表格式錯誤：${star}`);
}
check(Z.starBrightness('天刑', 2) === '廟' && Z.starBrightness('天姚', 3) === '廟' && Z.starBrightness('大耗', 0) === '旺',
  '全書雜曜亮度查詢不符');
check(S.shenshaByPalace(base, true).flat().length === 39, '延伸古法小星落宮總數不符');

if (fails.length) {
  console.log(`FAIL ${fails.length} / ${total}`);
  fails.slice(0, 30).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log(`PASS 門派／雙胞胎／流月流日流時／神煞雜曜 ${total} 項與 Flutter 版一致`);
