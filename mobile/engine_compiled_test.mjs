// T3 轉接層對跑：Dart 引擎編譯版（ziwei_dart.js ＋ ziwei_compiled.js）與手寫 ziwei.js 逐欄比對
// 範圍：105 張基準盤、每個門派設定的每個選項、自訂四化、胎次 1–12、晚子時、閏月與農曆直排、錯誤訊息
// 用法：node mobile/engine_compiled_test.mjs（改了 flutter_app/lib/ziwei.dart 要先 python tools/build_engine_js.py）
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import vm from 'node:vm';

const require = createRequire(import.meta.url);
const H = require('./ziwei.js');
globalThis.self = globalThis;
vm.runInThisContext(readFileSync(new URL('./ziwei_dart.js', import.meta.url), 'utf8'), { filename: 'ziwei_dart.js' });
assert.equal(typeof globalThis.ziweiDartEngine, 'function', 'ziwei_dart.js 應匯出 ziweiDartEngine');
const C = require('./ziwei_compiled.js').create(H, globalThis.ziweiDartEngine);

// 物件鍵不論順序、陣列照順序（星曜排列順序會影響盤面顯示，必須相同）
const canon = (v) => Array.isArray(v) ? '[' + v.map(canon).join(',') + ']'
  : v && typeof v === 'object' ? '{' + Object.keys(v).sort().map((k) => JSON.stringify(k) + ':' + canon(v[k])).join(',') + '}' : JSON.stringify(v);

let compared = 0;
const fails = [];
function same(label, handFn, dartFn) {
  let a, b, ea = null, eb = null;
  try { a = handFn(); } catch (e) { ea = e.message; }
  try { b = dartFn(); } catch (e) { eb = e.message; }
  compared++;
  if (ea || eb) {
    if (ea !== eb) fails.push(label + '：錯誤不同 手寫=' + ea + ' 編譯=' + eb);
    return;
  }
  const ca = canon(a), cb = canon(b);
  if (ca !== cb) {
    const keys = Object.keys(a).filter((k) => canon(a[k]) !== canon(b[k]));
    fails.push(label + '：欄位不同 ' + keys.join(','));
  }
}
const solar = (i, opts) => same(JSON.stringify(i) + ' ' + JSON.stringify(opts || {}),
  () => H.chartFromSolar({ y: i.y, m: i.m, d: i.d, h: i.h, mi: i.mi }, i.g, opts),
  () => C.chartFromSolar({ y: i.y, m: i.m, d: i.d, h: i.h, mi: i.mi }, i.g, opts));

// 1. 105 張基準盤（預設門派）
const cases = JSON.parse(readFileSync(new URL('../app/fixtures/expected.json', import.meta.url), 'utf8')).map((c) => c.input);
cases.forEach((i) => solar(i));

// 2. 每個門派設定的每個選項（各取 20 張基準盤，男女、各時辰都有）
const OPTION_TABLES = {
  geng: H.GENG_VARIANTS, wu: H.WU_VARIANTS, ren: H.REN_VARIANTS, gui: H.GUI_VARIANTS, lateZi: H.LATE_ZI_OPTIONS, leap: H.LEAP_OPTIONS,
  huoLing: H.HUOLING_OPTIONS, kuiyue: H.KUIYUE_OPTIONS, tianma: H.TIANMA_OPTIONS, xiaoxian: H.XIAOXIAN_OPTIONS,
  shenshaRule: H.SHENSHA_RULE_OPTIONS, yearSwitch: H.YEAR_SWITCH_OPTIONS, flowStarLevel: H.FLOW_STAR_LEVEL_OPTIONS,
  brightnessSchool: H.BRIGHTNESS_SCHOOL_OPTIONS, chartMode: H.CHART_MODE_OPTIONS, childhood: H.CHILDHOOD_OPTIONS,
  multipleBirthPalace: H.MULTIPLE_BIRTH_PALACE_OPTIONS,
};
assert.equal(Object.keys(OPTION_TABLES).length + 1, Object.keys(H.DEFAULT_SCHOOL).length, '門派設定項目有增減，請更新本測試');
const sample = cases.filter((_, k) => k % 5 === 0);
for (const [key, table] of Object.entries(OPTION_TABLES)) {
  for (const v of Object.keys(table)) sample.forEach((i) => solar(i, { [key]: v }));
}
// 幾組多項同時改的組合、不認得的值退回預設
sample.forEach((i) => solar(i, { geng: '陽武陰同', leap: '下月', huoLing: '陰男陽女逆', kuiyue: '文墨寅午', tianma: '月馬', yearSwitch: '立春', brightnessSchool: '中州', chartMode: '人盤' }));
sample.forEach((i) => solar(i, { leap: '本月', chartMode: '地盤', lateZi: '當日', wu: '貪陰陽機', ren: '梁紫府武', gui: '破巨陽貪' }));
sample.forEach((i) => solar(i, { geng: '不存在', leap: 3, chartMode: null }));

// 3. 自訂十干四化（合規、部分不合規、重複干）
for (const cs of ['甲:廉貞,破軍,武曲,太陽', '庚:太陽,武曲,天同,天相;壬:天梁,紫微,天府,武曲', '乙:天機,天梁,紫微,紫微;丙:天同,天機,文昌,廉貞', '癸:破軍,巨門,太陰,貪狼;癸:破軍,巨門,太陽,貪狼', '亂寫']) {
  sample.forEach((i) => solar(i, { customSihua: cs }));
}

