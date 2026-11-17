/**
 * 2026-11-17 四項擴充：年代 1600–2600、第 3–12 胎手動立極、童限算法切換——JS 引擎 vs Flutter 版
 * 對照資料 app/fixtures/extend.json 由 flutter_app/tool/export_extend.dart 產生。
 * 用法: node extend_test.mjs
 */
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const D = JSON.parse(readFileSync(new URL('../app/fixtures/extend.json', import.meta.url), 'utf8'));

const fails = [];
let total = 0;
const canon = (v) => (Array.isArray(v) ? '[' + v.map(canon).join(',') + ']' :
  v && typeof v === 'object' ? '{' + Object.keys(v).sort().map((k) => JSON.stringify(k) + ':' + canon(v[k])).join(',') + '}' :
  JSON.stringify(v));
const check = (ok, msg) => { total++; if (!ok) fails.push(msg); };
const same = (a, b) => canon(a) === canon(b);

const makeChart = ([y, m, d, h, mi, g], school, twin) => Z.chartFromSolar({ y, m, d, h, mi }, g, { ...(school || {}), twinOrder: twin == null ? 1 : twin });
const periodJson = (p) => ({ label: p.label, gan: p.gan, zhi: p.zhi, ming: p.mingIndex, sihua: p.sihua || {}, stars: p.stars || {} });

function compareChart(ch, e, tag) {
  const got = {
    lunar: [ch.lunar.year, ch.lunar.month, ch.lunar.day, ch.lunar.isLeap], month: ch.month,
    year_gz: Z.GAN[ch.yearGan] + Z.ZHI[ch.yearZhi], ming: ch.mingIndex, shen: ch.shenIndex,
    bureau: ch.bureau, ziwei: ch.ziweiIndex, direction: ch.dayunDirection,
  };
  for (const k of Object.keys(got)) check(same(got[k], e[k]), `${tag} ${k}: ${JSON.stringify(got[k])} ≠ ${JSON.stringify(e[k])}`);
  ch.palaces.forEach((p, i) => {
    const x = e.palaces[i];
    check(p.name === x.name && p.gan === x.gan, `${tag} 宮${i} 宮名／宮干 ${p.name}${p.gan} ≠ ${x.name}${x.gan}`);
    check(same(p.stars.slice().sort(), x.stars), `${tag} 宮${i} 星曜不符`);
    check(same(p.sihua, x.sihua), `${tag} 宮${i} 四化不符`);
    check(same(p.brightness, x.brightness), `${tag} 宮${i} 亮度不符`);
    check(same(p.decade, x.decade), `${tag} 宮${i} 大限不符`);
  });
}

for (const c of D.charts) compareChart(makeChart(c.input), c.chart, `年代 ${c.input}`);

for (const t of D.lunarToSolar) {
  const [y, m, d, leap] = t.lunar;
  const s = Z.solarFromLunar(y, m, d, leap);
  check(same([s.y, s.m, s.d], t.solar), `農曆 ${t.lunar} → ${JSON.stringify(s)} ≠ ${t.solar}`);
}

for (const c of D.multiples) compareChart(makeChart(c.input, c.school, c.twin), c.chart, `第 ${c.twin} 胎 ${c.school.multipleBirthPalace} ${c.school.chartMode} ${c.input}`);

for (const c of D.childhood) {
  const ch = makeChart(c.input, c.school);
  c.periods.forEach((e, age) => {
    const p = Z.tongxianOf(ch, age);
    const tag = `童限 ${c.school.childhood}／${c.school.xiaoxian} ${c.input} 虛歲${age}`;
    if (e == null) check(p == null, tag + ' 應為 null');
    else check(p != null && same(periodJson(p), e), tag + '：' + JSON.stringify(p && periodJson(p)) + ' ≠ ' + JSON.stringify(e));
  });
}

// 自訂顯示名稱：正規化與「別名〔原名〕」標註要與 App 相同
const P = require('./prefs.js');
for (const c of D.displayNames) {
  const norm = P.normalizeDisplayNames(c.raw);
  check(same(norm, c.normalized), '顯示名稱正規化 ' + JSON.stringify(norm) + ' ≠ ' + JSON.stringify(c.normalized));
  P.applyDisplayNames({ displayNames: c.raw });
  for (const [key, want] of Object.entries(c.annotated)) {
    const [g, n] = key.split(':');
    check(P.annotatedName(g, n) === want, '顯示名稱標註 ' + key + '：' + P.annotatedName(g, n) + ' ≠ ' + want);
  }
}
P.applyDisplayNames({});
check(Object.values(P.DISPLAY_NAME_GROUPS).flat().every((n) => !/\?/.test(n)) && P.DISPLAY_NAME_LABELS.boshi === '博士十二神', '顯示名稱清單不能有亂碼');

// 錯誤胎次要拒絕
const throws = (f) => { try { f(); return false; } catch (e) { return true; } };
check(throws(() => makeChart([1990, 7, 12, 4, 56, '男'], {}, 13)), '胎次 13 應拒絕');
check(throws(() => makeChart([1990, 7, 12, 4, 56, '男'], {}, 0)), '胎次 0 應拒絕');

if (fails.length) {
  console.log('FAIL ' + fails.length + ' / ' + total);
  fails.slice(0, 20).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log(`PASS 四項擴充 ${total} 項（年代 ${D.charts.length} 盤、農曆換算 ${D.lunarToSolar.length}、多胞胎 ${D.multiples.length}、童限 ${D.childhood.length}、顯示名稱 ${D.displayNames.length} 組）與 Flutter 版一致`);