// 4. 胎次 1–12（3 胎以上依多胞胎立極宮位）
for (let t = 1; t <= 12; t++) {
  for (const mbp of ['命宮', '兄弟', '遷移', '父母']) sample.slice(0, 6).forEach((i) => solar(i, { twinOrder: t, multipleBirthPalace: mbp }));
}

// 5. 晚子時與子時前後、每個時辰、分鐘邊界
for (const lz of ['隔日', '當日']) {
  for (const [h, mi] of [[23, 0], [23, 59], [0, 0], [0, 59], [1, 0], [10, 30], [22, 59]]) {
    for (const d of [{ y: 1990, m: 7, d: 12 }, { y: 2000, m: 12, d: 31 }, { y: 2024, m: 2, d: 9 }, { y: 2023, m: 3, d: 21 }]) {
      for (const g of ['男', '女']) solar({ ...d, h, mi, g }, { lateZi: lz });
    }
  }
}

// 6. 跨年代逐月（含閏月）：1600、1900–2100、2600 的每月 1、15、末日
for (const y of [1600, 1700, 1899, 1900, 1949, 1984, 2001, 2017, 2020, 2023, 2033, 2050, 2100, 2599, 2600]) {
  for (let m = 1; m <= 12; m++) {
    for (const d of [1, 15, new Date(Date.UTC(y, m, 0)).getUTCDate()]) {
      for (const leap of ['月中', '本月', '下月']) solar({ y, m, d, h: (m * 2 + d) % 24, mi: 0, g: (m + d) % 2 ? '男' : '女' }, { leap });
    }
  }
}

// 7. 直接以農曆排盤（反查尋盤路徑）：含閏月
for (const year of [2020, 2023, 2033]) {
  for (const mo of H.labeledMonths(year)) {
    const lun = { year, month: mo.month, day: 10, isLeap: !!mo.leap };
    const s = H.solarFromLunar(year, mo.month, 10, !!mo.leap);
    for (const opts of [undefined, { leap: '本月' }, { leap: '下月', yearSwitch: '立春' }]) {
      same('lunar ' + JSON.stringify(lun) + JSON.stringify(opts || {}),
        () => H.chartFromLunar({ ...s, h: 9, mi: 0 }, '女', lun, opts),
        () => C.chartFromLunar({ ...s, h: 9, mi: 0 }, '女', lun, opts));
    }
  }
}

// 8. 錯誤：無效日期、超出年份、時間超界、胎次不合法（訊息要相同，畫面直接顯示）
for (const [dt, opts] of [
  [{ y: 1990, m: 2, d: 30, h: 8, mi: 0 }], [{ y: 1599, m: 12, d: 31, h: 8, mi: 0 }], [{ y: 2601, m: 1, d: 1, h: 8, mi: 0 }],
  [{ y: 1990, m: 7, d: 12, h: 24, mi: 0 }], [{ y: 1990, m: 7, d: 12, h: 8, mi: 60 }], [{ y: 1990, m: 7, d: 12, h: 8.5, mi: 0 }],
  [{ y: 1990, m: 7, d: 12, h: 8, mi: 0 }, { twinOrder: 0 }], [{ y: 1990, m: 7, d: 12, h: 8, mi: 0 }, { twinOrder: 13 }],
  [{ y: 1990, m: 7, d: 12, h: 8, mi: 0 }, { twinOrder: 1.5 }],
]) {
  same('error ' + JSON.stringify(dt) + JSON.stringify(opts || {}), () => H.chartFromSolar(dt, '男', opts), () => C.chartFromSolar(dt, '男', opts));
}

// 9. 呼叫端物件沿用（birthSolar、lunar 與手寫版一樣是同一個物件）
{
  const dt = { y: 1990, m: 7, d: 12, h: 8, mi: 5 };
  const c = C.chartFromSolar(dt, '男');
  assert.equal(c.birthSolar, dt);
  assert.equal(c.birthTime, '8:5');
  const lun = { year: 2023, month: 2, day: 10, isLeap: true };
  assert.equal(C.chartFromLunar({ y: 2023, m: 3, d: 31, h: 9 }, '女', lun).lunar, lun);
}

// 10. install：預設只換 chartFromSolar（農曆直排留手寫版，批次掃描較快）；換掉後其他引擎函式照用（以運限為例）
{
  const copy = { ...H };
  assert.equal(require('./ziwei_compiled.js').install(copy, globalThis.ziweiDartEngine), true);
  assert.equal(copy.engine, 'dart');
  assert.notEqual(copy.chartFromSolar, H.chartFromSolar);
  assert.equal(copy.chartFromLunar, H.chartFromLunar);
  const both = { ...H };
  require('./ziwei_compiled.js').install(both, globalThis.ziweiDartEngine, { lunar: true });
  assert.notEqual(both.chartFromLunar, H.chartFromLunar);
  const c = copy.chartFromSolar({ y: 1990, m: 7, d: 12, h: 8, mi: 30 }, '男');
  assert.equal(canon(copy.overlay(c, 2026)), canon(H.overlay(H.chartFromSolar({ y: 1990, m: 7, d: 12, h: 8, mi: 30 }, '男'), 2026)));
  assert.equal(require('./ziwei_compiled.js').install(copy, undefined), false);
}

if (fails.length) {
  console.error(fails.slice(0, 20).join('\n'));
  console.error(`FAIL ${fails.length}／${compared} 組不同`);
  process.exit(1);
}
console.log(`PASS Dart 編譯版與手寫 ziwei.js 一致：${compared} 組（含錯誤訊息）`);
